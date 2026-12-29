# tools

Checks and helpers for Nimbus Climb. The test pipeline (`run_checks.sh`, `syntax.py`, `check.mjs`, `smoke.py`) is
described in the "Tests" section of the main `README.md`.

## Windows setup

The Python tools (`smoke.py`, the simulators, the renderers) need Python 3.12 with lupa, NumPy and Pillow. On
Windows, skip the Microsoft Store `python` / `python3` stubs and install the real interpreter, then call it through
the `py` launcher:

```sh
winget install -e --id Python.Python.3.12
py -3.12 -m pip install lupa numpy pillow
```

Check it with `py -3.12 -c "import lupa, numpy, PIL; print('ok')"`, and run the tools as `py -3.12 tools/smoke.py
--quick` wherever this file says `python3`. If `py` is not found right after the install, open a new terminal (or
call `%LOCALAPPDATA%\Programs\Python\Launcher\py.exe` directly).

`bash tools/run_checks.sh` (with the shim that puts a real `python3` first on PATH) runs, after the smoke test, the
step **Balance matrix** (the store round, 2026-11-04; spec `docs/superpowers/specs/2026-11-04-shop-retention-design.md`
section 10): six `sim_tycoon.py --quiet` knob sets, each of which must print `ALL TARGETS MET` (free `--daily --grant
2000@3,200`; `--daily --vip`; `--cash-mult 2`; `--xp-mult 2`; `--cash-mult 2 --xp-mult 2`; the worst case `--cash-mult 2
--xp-mult 3 --dungeon 0.1 --daily --grant 2000@3,200`), and `SIM_BATTLE="quick xpmult=2"`, which must print no `  MISS`
line; one record per line. It is skipped with `--static` and with `--only`.

## Model picker: which model and effort for this job?

`pick_model.py` (Python 3 only, no other packages) holds the table of
[the router spec](../docs/superpowers/specs/2026-11-01-model-effort-router.md) as data. Ask it before each stage of a build:

```sh
py -3.12 tools/pick_model.py --list                               # every job kind
py -3.12 tools/pick_model.py --job saves                          # model, effort, reviewer, gate, reason
py -3.12 tools/pick_model.py --build game-feature --many-systems  # plan, build, review, fix, gate + is it ultracode?
```

Flags only raise a route: `--saves --money --security --live --hard-to-undo --many-systems --failed-before --studio-only
--release --failed-twice`. Any one of them goes one effort step up and ends a Sonnet or Haiku route. Two Up items (`--saves
--money --security --live` are one item together), or `--release`, or `--failed-twice`, make the build ultracode;
`--studio-only` raises the route but not the level, since the owner's look is the test there. An unknown kind exits 2 and lists the kinds (`other` is the table's default, Opus high with
a Fable high review). Change a route in the spec and here together; `test_pick_model.py` pins the table and the floors.

## Slot wrapper: `hc_run.py` (held-calls, one heavy process per lane)

`hc_run.py` (Python 3.12, standard library only; the memory reading is ctypes `GlobalMemoryStatusEx`) enforces the
held-calls memory rule, `.superpowers/held-calls/PLAN.md` 2.4. **Every heavy run of that build goes through it**:
`smoke.py`, `smoke_parallel.py`, `render_gui.py`, `look_pins.py`, `battle_hud_no_overlap.py`, `stroke_walk.py`,
`test_render_sheets.py`, `save_roundtrip.py`, `sim_battle.lua`, `sim_measure.py`, `run_checks.sh`, the place rebuild.
`check.mjs`, `syntax.py`, `count_locals.py`, `sim_tycoon.py` and git need no slot.

```sh
py -3.12 tools/hc_run.py --lane hc-fight -- py -3.12 tools/smoke.py --quick --only hc_pay_same,p4ring_run
py -3.12 tools/hc_run.py --lane hc-fight --log-name gate1.log -- py -3.12 tools/smoke.py --quick --only a,b
#   --log-name writes <main checkout>/.superpowers/held-calls/evidence/<lane>/gate1.log, from any worktree
py -3.12 tools/hc_run.py --lane hc-pets -- py -3.12 tools/smoke.py --quick --mesh --only pet_a,pet_b   # mesh: lane form
py -3.12 tools/hc_run.py --lane integrator -- py -3.12 tools/look_pins.py      # the integrator's runs count as a lane
py -3.12 tools/hc_run.py --suite --log-name W1_smoke.log -- py -3.12 tools/smoke.py --quick   # whole suite: integrator only
py -3.12 tools/hc_run.py --status            # who holds which slot, the memory now, the last stale removals (--json too)
py -3.12 tools/hc_run.py --check-log FILE    # exit 0 = both stamps there and matching the ledger; 1 = not evidence
py -3.12 tools/hc_run.py --self-test         # = py -3.12 tools/test_hc_run.py (47 offline tests, about 45 s)
```

- **Slots** are lock folders `.superpowers/held-calls/slots/<lane>.lock/owner.json` in the main checkout (found
  through git's common dir, or by reading the worktree's `.git` file when git cannot answer, so every worktree shares
  one set; if neither finds the main checkout it **refuses with exit 2**, never a private lock set). One lock per lane
  name: a lane's builder, reviewers and gate agents share it. Lane names are fixed (`integrator`, `hc-hud` ...
  `hc-tasks`, `hc-gate`; wave 0c added `hc-dock-o1`, `hc-dock-o2`, `hc-index`; pitch4 added `hc-dare`, `hc-indexrail`, `hc-fold`; `hc-pins` came after it, then `hc-small`, `hc-small2`; `hc-cards-srv` is hc-cards' I2 server stage on its sister branch; `hc-chest` the chest money lane; `hc-merge-cards` the integrator's merge of the two; `hc-small3` the small-fixes lane after it); a typo exits 2.
- **A lane slot starts** only when, under one short mutex (an OS lock on `slots/_gate.lck`, freed by the system if
  its holder dies, so it never goes stale): there is no `suite.lock`; fewer than 3 lane locks; the lane's own lock is
  free; at least **2.0 GB** of physical memory is available; no other slot started in the last 60 s. Otherwise it
  waits (a poll every 20 s, printing why) up to `--wait` minutes (default 60), then **exits 75 without running**. A
  whole-suite command (`smoke.py` without `--only`, **with or without `--mesh`** (PLAN.md 2.5 lists `--mesh` as a
  whole-suite point), `run_checks.sh` without `--only` / `--static`) is refused under `--lane` (exit 2); the lane
  form of a mesh run is `smoke.py --quick --mesh --only <names>`.
- **The lock is held until the command has ended**, whatever happens to the wrapper's own stdout: a reader that
  leaves early (`| head`) only stops the echo; the log gets everything and the end stamp carries the command's real
  exit code.
- **`--suite`** makes `suite.lock` at once (no slot starts from then on), waits until no lane lock is left and
  **3.9 GB** is available (while short it prints the five largest processes; it closes nothing), and holds the lock
  until the command ends.
- **Logs**: the default is `slots/logs/<lane>_<time>_<id>.log`. `--log FILE` is relative to the current folder: in a
  lane worktree that is the worktree, **not** the main checkout's evidence folder the integrator reads, so use
  `--log-name NAME` (a plain file name) for gate evidence: it writes
  `<main checkout>/.superpowers/held-calls/evidence/<lane>/NAME` (suite runs: `evidence/suite/NAME`). Either way the
  file must not exist yet. The command's **stderr is merged into its stdout** (one stream in the log); the wrapper
  sets `PYTHONUNBUFFERED=1` and `PYTHONIOENCODING=utf-8` for it (unless already set), so a Python command keeps its
  out / err order.
- **No `PYTHONIOENCODING` needed for the wrapper itself.** It prints its own lines (and `--status`, `--check-log`)
  as UTF-8, and a character the stream cannot encode is written as a backslash escape, never an error; so the
  Hebrew folder in the main checkout's path, or a non-ASCII argument, never silences the echo or crashes a run.
  (If `PYTHONIOENCODING` is set, its encoding is kept and only the error handling changes.)
- **Stamps**: the log starts with `HC_RUN lane=... avail=...GB start=... id=... slot=... pid=... cmd=...` (a CR or LF
  inside an argument is written `\r` / `\n`, so the stamp stays one line) and ends with `HC_RUN_END lane=... exit=N
  status=ok|failed|killed|interrupted|fail_lines end=... secs=... id=...`; both are also written to `slots/runs.log`. **A gate
  log without both stamps is not evidence**; `--check-log` checks them against the ledger and prints the command's
  exit code. `status=killed` (a memory exit code or a MemoryError) means run it again, alone. `status=fail_lines`
  (hc-small3): the command exited 0 but printed FAIL lines (a line starting `FAIL` / `FAILED` after spaces, or smoke's
  `smoke test: N passed, M failed` with M > 0; a watchdog or a shell loop over a list exits 0): read them; the ledger's
  end entry counts them (`fail_lines`). The wrapper returns the
  command's own exit code, Windows crash codes above 2^31 (`0xC0000005`, `0xC0000017`) included; the end stamp is
  the source of truth.
- Also lane names: `hc-obbypay` (the obby money lane after `hc-small3`, `WAVE_hc-obbypay.md`), `hc-obbypay2` (owner
  decisions 53 and 54, `WAVE_hc-obbypay2.md`), `hc-lagpad` (owner decision 59, `WAVE_hc-lagpad.md`), `hc-playbugs1` (the
  owner's playtest bugs of 2026-12-26, `WAVE_hc-playbugs1.md`).
- **Stale locks**: a lock whose wrapper and command PIDs are both gone (or reused: the recorded start time differs),
  or a folder with no `owner.json` for 2 minutes, is removed at the next poll or `--status` and noted in
  `slots/stale.log`, so a killed agent cannot block a lane for ever. An `owner.json` that exists but cannot be read
  at that moment counts as a live lock. Writing and freeing a lock retry while another process has its `owner.json`
  open (Windows refuses a replace or delete then). The wrapper never kills a process.
- A command run by the wrapper that calls it again for the same lane (or anything inside `--suite`) runs in the
  parent's slot (stamp `nested=<id>`), at any depth; the parent's lock must exist and carry the id in `HC_RUN_ID`,
  else exit 2. Asking for another lane from inside a lane's slot exits 2.
- `test_hc_run.py` runs the real wrapper against a temporary slots folder with the memory faked
  (`HC_RUN_SLOTS`, `HC_RUN_FAKE_AVAIL_GB`, `HC_RUN_POLL_S`, `HC_RUN_SETTLE_S`). The wrapper honours those overrides
  **only** for a folder that is not the real one, so they cannot loosen the rule for real runs.

## Place verifier: is the place file up to date?

`verify_place.py` checks a Rojo-built place against `src/` (Python 3 only, no other packages): every
`src/**/*.lua` must be in the place at its path with the class Rojo 7 gives it (`*.server.lua` Script,
`*.client.lua` LocalScript, any other `.lua` ModuleScript) and a Source identical to the file on disk; sub-folders
must be Folders, no two siblings may share a name, the place may hold no script that `src/` does not have, and the
`$properties` of `default.project.json` (the lighting technology, the Lighting Sky's six faces) must be there; a content
id such as a Sky face must hold the same id (Rojo 7.7 stores `SkyboxBk` .. `SkyboxUp` as `SkyboxBackContent` ..
`SkyboxUpContent`; `test_verify_place.py` pins that). It names every mismatch (with the
first differing line) and exits 1, so run it after every rebuild:

```sh
rojo build default.project.json -o play/NimbusClimb.rbxlx
python3 tools/verify_place.py                     # or: python3 tools/verify_place.py other.rbxlx
```

## Tycoon economy simulation

`sim_tycoon.py` replays the Phase 5 tycoon homes (11 stations, TycoonCatalog Version 5: roaming garden pets that poop
Cloud Cash, the 40-level Berry Farm, berries and the Berry Basket, feeding that spends berries, EVOLVE at 20 / 50 with
the level bonus x1.5 / x1.875, pets growing to level 100, prestige with x1.5 prices per star, the Vault's offline
coins) for an active player and 120 typical ones (3 prestige runs each), prints when each milestone is reached (first
paid pad, Villa, first prestige, first EVOLVE, later runs, prestige Gems per hour) and checks the 13 pacing targets of
ARCHITECTURE_V3.md "Phase 4 build contract" 3.12 / 8.3 (kept by "Phase 5 build contract" 12.3): it must print
`ALL TARGETS MET`. Its constants block mirrors `src/shared/TycoonCatalog.lua` (and the pet data of `PetCatalog` /
`Config`): change both together (the smoke test `p2_economy`, `tools/smoke_p4_economy.lua`, fails while they
disagree).

```sh
python3 tools/sim_tycoon.py                          # timeline of one player + Monte Carlo + targets (~20 s)
python3 tools/sim_tycoon.py --quiet                  # summary only
python3 tools/sim_tycoon.py --ring 0.08              # a kid who climbs the Champion Ring regularly (+8% Cash)
python3 tools/sim_tycoon.py --dungeon 0.1            # a Dungeon run every 10 minutes (the room Cash + the chest)
python3 tools/sim_tycoon.py --ring 0.08 --dungeon 0.1   # the Phase 5 gate run: must print ALL TARGETS MET (C10)
python3 tools/sim_tycoon.py --mode combat            # the timeline player only gets Combat pets
python3 tools/sim_tycoon.py --check                  # catalog == sim: tables, pads, income, berries, the fold (lupa)
python3 tools/sim_tycoon.py --migrate5               # 300 Phase 4 homes on their first Phase 5 load (the fold)
python3 tools/sim_tycoon.py --plan yard.png          # the yard from above: stations, pads, the garden (lupa + Pillow)
python3 tools/sim_tycoon.py --quiet --daily --grant 2000@3,200   # a free player: the daily gifts + the Sky Trove at minute 3
python3 tools/sim_tycoon.py --quiet --cash-mult 2 --xp-mult 2    # both x2 passes
python3 tools/sim_tycoon.py --quiet --cash-mult 2 --xp-mult 3 --dungeon 0.1 --daily --grant 2000@3,200   # the worst case
```

* `--ring R`: Champion Ring Cash as a share of garden income (0 by default). `--dungeon N`: Dungeon runs per minute
  of play (0.1 = one every 10 minutes; a run takes 3 minutes + 15 s per floor away from the yard and pays the room
  Cash of 5.2 plus the expected chest). Both start at minute 30, after the tutorial's home chapter. The C10 floor of
  the first Prestige is 115 minutes for the player who runs both (120 otherwise). `--feed` is kept for old command
  lines but unused since Phase 5 (feeding spends berries, not Cash).
* `--check` loads the real catalog (and PetCatalog) with lupa and compares every constant, `AvailablePads` (incl.
  `PriceAt` with stars and `LegacyPrices`), `SignedPads`, `FoodOf`, `GardenSlots`, `IncomePerSecond`, `PileSeconds`,
  `ScoopRadius`, `BasketCap`, `FeedBerries`, `OfflineEarnings`, `FoldLegacy` and `StationsAfterPrestige` on random
  homes, `FeedXp` / `TrainCost` / `TrainSeconds` at every level and rank, and runs `Validate()`.
* `--migrate5` imports the frozen Phase 4 sim (`tools/fixtures/sim_tycoon_phase4.py`) by path, stops 300 Phase 4 homes
  (18 stations) at random moments, folds them with the Phase 5 rules (plants -> Berry Farm with the food floor, the
  Coin Magnet -> LegacyMagnet, old decor -> DecorCredit) and gates on: Home Level never down, no dead end, and a median
  time-to-the-next-pad ratio <= 1.0 in every house tier / star bucket. (The Phase 3 `--migrate` is gone.)
* The store round (2026-11-04) knobs: `--cash-mult M` (float, default 1: scales ONLY the wallet credit at the scoop and
  the Ring / Dungeon Cash, the x2 Cash pass), `--xp-mult M` (float, default 1: the feed XP, the x2 Pet XP pass or a
  potion; battle XP is `sim_battle.lua`'s `xpmult=N`), `--daily` (pays the `Config.Daily` ladders on the sim clock: the
  streak cell at minute 0, the play tiers at 10 .. 180 minutes), `--vip` (doubles the Cash / Tokens streak cells of
  `--daily`) and `--grant CASH@MIN,TOKENS` (a one-time grant, repeatable; the Sky Trove is `2000@3,200`, its Tokens
  spent as Cloud spins; a malformed value exits 2). `main` reads them only on a plain or `--quiet` run (`--check`
  returns before them). The pacing targets stay fixed; the four speed targets use the paid band `TARGETS_PAID(m)` with
  m = max(cash-mult, xp-mult, 1): Villa (25 / m, 40) min, first prestige (120 / m, 180), first EVOLVE (40 / m, 100),
  prestige Gems per hour up to 135 x m.
* The wave-2 knobs (held-calls, 2026-12-07; `.superpowers/held-calls/PLAN.md` 2.6), **all off by default**: with none of
  them a run prints what it printed before they existed. Their numbers are the ones the owner approved and sit outside
  the constants block, because the game gets them only with wave 2b.
  `--pity` (I13: a sure top egg on spin 100 / 40 / 50 / 75 of a dry run on Cloud / Storm / Sky / Celestial; any top
  egg starts the count again). `--index [SETS]` (I14: a set's prize, 150 to 30,000 Tokens, at the minute this player's
  own rolls finish the set, and +1% Cash a claimed set up to +7%, one more factor of the Cash multiplier; `SETS` =
  sets held from minute 0, whose prizes are not paid again; `--index 7` is the perk at its cap. Sets held from minute
  0 move the paid band like `--cash-mult` does, a set claimed on the way moves no target: this is the one target line
  the knobs changed, `TARGETS_PAID(max(CASH_MULT x index_held(), XP_MULT, 1))` in `run_report`, and the owner may
  still turn it (question 3 of `.superpowers/held-calls/KNOBS_REPORT.md`). A roll gives rollable pets only, so the
  sim's player can finish Common to Legendary; a set paid twice stops the run with an error). `--obby-once [SCHEDULE]` (I15: the one-time obby Tokens,
  each flag once; no value = the numbers page's new player, 275 Tokens by minute 90; or
  `MIN:Level:flag+flag,...`). `--tasks [TOKENS]` (I5: the day's three of the five tasks, 65 to 80 Tokens, every play
  day, or a flat number a day; `--gems --tasks` adds the weekly's 5 Gems a week). `--double HOURS --battle-tokens
  PER_HOUR` (I4: HOURS x PER_HOUR Tokens a play day; the rate is a stated input, because the sim has no battle
  Tokens of its own; the page's model has 135 for a new player). `--day-minutes MIN` (the play day of `--tasks` and
  `--double`, default 30). Knob Tokens share one wallet and buy Cloud spins at 50, the way `--grant`'s Tokens do;
  what is left waits for the next Tokens. The wallet counts in fractions, so every 50 Tokens are a spin at any
  `--battle-tokens` rate (at 200 an hour a float wallet once held 49.999999995 after a day's 50). With a knob on, the
  report adds two `wave-2 knobs` lines.
  (lane hc-small2, report only: no target reads it) `--obby-chain LEVEL:CASE[:PACE] [--obby-minutes MIN]`: chained
  obby wins of LEVEL the last MIN minutes (default 10) of each play day, the kid away from the yard meanwhile (no
  scoops, so no purchases); each win pays its haul (0.85 of the course's Tokens + a win bonus) into
  the knob wallet, and the report adds `obby wins, Tokens, Cloud spins`. CASE is the wait between two wins: `pad` (the
  end screen, the walk back, the party countdown, the intro; the full bonus, `Config.Match.TokenBonusOnWin`), `note`
  (the game's rule: Play again after the 3.5 s note, solo too since lane hc-obbypay; a day's first win came from the pad
  and pays in full, each later one `TokenBonusOnAgain`, lane hc-obbypay2) or `instant` (the solo rule before them: the
  tap and the intro, the full bonus). PACE is the runs'
  (`typical`, the default, `good` or `clean`). Read its first prestige with care: nobody can prestige while the kid is
  away, so with 10 of 30 minutes many players land on minute 90 or 120 exactly and the median jumps between them
  (`.superpowers/held-calls/WAVE_hc-obbypay.md` 4.2 reads 1,200 players with the chain at any time of the day).
  `--obby-rates` prints wins, Tokens and Cloud spins an hour for every level
  and pace (the numbers page's medians: typical / good / clean) in the three cases and exits 0. Both read
  `src/shared/Config.lua` (Match.PartyCountdown / IntroCountdown / EndScreenSeconds / TokenBonusOnWin / TokenBonusOnAgain) each run;
  the run times, the 0.85 share, the 5 s walk, the 2 s tap and the 3.8 s note are assumptions it prints (the note
  measured on the server since: 3.57 to 3.77 s from a solo tap to the new match).
* Exit status 1 when a target is missed (or `--check` / `--migrate5` finds a problem).

### The knob checks: `test_sim_knobs.py`

| Run | What it does |
|---|---|
| `py -3.12 tools/test_sim_knobs.py` | 56 checks, about 3.5 minutes, light (no slot). One check per knob with the approved numbers: `--pity` (over 200,000 seeded pulls a machine the top egg's rate is p / (1 - (1 - p)^N), 2.31 / 5.74 / 3.84 / 2.56%, within 0.1 point, and no dry streak reaches the count), `--index` (54,810 Tokens for every set, each once, at the minute its set completes; the perk x1.03 with three sets, never over x1.07; x2.14 on the pass, not x2.07; the perk pays on the Ring and Dungeon Cash too, like `--cash-mult`; a set claimed during the run raises the Cash factor from the next scoop on, `Result.cash_factor`; a set paid twice stops the run instead of hanging), `--obby-once` (1,695 Tokens for every flag, nothing on a second clear), `--tasks` (65 to 80 Tokens a sim day, never a fourth task; 5 Gems a week in `--gems`), `--double` (exactly H x R Tokens a sim day, nothing with either at 0). `--obby-chain` / `--obby-rates` (lane hc-small2, report only; 9 checks, the last lane hc-obbypay's PACE: it reads the real `Config.Match` and moves with a copy whose PartyCountdown is 30, only the pad case, by 15 s; instant < note < pad between two wins at every level and pace; the shipped pay, lane hc-obbypay2: a session's first win with the full bonus, in the note case each later one with Play again's, so a typical child earns the pad's Tokens an hour within 5% on every level; a 120-minute run of four 30-minute days pays exactly 4 x floor(600 s / loop) wins, their haul in the wallet and floor(Tokens / 50) Cloud spins, with nothing bought while the kid is in the chain; the command line prints `simulate()`'s and `obby_loop()`'s numbers and refuses a bad LEVEL:CASE or minutes as long as the day with exit 2). **The wallet**: every 50 knob Tokens are a Cloud spin at any rate (worked out again in fractions; at 200 an hour a day's 50 buy their spin at minute 14, like a grant of 50 Tokens there; five rates, 250 and 100 an hour among them, are compared purchase for purchase with grants of 50 Tokens at the exact minutes, so a plain float wallet, which buys a spin a minute or a day late and often ends with the same count, turns red). **The command line**: every flag alone and all at once through `sim_tycoon.py --quiet --mc 3`, so a dead flag turns red; `--double` / `--battle-tokens` also with the mid player's 0.375 / 516 / 90-minute day; and the Monte Carlo players (every target is judged on them) get the knobs: their first prestige and knob line are `simulate()`'s with the same knobs. **Held sets** (owner question 3 may turn it): `--index N` is judged on the band of `--cash-mult` x1.0N. And **off = identical**: the six matrix rows, the plain player, `--gems` and `--check` print byte for byte what the commit before the knobs printed (`2641cb90`; the saved prints are in `.superpowers/held-calls/evidence/integrator/knobs_rows_base_2641cb90/`). |
| `... --skip-rows` | The knob checks without the row diff (about 1 minute; not the gate). |
| `... --save-base` | Writes the saved "before" prints again from `git show 2641cb90:.../sim_tycoon.py`. |
| `... --cross-check [--json FILE]` | About 8 minutes. Runs the sim rows of the wave-2 numbers page (`pitch2/numbers/model.json`: `obby_sim`, `tasks.sim`, `index.sim`, `combined_sim`) once more through the knobs and compares: Villa and first prestige within 2 minutes, the same verdict lines. Exit 1 when a row disagrees: that is a question for the owner, never something to tune away. |

A sim change that moves the no-knob rows on purpose (a retune) makes "off = identical" red by design: the saved prints
belong to the knobs commit, so take them again from the new base and say so in the commit.

## Battle balance simulation (Phase 5)

`sim_battle.lua` runs the **real** battle engine (`src/shared/BattleSim.lua` on the numbers of
`src/shared/BattleCatalog.lua`, with PetCatalog / PetKeys / TycoonCatalog) inside the Roblox mock under lupa, like
`smoke.py`, and prints a balance report with `TARGET ok / MISS` lines for the Phase 5 battle system (one fighter you
steer, two helpers with buffs, three lives; ARCHITECTURE_V3.md "Phase 5 build contract" 12.3). It boots the mock by
itself (run it from the repo root), so no Python wrapper is needed beyond lupa:

```sh
python3 -c "import lupa.luajit21 as L; L.LuaRuntime().execute(open('tools/sim_battle.lua').read())"
SIM_BATTLE="quick only=duels,raids" python3 -c "import lupa.luajit21 as L; L.LuaRuntime().execute(open('tools/sim_battle.lua').read())"
```

* `SIM_BATTLE` options: `quick` (fewer seeds, ~20 s per section) or `full` (the default), `seeds=N`, `only=a,b`,
  `xpmult=N` (the store round: the x2 Pet XP pass / potion; every XP the progression pays through `addXp` is
  multiplied; the balance matrix runs `SIM_BATTLE="quick xpmult=2"` and expects no `  MISS` line), `verbose` (section
  timings). The sections:

  | Section | What it measures (targets) |
  |---|---|
  | `roster` | every pet's battle numbers (UnitStats, role, walk / run speed, buff, element attack) |
  | `fighter` | the played kit against a passive NPC of k x its power (kit factor 1.25-1.7); mirror fights 6-45 s, none at the Ring's 90 s |
  | `support` | Support (Economy) pets: DPS ratio 0.65-0.75 of Combat pets; a Support fighter beats 2 x puddle_frog L8 in 10-60 % of seeds |
  | `levels` | level beats rarity (battles only): a L30 Common beats a L1 Secret (mean >= 93 %), a L100 evolved Common an unevolved L50 Secret (mean >= 80 %), a Secret stays the stronger pet at equal level and stage |
  | `duels` | mirror duels per stage with scripted players on both sides: fair (40-60 % overall, 30-70 % per stage), no draws; the element counter (Water bubble_axolotl vs Flame maple_fox L10, neutral helpers, the wheel on vs off): it decides an even fight (>= 90 %) and is worth x1.15-1.45 TeamPower; an evolved mirror (3 L50 Legendaries, Evo 2, so reach x1.3 on both sides, 128 seeds) stays 40-60 % with no draws |
  | `raids` | per boss and fight tier (`SIM.RaidTeams`, `SIM.Targets.Raid`), a team near the top of the tier with the default trainer: solo <= 15 %, 3 teams 25-55 %, 8 teams >= 70 % (the 12-seed `full` run is the judge: `quick`'s 4 seeds are noisy); group fights, won and lost, last 100-240 s and none times out; a dare is harder; the lethal attack spares a dodging fighter and kills a standing one, and a fighter frozen just before keeps 2.5 s of its warning; joins / leaves; idle alts |
  | `ring` | the owner's wall with run XP (`SIM.Targets.Ring`): 3 L1 Commons 2-4 rounds and round 5 in <= 10 % of seeds, the Legendary, Secret, L50 and maxed bands; round 1 for every single level-1 rollable pet; shown level and power never drop |
  | `dungeon` | floor 1 for 3 L1 Commons (room 1 >= 90 %, room 2 40-60 %, clear < 15 %) and 3 L7 Commons; the eased room (`DungeonWave` opts) for every single level-1 rollable pet; the team ladder (`SIM.Targets.Dungeon`); a 4-party gains a floor |
  | `progress` | a new player's pace with real run XP: minutes to Ring 5, floor 1 and Ring 10 (`SIM.Targets.Progress`) |
  | `training` | trained / evolved TeamPower ratios; trained mirror duels fair, evolved reach on both sides; trained raids 100-240 s with the evolved team's real reach |
  | `move` | the character patterns (random targets + an r 14 circle) at the legal run speed with a 200 ms feed delay for mochi_slime L1 / sunbeam_bear L20 / stormfang L50: the server fighter keeps up (gap <= 0.5 stud, zero leashes); a straight run-off is leashed after 3 s |
  | `forms` | evolved forms (spec 2026-11-01): one pet alone against a High Storm Titan for 60 s with the boss's HP pinned, per special kind and per element at stage 1 and 2: the damage with the form against the same pet at the same stage with no form (x) and against stage 0 (raw); the bands per stage, stage 2 >= stage 1, stage 0 untouched |
  | `perf` | a 16-fighter raid with minion waves steps in well under 1 ms |
  | `progression` | the XP and Cash behind each stage, `Validate()` |

* Change a number in `BattleCatalog` -> re-run the sim. The smoke scenario `p5battle_balance`
  (`tools/smoke_p5_battlecore.lua`) loads this file as a library (`SIM_BATTLE_LIBRARY = true`) and runs a short
  subset; `p5dgn_balance` (`tools/smoke_p5_dungeon.lua`) uses `SIM.Teams`, `SIM.Targets`, `SIM.floorSummary` and
  `SIM.ladder`.
* The scripted player (`SIM.Player`) moves a simulated character at the fighter's legal run speed (`SpeedOf`), feeds
  `Move`, presses ATTACK / ELEMENT / SPECIAL / the buffs, swaps and dashes out of wind-ups and telegraphs after a
  human-ish delay (options: dodge share, delay steps, buffs, swap, element). `Auto = true` teams are driven by the
  engine's own AI (tests only; BattleService never sets it). The Phase 3 / 4 sections (`trials`, `dodge`, `specials`,
  `extremes`, `elements`, `level100`) are gone with the Trials and the old per-slot RETREAT (today's RETREAT is the boss raids'
  R button: `smoke_evo_retreat.lua`; it presses nothing in the sim, so no section reads it).
* `tools/sim_measure.py` (feel-balance, 2026-11-10) runs `tools/sim_measure.lua` on the same real modules, read-only:
  `py -3.12 tools/sim_measure.py "raid <boss> <tier> <players> <seeds> <standoff> <on|off>;..."` (on|off = the real
  cast) prints a cell's win rate with what hits the melee and the ranged fighters, where they stand, and the specials
  per fighter-minute. A second argument runs another Lua file in its place (the fit's own scans). The `raids` table
  reads 48 seeds a solo and a 3-team cell in full (feel-balance review; it was 12, where one seed was 8 points), 6 for
  8 teams; quick reads 12 / 4 / 2: read a noisy cell at 96 seeds before changing a number for it.
* **The C16 ladder: an opt-in mode, never a section** (held-calls `PLAN.md` section 4, C16 step 1; lane `hc-arena`).
  `SIM_BATTLE="ladder out=DIR"` runs `SIM.raidLadder(opts)` and nothing else: per fight tier it walks the tier's
  reference team (`SIM.RaidTeams`) down a ladder of rungs (the same species, Tier, Evo and Train; only Level moves,
  every pet by the same number of levels inside the tier's own Level range: the top, the reference, every 4 levels
  down, the bottom) and fights each rung against every boss alone, in three and in eight
  (`SIM.raidCell`, seeds 1..24 / 24 / 12). Then, for each goal the owner's question Q4 offers (A: eight teams win at
  least 70 % on **every** boss; B: three teams win at least half on every boss), it runs the levels between the lowest
  rung that meets the goal and the rung under it one at a time, and the picked rung and the rung under it with **48
  seeds** in the goal's group size (a pick that fails with 48 seeds moves up, one whose lower neighbour passes moves
  down; a goal no rung meets is "none **at any rung of the ladder**", after 48 seeds at the tier's top rung and at
  the sweep's best rung, both named, with the levels that were run with 48 seeds listed (the other levels were not);
  a rung above the pick that fails is named `NOT MONOTONE`; a pick at the tier's bottom whose every sweep rung
  meets the goal is the tier's **floor for the reference species, not a threshold**, and that is said only after
  every sweep rung under a full score with the sweep's seeds was run with 48). N = the picked
  rung's `BattleCatalog.TeamPower` rounded up to two significant digits.
  **The rungs hold the species fixed, so N is a number for the reference species.** The game's own teams are fought
  beside them (`SIM.ladderGameTeams`: every `SIM.Stages` team in the fight tier of its highest pet, and the tier's
  `SIM.RaidBottom` team), 48 seeds a boss in each goal's group size. A pick is **flagged** when a game team at or
  above N fails its goal (the table: `N DOES NOT HOLD for the game's own teams`; the fixture: `GameTeamsHold = false`,
  `GameTeamsFail`), a "none" when a game team meets it (`GameTeamsMeet`). `SIM.ladderNHolds(fixture, tier, goal)`
  answers whether an N may be taken; `hc_c16_recommended` (C16's step 3) must ask it.
  It writes `DIR/C16_recommended_cells.txt` (one line a finished cell: a killed run resumes from it; a line is read
  again only under the same tier numbers, `BossRules` and boss numbers, whose marks are in the line; delete the log
  after any other balance change), `DIR/C16_recommended_table.txt` (the table) and, **from an official run only**
  (every tier, every boss, at least the seeds above, the game's own teams), `tools/fixtures/c16_recommended.lua` (per
  tier the candidate N of each goal, its rung and seeds, the game-team rows and flags, how many cells were read from
  the log, and three recorded fights for a drift pin, one a group size). Knobs: `tiers=a,b`, `bosses=a,b`, `step=N`,
  `seeds1=N` / `seeds3=N` / `seeds8=N`, `confirm=N`, `out=DIR` (no spaces; relative to the working directory),
  `fixture=PATH`; any run with fewer seeds, tiers or bosses is a TRIAL run (its table says so, no fixture).
  A run that is REFUSED (no `out=`, an unknown tier or boss) ends in an error, so the process exits non-zero.
  `SIM_BATTLE="ladder cost"` times one fight alone, in three and in eight a tier and prints the run's expected length,
  writing nothing. Heavy: through `hc_run.py`, never inside smoke. Its checks are
  `hc_c16_ladder_*` in `smoke_hc_arena.lua` (one a knob, and `hc_c16_ladder_gameteams` for the game's own teams).
  What the game shows of the table (`BattleCatalog.RaidTiers`: `Recommended` 570 on Mid and 9400 on High,
  `RecommendedParty` 8, none of the first on Starter and Max) is pinned to `tools/fixtures/c16_recommended.lua` by
  `hc_c16_recommended`: a new ladder run that changes the fixture turns it red, and the catalog follows only on the
  owner's word.
* `tools/sim_battle_same.py --base <ref> [--args "quick" ...]` proves an opt-in mode left the report alone: it runs
  the base ref's `sim_battle.lua` and the working file with the same option string (default `quick` and
  `quick xpmult=2`, the balance matrix's row; `--args ""` is the full run), each in its own process on the same `src`,
  both on one counting clock (the report prints wall times), and compares the two outputs **byte for byte**; exit 1
  and the first differing line when they differ. Heavy: through `hc_run.py`.

## Model renderer: see the voxel art without Studio

`render_model.py` builds a model with the **real** game modules (inside the same lupa + `robloxmock.lua` world that
`smoke.py` boots, via `dump_model.lua`) and draws it with a small numpy + Pillow rasteriser: orthographic views,
flat Lambert shading with a key light from the upper front-left, Neon glowing, Glass/transparent parts blended,
thin outlines on silhouettes. Needs `lupa`, `numpy` and `Pillow`. A pet takes about a second, the whole lobby a few.

```sh
python3 tools/render_model.py pet:stormfang -o stormfang.png          # 2x2 sheet: front, 3/4, side, back
python3 tools/render_model.py pet:cloudy_dragon:Low -o low.png        # Low detail (followers of other players)
python3 tools/render_model.py species:Fox -o fox.png                  # a species with a neutral sample look
python3 tools/render_model.py --grid -o pets.png                      # every catalog pet, labelled (pets:Low, species)
python3 tools/render_model.py token:golden --views front,side -o coin.png
python3 tools/render_model.py skydragon --views side,top -o dragon.png
python3 tools/render_model.py lobby --views threequarter,top --size 1400 -o lobby.png
python3 tools/render_model.py lobby --box -125,270,-125,125,360,125 --views top -o plaza.png   # crop (world studs)
python3 tools/render_model.py lobby+npcs+storm-altar --views top -o village.png
python3 tools/render_model.py module:server/Services/LobbyBuilder:Build -o any.png   # generic; add :lobby to pass LobbyInfo
```

* Evolved forms (`PetBuilder.Build(def, { Evolved = true })`): `pet:<id>:Evolved`, `pet:<id>:EvolvedLow`, and the sheet
  `python3 tools/render_model.py --grid pets:Evolved --views hero --margin 0.95 -o evolved.png` (the `hero` view is
  lower and more from the side, `--margin` lets the model fill more of each cell).
* Second evolutions (`PetBuilder.Build(def, { Evolved = 2 })`, Epic pets and up): `pet:<id>:Evolved2`,
  `pet:<id>:Evolved2Low`, and the sheet of the 13 pets that have one:
  `python3 tools/render_model.py --grid pets:Evolved2 --views hero --margin 0.95 -o evolved2.png`.
* Targets: `pet:<id>[:High|Low]`, `species:<Species>[:High|Low]`, `lobby`, `npcs`, `storm-altar`, `skydragon`,
  `token[:golden]`, `module:<path>:<func>[:lobby]`, several joined with `+`, or a `.json` dump from `--json`
  (`storm-altar` needs `server/Services/StormAltar.lua`; `npcs` and `storm-altar` build the lobby first).
* Phase 3 targets: `arena` (workspace.BattleArena from `ArenaBuilder.Build(lobbyInfo)`: island, colosseum, duel rings,
  boards and the bridge (since Phase 5 the Ring and Arena gates stand in the Gate Court); `lobby+arena` with `--box`
  shows the plaza link) and `pocket[:<index>]` (one private battle pocket from `ArenaBuilder.BuildPocket`).
* Phase 3 bosses (`shared/BossBuilder.lua`): `boss:<bossId>[:<pose>[:High|Low]]` (pose Idle | Windup | Attack |
  Basic | Enrage | Hurt | Down at its strongest moment; `Windup/chain` picks the attack id, a trailing `!` shows it
  enraged, e.g. `boss:storm_titan:Attack/slam`, `boss:lava_golem:Enrage!`) and `bosses[:<pose>[:Low]]` (the roster).
* Phase 3 battles (`client/Controllers/BattleController.lua`, client world): `battle[:<duel|raid>[:<seconds>[:specials]]]`
  steps a real BattleSim at 10 Hz and feeds it to the real BattleController the way BattleService sends it, then dumps
  what the client drew (`workspace.ClientBattle`: unit models, boss, telegraphs, effects). `battle:raid:9` catches the
  boss's first telegraph filling; `:specials` fills the local team's meters and casts every special just before the
  dump, e.g. `python3 tools/render_model.py battle:raid:9:specials --views threequarter,top --size 1400 -o raid.png`.
* Phase 4 targets (homes where pets make the money): `home:<StationId>[:<level>|all[:<open>]]` draws one home station
  with HomeBuilder (`Press1`..`Press4` are the food plants Berry Bush / Carrot Patch / Cloud Melons / Starfruit Tree,
  `Collector` the Coin Magnet, `Kitchen` the Food Machine, `Gym` the Training Place, `Garden` with `<open>` places),
  `homerow:<StationId>[:<levels>]` puts several levels side by side, `homegardens[:<level>[:<opens>]]` several open
  counts; `homegarden[:<open>[:<level>]]` and `hometrain[:<level>]` (client world) are the Pet Garden with a pet on
  every open place and its coin piles, and the Training Place with a pet on every mat, drawn by the real `HomeFx`;
  `pocket:ring` is the Champion Ring pocket (`ArenaBuilder.BuildPocket(1, "Ring")`) and `portal:home` the home portal
  `HomePortalFx` draws, e.g. `python3 tools/render_model.py homegarden:12:8 --views threequarter,top -o garden.png`.
* Phase 5 targets: `lobby` is the whole lobby with the **Gate Court** (render it `--views top`), `gates` the five gates
  and the court alone (Phase 6: no Home gate), `gate:<Obby|Dungeon|Ring|Arena|Altar>` one gate with its pad (`WorldStyle.BuildGate`);
  `home:Press1:<1..40>` the Berry Farm at a level (and `home:<Id>:<level>` every other station), `homerow:House:1,2,3,4` /
  `homerow:DecorFountain:1,2,3` / `homerow:DecorFence:1,2,3` the tiers side by side, `homeplot:SkyCastle:pads` the whole
  plot, `homegarden[:<open>[:<level>]]` the Pet Garden with its 12 beds and the Food Bowl; `homeroam[:<t>]` (client world)
  a Sky Castle plot with 12 roaming pets and their Cloud Cash at time `t`, `followers[:walk]` another player's three
  followers (small, evolved, second evolution); the Dungeon (`DungeonBuilder`): `dungeon[:<kind>[:<variant>]]` one room
  template (Hall / Cellar / Cave / Bridge / Throne / Entrance / Corridor / Treasure), `dungeon:room:<kind>`,
  `dungeon:boss`, `dungeon:run[:<floor>[:<seed>]]` a built run as DungeonService places it (hall + corridors + rooms 1-2),
  `dungeon:floor[:<floor>]` every piece of a run at once and `dungeon:portal` the Dungeon gate; the renders cut away the
  ceiling and the two camera-side walls, e.g. `python3 tools/render_model.py dungeon:run:3 --views threequarter,top`.
  `pocket:ring` stays; the Trial pocket is gone. The sky itself is painted in Blender:
  `/tmp/claude-0/bpyenv/bin/python blender/sky/render_sky.py` (bpy 5.2, about 2 minutes) writes `branding/sky/*.png` and
  `blender/sky/preview_cross.png`.
* Views: `front` looks the model in the face (a pet's LookVector), `side` at its right flank (face to the right),
  `back`, `left`, `threequarter`, `top` (front at the bottom). All views of a sheet share one scale.
* Output: the PNG (part count in the bottom-right corner) plus the part count and bounding box on stdout.
  `--json dump.json` keeps the part dump (position, rotation matrix, size, colour, material, transparency, shape);
  `--dump-only` skips the drawing. Other flags: `--size`, `--cell` (grid), `--ss` (supersampling), `--outline`,
  `--echo` (show the game's print/warn output).
* Balls and cylinders are drawn as polyhedra and textured materials (Grass, Cobblestone...) as flat colour, so the
  render shows shapes, colours and proportions, not Roblox's exact lighting.

## Body shapes: `bake_bodies.py` (after a pet or boss sculpt changed)

`src/client/PetBodies.lua` holds the shape of every pet body mesh and boss: paw lines, the nose, and
the distance to the skin at 24 heights (a boss 48) and 16 directions. `src/client/PetBody.lua` reads it, so a bite is aimed mouth to
skin and a pet stands at the right height; a mesh part's own box holds the toes and the brow at once and tells neither. The numbers
come from the voxel sculpts the Blender meshes were made of, measured by the game's own `PetBody.Measure`:

    py -3.12 tools/hc_run.py --lane LANE -- py -3.12 tools/bake_bodies.py [--check]

About 20 s. The check `hc_mf_bodies` is red when a sculpt changed and nobody baked.

## Melee films: `film_melee.py` (the attack as the game really plays it, without Studio)

One scripted fight on the real client code (`BattleController`, `AttackFx`, `PetPoses`, `PetBuilder`, `BattleSim`) in the
mock, written down frame by frame and drawn as a film: 960 x 540 from the player's camera, a side strip, the caption (with
what was set up for the film) and a line of the bites; once at full speed, once at half. PLAN_melee1.md 4.1 to 4.4.

    py -3.12 tools/film_melee.py --list
    py -3.12 tools/hc_run.py --lane hc-melee-film --log LOG -- py -3.12 tools/film_melee.py s1_small_quick
    ... film_melee.py s8_elements          (hc-melee-fix: one bite of each of the eight elements; s8_elements_big: from a Secret pet evolved twice)

Out (default `.superpowers/held-calls/evidence/melee1/film` of the main checkout, `--out DIR`): `<scene>_<tag>.mp4`, `.gif`,
`.json` (per bite: where the mouth is, the run, the HP share, when each effect piece shows; flashes a second, HP start and
end), `sheets/` (pictures out of the finished film), `logs/<scene>_<tag>.bites.txt` and `.probe.txt`, `dump/`.
About 1.5 minutes and under 1 GB a film (the crowd about 4 minutes); the first film of a pet also builds its meshes.

**Another build** (a branch, a knob): film that branch's game code with this tool.

    ... film_melee.py s2_big_titan_behind --src <other worktree>/nimbus-climb --tag other --set Battle.Feel.Melee.Back=0.5

`--tag` names the files and stands in the caption; `--set` changes a `Config` value before any game code loads. The same
scene name gives the same seed, pets, camera and delay, so the films can be laid side by side. The length changes nothing:
the first 6 s of a 20 s run are the 6 s film, line for line.
`--stills 1.4,1.5` draws only those moments (`stills/*.png`); `--stage dump --secs 20 --tag long` only writes the bites.

**Films side by side**: `film_side.py` lays two finished films of one scene large next to each other (or up to five, three in a row), full speed
then half, each over its side view. (Lane hc-melee-swoop: the owner picked Swoop from five of these; it is the one melee look now, `src/shared/PetPoses.lua`.) `s3_heavy_duel_45` = the big bear at its full
size, in a duel, its enemy's own bites held back: the scene for a heavy pet side by side (in the Dungeon, `s3_big_heavy` and `s3_big_heavy_45`,
the builds since decision 69 draw it smaller than "now" does). A bite's `mesh` is measured from the front-most point of the pet; `nearest` = the
two bodies where they are nearest at any height: a big pet's crest stands over a small one's head while its nose is on it.

    py -3.12 tools/hc_run.py --lane hc-melee-swoop --log LOG -- py -3.12 tools/film_side.py OUT.mp4 --title "..." --crop 0,112,640,360 --panel "NOW=a.mp4" --panel "SWOOP=b.mp4" --note "..."

**Is the film true?** On a local copy put `tools/film_probe.client.lua` in StarterPlayerScripts (as a LocalScript), play the
same pets, paste the Output into a text file, then:

    py -3.12 tools/hc_run.py --lane hc-melee-film --log LOG -- py -3.12 tools/film_melee.py s2_big_titan_behind --stage dump --secs 20 --tag long
    py -3.12 tools/film_compare.py <film>/logs/s2_big_titan_behind_long.probe.txt studio.txt

(A duel ends when the enemy falls, scene 7's after about twelve bites: add `--bites 10`. Play the same pet, evolution and level as
`film_scenes.py` says: two pets of about one size also pass, the check cannot tell a wrong pet.)
It prints bite by bite and ends with PASS (0), NOT TRUE (1) or OPEN (3: something was not measured). The tool runs that same
script inside the mock with every film, so both sides are told by one ruler (`logs/*.probe.txt`; it also equals the film's own `*.bites.txt`).

| File | Does |
|---|---|
| `film_scenes.py` | the scenes: pets, distances, camera, delay, fps |
| `film_dump.lua` | plays the fight, writes parts, effects, numbers, bars; changes nothing in the game |
| `film_meshes.py` | the shipped meshes' triangles from the kit without Blender; refuses a key whose contentHash is not the game's |
| `film_draw.py`, `film_raster.lua` | camera, light, particles by Roblox's rules, words; the pixel loops (LuaJIT) |
| `film_compare.py` | a film's bites against the Studio probe's log |
| `test_film_melee.py` | 29 tests of the above: `py -3.12 tools/test_film_melee.py` |

True to the game: positions, poses, timing, effect pieces and their settings, meshes, camera, hit flash, where the fight
starts, and every number: HP, damage, shields and chances are `BattleSim`'s for these pets at these levels, nothing is
refilled or stretched (one bite takes about 0.6 % of a Mid Titan, so its bar hardly moves in 6 s: that is the game). A boss's
bar shows how many blocks the HUD has lit and its words; its frame is plain.
Set up, and said in each film's caption (`film_scenes.staged`): the boss's own area attacks and helpers are held back; special
meters stay empty, except in scene 6, where one real special is cast (Thorns: the bear's own shield; Double strike: the fox
carries the unicorn's Haste, which in the game only a fused pet can: no melee pet has it by itself).
Not the game: light and brightness (a simple daylight), Neon glow, the arena and its floor pattern, the avatar, sounds,
the exact random spot of a single particle. The camera is one fixed choice; from behind, a boss's damage numbers pop above the
picture (`s2_big_titan_45` looks from lower down and shows them).

## GUI renderer: see the 2D UI without Studio

`render_gui.py` boots the **real** client (`Main.client.lua` and every controller) in the same lupa + `robloxmock.lua`
world `smoke.py` uses, at the screen size you ask for, drives it into a scenario with the fake server events the smoke
tests send (`dump_gui.lua`), dumps every visible GuiObject of PlayerGui and draws the dump with Pillow. The mock lays
out UDim2 / AnchorPoint / AutomaticSize / UIListLayout / UIGridLayout / UIPadding / UIScale / UIAspectRatio /
UISizeConstraint; the renderer measures text with real fonts (the mock's layout engine is handed the same metrics, so
auto-sized pills fit their text) and draws ScreenGuis by DisplayOrder, siblings by ZIndex, rounded corners,
UIStrokes (box and text), UIGradients, legacy borders, TextScaled + UITextSizeConstraint, wrapping, truncation,
rich-text colours, the typewriter limit, colour emoji, Rotation, CanvasGroups, clipping and scroll bars. A dump takes
well under a second, a 1080p render one to three seconds.

```sh
python3 tools/render_gui.py lobby -o lobby.png                       # idle lobby HUD at 1920x1080
python3 tools/render_gui.py match --size 1280x720 -o match.png       # match panel, damaged HP bar, drained stamina
python3 tools/render_gui.py menu:Index:Mythic -o index.png           # a window (Inventory, Pets, Index, Shop, Stats)
python3 tools/render_gui.py tutorial:3 --grid -o tutorial.png        # 1920x1080, 1280x720, 390x844, 844x390 in one sheet
python3 tools/render_gui.py match --crop 0,920,420,160 --scale 3 -o hp.png   # zoom into the HP / stamina bars
python3 tools/render_gui.py npc --mark-small --boxes -o npc.png      # red frames on small text, every box outlined
python3 tools/render_gui.py gallery -o gallery.png                   # renderer check: one cell per feature, known values
python3 tools/render_gui.py portal:Hard:2 -o portal.png              # a portal's world GUIs (billboard + countdown face)
python3 tools/stroke_walk.py                                         # kit B: the stroke and contrast rules over every render scenario's dump
python3 tools/stroke_walk.py --casing --bare lobby shop              # + the casing rule, + texts with no plate and no outline
python3 tools/battle_hud_no_overlap.py --size 360x640 --scenario battle:raid:full -v   # the battle HUD's parts: no overlap, on screen, names whole
```

`battle_hud_no_overlap.py` (kit-b Pitch 2, keys lane) dumps 8 battle / dungeon scenarios (battle:raid, :raid:full,
:raid:ready, battle:dungeon, battle:duel, dungeon:run, :end, :wipe) at 360x640, 640x360, 667x375, 390x844, 844x390,
1280x720 and 1920x1080 and fails when any two of the keys, CHEER / BACK, the top card, the enemy rows, the fighter card,
each helper, the vitals card, the dungeon run chip, the result card, the currency strip and Roblox's stick / jump rings
come closer than 4 px (the run chip 6 px), measured by their ink (keys look r4: what render_gui paints of each part's
subtree, the strokes past its box, the target bracket, a helper's Lv tag, the hearts' pixel art and the hard shadow, not
the layout box; `tools/test_battle_hud_no_overlap.py` tests that measure offline); on the fighter card's own parts under
1 px apart; on a part off the screen; on a phone key under 44 px or CHEER / BACK under 40 px from MOVE / DASH / RUN; on a cut or
mid-word-broken name (laid out with render_gui's own text layout); on the full raid's pill rules (spec 06 A); on the
vitals card showing beside a phone's result card (spec 02 B); and on a portrait phone's top card not spanning the top.

`look_pins.py` (kit-b Pitch 2 fix6) pins every major the look reviews found as a check, at the eleven gate sizes (360x640,
640x360, 667x375, 720x405, 800x450, 844x390, 960x540, 390x844, 1024x768, 1280x720, 1920x1080) plus the sizes a review
named: K1 the raid boss name whole (every boss: `render_gui.py --boss shadow_hydra` renders another one), K2 the dungeon
run card's party row, I1 the roulette machines at 2 px cells or more (and the x3 plank's coin off its words), I2 the Secret
hero's texts whole and clear of its button, H1 the hero's hint whole on a phone, C1 / C2 / C5 battle_hud_no_overlap's
fighter-part, run-chip and card gap rules (C5 in the five battle modes and the run), and (fix6 look0) Q1 a helper's key
cap off its cooldown count and KO, E1 the dungeon's end card off the vitals card and the strips, D1 the Daily page's
header, chips and day tiles whole. (look:fix6b2) O3 reads the vitals card in the lobby, a match, the party pad and the
countdown; U1 reads the tutorial over a match (1-4 players), the pad and the countdown too, against every other HUD piece,
plus a portrait sweep; U2 the tutorial's titles whole at every step. `*_BACKLOG` in the file holds what kit-b 1a55f73
already has (measured by the same pin on kit-b's src): such a case passes while it is no worse than kit-b. `--list` says what each pin checks,
`--pin K1,I2` runs a few. The world guide's pins (MJ-A / MJ-B fin1, W1 / W2 pol1: the walk, the stop at 20 studs, the
pans at 6, 12, 23 and 60 degrees a second, the walk with a turning camera, and look0's 0.5 s hide cap there) are the
smoke list `guide_pins` (`smoke_kitb_world.lua`, travel_guide_walk's runner;
`NC_GUIDE_PINS_SIZES=640x360,1920x1080` walks a few sizes while working; `NC_GUIDE_TRACE=<file>` appends one line a frame:
the run, the arrow, the chip and the GuideSign's spot and box). (fix6b) Each walk runs in parts, one list a part, each
under its own `--scenario-timeout` (`WALK_LISTS` in `smoke_kitb_world.lua`: `travel_guide_walk`, `_pans`, `_pans_b`,
`_looks`; `guide_pins`, `_walks`, `_turns`, `_pan6`, `_pan6_b`, `_pan6_c`, `_pan12`, `_pan12_b`, `_pans`, `_sways`,
`_looks`, each about 3600 frames at most, ~190 s alone); `--only travel_guide_walk` or
`--only guide_pins` runs every part of that walk, and `--in-order` runs the named lists in the order given (`--only
guide_pins,travel_guide_walk --in-order`). Every part builds its own lobby with a fresh GateService (its Init runs once
a server).

`stroke_walk.py` (kit-b U6) dumps the render scenarios one at a time (default: all but the widget galleries, at 1920x1080;
`--grid` adds the other three sizes) and fails on any text with a classic stroke under an outline, or an outline on an
opaque panel (kit B "stroke or panel, never both"; the world signs mirrored into WorldMirror keep their one outline on
their plate). It also fails on the contrast rule (U6 review): a text with no outline must reach 3:1 (18 px and up) or 4.5:1
(below) against the opaque fill painted under its glyphs, a gradient read where the glyphs are and see-through plates
blended in (`render_gui.contrast_rule`; the client walk `kitb_text_contrast` and `SmokeCommon.Contrast` are the same rule).
The texts in `tools/fixtures/contrast_backlog.txt` are counted, not failed; the list only shrinks, and `--grid` over every
scenario names its lines no text hits any more. `--casing` lists Button-role texts in capitals and Tag / Title / Sign / Accent texts with lower case; `--bare` lists texts with no outline and no backdrop, the candidates for `Outline = "World"`. `--warn` only
reports.

* Scenarios: `lobby`, `title` (title card up), `match` / `match:hit` (a quarter second after a hit), `countdown`,
  `party` (portal party panel), `results`, `menu:<Window>[:<Tab or Index group>]`,
  `tutorial[:<step>[:open|fold|match[:<players>|:full]|party[:leader]|countdown]]`, `npc[:<n>]`,
  `dev` (owner panel), `dev:<scene>[:<arg>]` (that scene drawn with the closed DEV tile placed over it, e.g.
  `dev:dungeon:run` or `dev:battle:raid`: where the tile lands beside the run chip and the thumb keys), `toasts`,
  `gallery`, `portal[:<Id>[:<players>[:<studs>]]]`, or a `.json` dump written earlier with `--json`. `--list` prints
  them.
* `battle[:<mode>[:<phase>]]` (BattleController): the battle HUD fed by a real BattleSim stepped at 10 Hz through
  BattleState. Since Phase 5 this is the fighter / helpers HUD (see the Phase 5 scenarios below); the Phase 3 team rows,
  ATTACK, the old per-slot RETREAT and the regroup countdown are gone (a raid HUD shows the boss raids' RETREAT button next to
  Cheer up!). e.g. `python3 tools/render_gui.py battle:raid:ready --grid -o raid.png`.
* `arena[:<view>[:<arg>]]` (Phase 3 UI: MenuController's Team window, ArenaController): a profile with a battle team,
  trophies and a few Dungeon floors cleared, then `team` (default), `newteam` (empty presets),
  `duels` / `raid` / `leaders` (the Arena panel's tabs, with two
  more players to challenge, a running raid, Double Rewards) or `side` (no window: the duel invite, the queue and the
  Double Rewards countdown at the right edge); e.g. `python3 tools/render_gui.py arena:duels --grid`.
* Phase 4 scenarios (a shared care profile: Prestige 1, a Garden with 4 places, plants, the Food Machine and the
  Training Place): `home[:coins]` (the Home window with its Pet Garden card; `:coins` = a home from before Phase 4
  with kept places, old prices and a big pile of coins), `feed` (CareController's Food Machine list: garden pets first,
  the Berry Basket, a pet ready to EVOLVE, a level-100 pet), `garden[:<slot>]` (the garden picker), `train[:<key>]` (the
  Training Place window with a running timer and Stop), `evolve` (the EVOLVE confirm), `ring[:new|record]` (the
  Champion Ring window), `petcards` (the floating pet cards of every mode mirrored flat) and the ring HUD
  `battle:ring:<fight|next|result|record><round>` (e.g. `battle:ring:next8` is the "Round 8 won! ... Round 9 in 3"
  card). `menu:<Window>[:<Tab>[:<Action>[:<Key>]]]` passes an Action / Key along (e.g. `menu:Pets:Pets:Evolve:<key>`).
* Phase 5 scenarios (`dump_gui.lua`, one named block per owner): `neon[:window|hud|party]` (the Neon kit gallery; a
  docked side panel; the HUD with the stamina ticks; the obby party panel with the level row and CHANGE), the battle HUD
  `battle[:fighter|raid|dungeon|duel|spectate|ring[:<phase>]]` with the phases `fight` / `ready` / `result` / `lost` /
  `cleared` (fighter card, helper portraits, enemy rows, the action cluster) and `solo` (a fight with my fighter alone,
  no helpers: `battle:raid:solo`, `battle:dungeon:solo`, the action keys with no helper column), `home` / `feed` / `garden` / `train` /
  `team` / `looks[:epic]` / `stats` / `fusion[:mix[:confirm|confirmlong]]` (the care windows on NeonKit: the Home strip, the one-button Food
  Machine with the Berry Basket, the Team of 3 with FIGHTER / HELPER, evolved looks; held-calls C14: `fusion:mix:confirm`
  the Mix confirm over the window, `confirmlong` with the catalog's two longest names), `mainmenu[:updates|credits]`,
  `loading` and `settings[:hud]` (the loading screen, the main menu before PLAY and the settings window),
  `dungeon[:lobby|party|leader|countdown|run|loot|treasure|end|wipe]` (DungeonController's window, run card and end
  card), `obby[:picker|party|toast]` (ObbyController's level picker) and `arena[:team|duels|raid|leaders|side|practice|dungeon]`
  (the docked Arena windows; `arena:trials` is gone), e.g. `python3 tools/render_gui.py dungeon:leader --grid`. Render
  every window at 1920x1080, 1280x720, 390x844 and 844x390 (`--grid`): `client_p5gui_cover` fails any window that
  covers more than 60 % of the screen. Scenarios the lead has not added to `render_gui.py --list` yet still render
  by name.
* (held-calls lane `hc-small`, its `-- [hc-small]` block) `wallet:<scenario>[:<a>...]` (Cash 48,200 and Gems 320 beside the
  Tokens, three HUD strips, then the scenario: `wallet:menu:Index`), `toastset:<short|tall|shorttall|tallshort|long>@<scenario>[:<a>...]`
  (the scenario, then hc-fold's fv3 toasts 0.27 s apart; the set and the scenario share one field because a scenario gets four
  fields), `menu:Index:<Tab>:pick:<petId>` (every pet found plus fused copies and hybrids, that card selected).
* `arenaboards[:<countdown|raid|idle>]` (Phase 3, ArenaBuilder) draws the Battle Arena's world GUIs instead of the HUD,
  like `portal`: the real LobbyBuilder + ArenaBuilder build the arena (as the server), a sample ArenaState goes through
  `ApplyArenaState` (`countdown`: Double Rewards in 1:35 and the boss waiting, `raid`: a floor fight with its HP bar and a
  pocket fight's line, `idle`: the boss waiting, the next boss 20 minutes away), then every SurfaceGui (event board, trophy leaderboard, gate and arch signs,
  both faces) is drawn at its on-screen size from 30 studs and every BillboardGui (duel pad tags) at
  its pixel size, one copy of each; e.g. `python3 tools/render_gui.py arenaboards:raid -o boards.png`.
* `portal` draws world GUIs instead of the HUD: the real LobbyBuilder + PortalService run (as the server) with
  `players` members on the pad (default 1 on Medium), and the portal's GUIs are mirrored flat into a ScreenGui: the
  pixel billboard at its own size (it keeps that size on screen), the eye-level countdown face (a SurfaceGui) at the
  size it has on this screen from `studs` away (default 36: a friend just outside the lock walls with the default
  camera; 70 degree vertical field of view) over a sketch of the gate's swirl, and the face's canvas at 1:1. The
  report's smallest text is then the face's real on-screen size from that distance.
* Screen: `--size WxH` (default 1920x1080). The smaller side <= 500 px boots a touch device (RUN / DASH buttons,
  raised HUD); `--touch` / `--no-touch` override (use `--touch` for tablets). Roblox's top bar (the 58 px inset) and,
  on touch devices, its thumbstick and jump button are sketched as faint ghosts (`--no-chrome` hides them).
* Output: the PNG plus a report on stdout: object and text counts, the game's script errors, every text under the
  readability floor (15 px on screens >= 1000 px tall, 14 px below) and the **smallest on-screen text** with its path.
  `--json FILE` keeps the dump (absolute boxes, ZIndex, colours, corner radius, strokes, gradients, text properties).
  Other flags: `--bg lobby|grey|sky|dark`, `--ss` (supersampling), `--no-labels`, `--echo`, `-v` (font mapping, warns).
* Fonts are substitutes found with `fc-list`: a bold rounded sans when installed (Fredoka, Nunito, Varela Round...),
  otherwise Inter, then DejaVu Sans; symbols fall back to DejaVu, emoji to Noto Color Emoji. Glyph shapes and widths
  differ a little from Roblox's FredokaOne / Gotham / Builder Sans, so a text that only just fits (or only just gets
  truncated) deserves a look in Studio. ImageLabels and ViewportFrames are labelled placeholders (a viewport shows a
  blob tinted by ImageColor3, so Index silhouettes come out black); animations are frozen at the moment of the dump.
* `tools/smoke_polish_guitool.lua` (smoke scenario `client_gui_dump`) checks the dumper against the live client UI
  and the gallery.

## Smoke test files

`smoke.py` loads every `tools/smoke_*.lua` file it lists (it fails when a `smoke_*.lua` file is not wired in) and runs
their scenarios in the server, client or phone world; `python3 tools/smoke.py --list` prints every scenario and
`--only a,b` runs a few (handy while you work; a full `--quick` run takes about 15-30 minutes).
(hc-pins) It also fails when a scenario is listed twice inside one list ("smoke.py: scenario '<name>' is listed twice in the
<group> list"): `smoke_bug2_battle.lua`'s line stood twice and its two scenarios ran twice in every run.

`py -3.12 tools/smoke_parallel.py --quick` runs the same scenarios in six processes while you build: measured at b0ee78e,
369 s against 879 and 1,019 s for two runs of `smoke.py --quick` on the same PC (16 threads), peak about 1.7 GB, all 17,082
checks passing in each. It moves some scenarios to other worlds, so **the last gate before a merge stays the single `smoke.py --quick`**.
`--compare BASE.json` fails on any check that differs from a single run's `--json` file (run it after changing the split in
`plan()`, or when a part fails here but not in a single run), `--jobs N` limits the parts running at once when memory is
short, and `python3 tools/test_smoke_parallel.py` tests the split, the merge and the comparison offline. `--mesh` takes
under a minute, so it stays on `smoke.py`.

The Phase 5 files (ARCHITECTURE_V3.md "Phase 5 build contract" 12.1; each owner registers its own line in `smoke.py`):

| File | What it checks |
|---|---|
| `smoke_p5_data.lua` | the Phase 5 save: teams of 3 (a 4-key preset loads with 3), the Dungeon record (merge, the one-time Trial -> floor migration), berries, settings, the home fold's data step, the Phase 4 -> 5 rollout against the frozen `tools/fixtures/DataService_phase4.lua` |
| `smoke_p5_battlecore.lua` (replaces `smoke_p3_battlecore.lua`) | the level formula, roles (Support x2.6 / x1.5), the fighter engine (attack, ELEMENT shapes, specials, dash i-frames, swap, buffs, lives, the move clamp), the NPC AI, every mode, the wire format, determinism, the Dungeon catalog and `p5battle_balance` (a short `sim_battle.lua` run) |
| `smoke_p5_home.lua` | the 11 stations, the fold of Phase 4 homes (Home Level and food never drop), pad signs, HomeRoam (the same plan on server and client), berries and the Berry Basket, the Cloud Cash ledger; client half: roaming pets, the coins and the home window strip |
| `smoke_p5_world.lua` | LightingService (painted sky vs the fallback), LightingStack, the art rules (`p5world_style`), the lobby and the Gate Court, GateService, the one obby portal and its level picker |
| `smoke_p5_gui.lua` | the Neon kit, stamina 150 with its dash ticks, the HUD pills and `client_p5gui_cover`: every window at four screen sizes covers at most 60 % (one named block per window owner) |
| `smoke_raid_tiers.lua` | boss raids: the fight tiers, per-tier rewards and boss numbers, the enrage at 30 % health and the lethal telegraph (it waits for a frozen fighter) |
| `smoke_raid_service.lua` | boss raids: one fight per tier at the gate (floor or pocket), dares, the walk-through poll (walking in counts, standing there does not; one refusal toast per walk-in), the 60 s return per tier, the reward clocks, the boss rotation, the cost of 4 fights x 8 raiders |
| `smoke_raid_world.lua` | boss raids: `ArenaInfo.Gate`, the dare prompt, Raid pockets, the event board's raid lines, tier dressing and head tracking, only the floor fight drives the sky |
| `smoke_raid_client.lua` | boss raids: the idle boss (it waits for a lost floor fight's linger), the gate tag, the dare panel, the Raid page, the enrage edges, the lethal telegraph, the local pocket sky, 844x390 |
| `smoke_feel_aim.lua` | battle feel T1: shots / beams / specials aim at the target's body centre (an `AimPoint` attachment, else the bounding-box centre off a boss's feet root, else the pivot; `Config.Battle.Feel.Aim.Mode = "Pivot"` = the old aim), a target destroyed mid-travel keeps its last centre, ground layers (rings, the Blastwave, the Freeze cage) on `ctx.Ground` refined by one raycast per Play, pets aim as before, a bite lands on a boss's near edge at the caster's height; (review round 1) the Storm cloud, its rain, the crescent and the black sun over a boss hang over its box top |
| `smoke_feel_dash.lua` | battle feel T2 (both worlds): a melee unit rests `BattleCatalog.Damage.Standoff` farther out with every attack test grown alike (the harness fighter, an NPC, a ranged NPC as today; hits per 30 s unchanged; three NPCs on a 44 x 44 floor; Validate 0..20; the Windup event unchanged); the client: an NPC's Windup dashes it (DashIn lands on `ev.at`, the Hit plays Dashed, DashBack, out by landAt + 0.6), my fighter's Hit dashes it with the impact and the number held `Melee.In` 0.3 s, `Melee.Dash = false` = today's Strike, the flurry under `FlurryBelow` (a Strike lunge on `Forward`), MinGap / Low (no streak), eight dashes at a boss (4 streaks, mine kept, no Instance per frame, the pools back at keep); (review round 1) a dash caught on the hop back starts where the hop is at its run's start, and at the shipped Standoff 0 a pet at the server's rest spot dashes at every raid boss with room in its box and at a pet (`MinGap` 1.5); (gate) `Melee.Hop` reaches the DashIn pose (`PetPoses.DashHop`, 0..3 studs) |
| `smoke_feel_tempo.lua` | battle feel T3 (both worlds): the real server cast (`BattleCatalog.Damage.SpecialCast` per kind): a press sends `Cast { at }`, the caster Casting with its meter full, nothing lands before `at`, then the Special (+ `at` = its start) and its effects for all nine kinds, no extra 0.5 s block; SpecialCast = nil = today's instant special; a dash before `at` = a miss, walking out of the fixed aim = no hit; a stun = `CastBreak` (meter kept), a KO drops it; the wire (numbers / strings, `at` in 0.1 steps, Validate 0.3..2); determinism; the client: the Weighty beats (charge x1.4 capped 1.1, travel at 0.7 speed capped 0.7, impact 0.25, afterglow x1.5; Weighty = false = today), the fit keeps the travel, a cast hand-over gives the cut travel back (<= 0.3), the 0.08 s freeze on the caster's Cast and the victims' Hurt, an enemy's Cast charges on my screen and its Special takes it over, my press waits for its cast, CastBreak / no Special = the charge shatters / fades, old events = `LATE_MAX`, the callout 1.6 s, Low (the same beats, no afterglow, the freeze kept). `SmokeCommon.pastCast` steps an older scenario past a cast; (review round 1) `RealCast` ships off, so each scenario here turns the cast on for its run; `feel_cast_simdodge`: the balance sim's scripted player dashes an enemy cast aimed at its fighter like a wind-up |
| `smoke_hc_homepads.lua` | held-calls lane `hc-homepads` (owner decisions 74 / 75; `.superpowers/held-calls/WAVE_hc-homepads.md`); both worlds, its own `hc(...)` line in `smoke.py`. No buy plates on the home plots: `hc_hp_no_plates` (server: own and other plots, fresh to finished, prestige, release), `hc_hp_buy_all` (server: HomeAction builds every station at every level at its price, everything else refused), `hc_hp_tutorial` / `hc_hp_tutorial_edges` (server: the steps point at the Home button and the right row, never stuck), `hc_hp_rows` (client + `_phone`: the Home window's rows for every station at every level), `hc_hp_glow` (client + `_phone`: the Home button's glow, calm, on the folded tab too), `hc_hp_guide` (client + `_phone`: the arrow in the window and the way out), `hc_hp_pad` (client: a gamepad's pick in the window, B closes it), `hc_hp_tile_arrow` (mobile: an arrow at every menu tile the tutorial names on eight landscape phones 320 to 375 px high, and on larger ones, on nothing else). The phone runs take 844x390, 390x844, 568x320 and 320x568 |
| `smoke_hc_platesnote.lua` | held-calls lane `hc-platesnote` (owner decision 82; `.superpowers/held-calls/WAVE_hc-platesnote.md`); both worlds, its own `hc(...)` line in `smoke.py`. The one toast "Upgrade your home from the Home button" for players who had a home with the buy plates: `hc_pn_who` / `hc_pn_once` / `hc_pn_safe` / `hc_pn_taught` / `hc_pn_two` (server: which saves owe it, once for good, an unreadable save, the tutorial that teaches it, two players), `hc_pn_shows` / `hc_pn_busy` (client: a calm moment, reported once it could be read, every busy moment holds it back), `hc_pn_cards` (client: a fight's, a dungeon run's and a match's result card and a watched fight too), `hc_pn_fits` (client + `_phone`: every word on one toast, clear of the menu and the Home glow). Picture: `render_gui.py homepay:note` |
| `smoke_hc_battle1.lua` | held-calls lane `hc-battle1` (owner decision 66; `.superpowers/held-calls/WAVE_hc-battle1.md`); both worlds, its own `hc(...)` line in `smoke.py`. After a win the raid is closed for that player until the saved 20 minute clock is 0: the gate (one info toast per walk-in; whoever waits in it is taken in once at 0), every dare, spam, another team, a respawn, a server hop; what never closes it (a loss, LEAVE, the timeout, the fight area, no hit, a disconnect); a stamp merged in during a fight; `/raid open`; the gate's tag, the Raid page and the dare panel with the live clock at PC and phone sizes. Pictures: `render_gui.py raidclosed:<dare\|page\|gate>[:<starter\|mid\|high\|max>[:<seconds left, 0 = open>]]` |
| `smoke_hc_ring12.lua` | held-calls lane `hc-ring12` (owner decisions 77 and 80; `.superpowers/held-calls/WAVE_hc-ring12.md`); both worlds, its own `hc(...)` line in `smoke.py`. 12 homes on the ring of 300: the map, the clear room between islands, every way on foot, the corner rails, a saved home 13 to 16, a 13th player, that one bake fits every place of a mesh kind (0 LayoutSig misses), and that the 23 re-baked kinds never wear the old ring's asset ids. With hc-build3: `hc_r12_old_homes` (an old save of home 13 to 16, built up or only claimed: all of it stands on a free plot, the plates note is owed until shown, on every visit), `hc_r12_homes` (all 12 homes: no buy plate or word of one, the soft fountain, the tutorial's arrow in that same yard), `hc_r12_guide` (client: Home glow and arrow in each of the 12), `hc_r12_pets` (client: my followers in the real lobby stand and walk in no wall, rope or pillar; about 5 minutes) |
| `smoke_hc_petwall.lua` | held-calls lane `hc-petwall`; client world, its own `hc(...)` line in `smoke.py`. My followers, evolved and the biggest, near a wall WHILE they move: two finished homes (gate, house door, along the front), one long wall at 2, 5 and 9 studs, and the open. No pet over 25 % in a wall for more than 0.15 s of a walk or turn; none at my body, behind, jumping or standing in another; in the open nothing is turned and the rays stay few. |
| `smoke_raid_flow.lua` | boss raids end to end: a new player through the gate with the tutorial, a won dare and its limit, two tiers at once, the limit across servers (a paid win is stored at once), an old save, the result card (a shutdown's line) |
| `smoke_p5_battleservice.lua` | BattleService's command ladder, the server fighter that follows the character (the leash), fair duels, raids, the ring, the encounter API the Dungeon uses, shutdown |
| `smoke_p5_dungeon.lua` | parties (create, join, ready, kick), runs (rooms, waves, doors, the treasure), loot paid once per room and member, first clears once, every way a run ends, the world, the net; client half: the Dungeon window, run card and end card |
| `smoke_p5_battleclient.lua` | the battle HUD (fighter card, helpers, enemy rows), input (keys bound only in battle, hold to attack, swap hold, Tab), the models, the result card, phone and landscape layouts |
| `smoke_p5_follow.lua` | the follow formation (`FormationFor`), the motion (gaps, lag, never ahead) and the Wild look of dungeon enemies |
| `smoke_p5_looks.lua` | evolved looks at every site (Pets, Index, Team, Fusion, Care rows, garden, reveal, Ring card, followers), the Pet Podium, Support battle power, the Team of 3 |
| `smoke_p5_menu.lua` | the server-held spawn (`MenuPlay`, the 90 s fallback), the loading screen, the main menu, settings, the UI gate |
| `smoke_p5_tutorial.lua` | tutorial texts and targets, chapter 3's Dungeon step, chapter 2 against a Phase 5 home, the obby portal step, NPC lines |
| `smoke_p5_flow.lua` | end-to-end runs: a new player from PLAY to the Dungeon and the ring, a Phase 4 save migrating, a Dungeon party, rejoin, merges |
| `smoke_p2_final.lua` | `README.md` against the game: the station and house tables, the Garden / berries / Food Machine, training, evolution, Vault, prestige, fusion, the fighter / helper rules and keys, the Dungeon, duels, raids, the Champion Ring, NPC, developer-tool and tutorial numbers, the "Phase 5: the Big Sky Update" section and the numbered "Phase 5: owner checklist" (`checkPhase5`) are read from the catalogs and must match the text |

The Phase 4 files (still run, updated for Phase 5 where 12.2 says so):

| File | What it checks |
|---|---|
| `smoke_p4_data.lua` | the save fields of Phase 4 (pet growth: evolutions, ranks, training jobs; the ring record; the kept garden places and prices), the one-time migration of Phase 3 saves, two-server merges, the Phase 3 -> Phase 4 rollout against the frozen `tools/fixtures/DataService_phase3.lua`, `/petlevel` |
| `smoke_p4_economy.lua` | TycoonCatalog: the stations, star prices, coin values, Lucky coins, the lawn, feeding (berries) and training prices, and that `tools/sim_tycoon.py` uses the same numbers |
| `smoke_p4_garden.lua` | the Pet Garden: placing pets, meals and coins, the lawn, naps, scooping (only the owner), the Welcome-back pile, offline coins; client half: the coins, the "Zzz", the scoop pop and the cards of garden pets |
| `smoke_p4_portal.lua` | the home portal: Go home, the refusals (match, battle, portal party), walking in, the arrival swirl; client half: HomePortalFx and the pets diving in |
| `smoke_p4_care.lua` | the Food Machine (berries, XP, the level-100 cap), EVOLVE, the Training Place (cost, time, the training lock, Stop and its refund, auto-return), the old Gym emptied |
| `smoke_p4_careui.lua` | CareController: the Food Machine list, the garden picker, the training window, the EVOLVE confirm and moment, the Pets panel and Home window, phone sizes |
| `smoke_p4_ring.lua` | the Champion Ring: entry rules, chained rounds, rewards (Cash floor, record x3, the first boss clear), every way a run ends |
| `smoke_p4_pets_client.lua` | the pet cards (PetCard) and the followers |
| `smoke_p4_ui.lua` | the tutorial chapters 2 and 4, the NPC tips and the ring window (ArenaController) |
| `smoke_p4_flow.lua` | end-to-end runs of several players through the home: garden, coins, Food Machine, EVOLVE, training, the ring, the portal, prestige, rejoin |
| `smoke_afx_reach.lua`, `smoke_afx_impact.lua`, `smoke_afx_linger.lua` | attack effects (spec 2026-11-01): real reach x1.15 / x1.3 on the server and drawn as it hits, the frozen ability timers, the docs (`afx_docs`); sizes, the impact package and its caps (who yields to the 6-emitter cap, the rings' 14 / 16 studs inside the real radius, the lights' effective caps); the lingering tails, their budget, the disc pool in a sustained fight, the camera kick, the FOV punch's list and the zone tail |
| `smoke_evo_sim.lua`, `smoke_evo_elements.lua`, `smoke_evo_rarity.lua`, `smoke_evo_looks.lua`, `smoke_evo_buttons.lua`, `smoke_evo_retreat.lua` | evolved forms, Switch Target and Retreat (spec 2026-11-01, plan 2026-11-02): every special's forms in the sim (`BattleCatalog.Forms` / `FormNames`, the frozen stage-0 replay `evo_stage0_pinned`, the charge line, the delayed-hit queue, per-unit slow / mark, the boss bonus hit, the `Twist` wire); every element's forms and a ranged pet's Circle on its aim point; Candy Unicorn Legendary, Magma Cub and Hydralotl Mythic with `StatRarity` (stats, odds, index, saves); the looks (form recipes, the wolf pack on the real charge line, cooler beams, auras that end with the buff, budgets, phones); F / X = Switch Target, the biggest Special button, names on buttons, keys and gamepad; Retreat end to end (the sim, the service and its leash grace, the no-free-pet pay rule, the HUD button on every screen, the docs `evo_docs`) |
| `smoke_store.lua` | the Robux Store (spec 2026-11-04, plan `2026-11-04-store.md`), server half: the mock doubles (`store_doubles`), `Config.Store` (`store_config`), the exclusive pets in no pool (`store_exclusive`), `StoreCatalog` (`store_catalog`), `PetService.GrantPet`, the receipt router (`store_router`: once, retries, rejoin, provisional, a failed save, the full-stack Tokens and the potion past its cap), the passes with retries and fail-closed, the multipliers at the five earning sites (`store_mult`), `StoreRequest`'s refusals |
| `smoke_store_ui.lua` | StoreController (client): the pill opens the Store, the Cloud Shop keeps its entries and the Robux Store button, the tabs, the hero, the five card states, prices in the background, PREVIEW under `StorePreview`, no tweens on Low, the phone and 1080p sizes, `NeonKit.BigRect` |
| `smoke_p7_data.lua` | DataService `P7`: the `Store` / `Daily` / `Trove` fields and their cross-server merges (the receipt, daily and Trove twin rules, the Play group), the provisional refusals, `/reset` (wipes Daily and Trove, keeps Store) |
| `smoke_trove.lua` | the Sky Trove: the chest model in the old stall's place, one `IsInGroupAsync` per visit and only inside Joined, the grant once per account, a false answer then a rejoin, provisional, two servers, no Discord under `src/` (`trove_no_discord`), the exploits, the docked panel on both sizes |
| `smoke_daily.lua` | DailyService: the 20 h / 48 h streak, the week and its Week Wisp, step-backs re-earned never re-paid, the future clock, two servers, rejoin, idle and the play-day, the remote's refusals, VIP, a quiet join |
| `smoke_daily_ui.lua` | DailyController (the Gifts button, pip, ring and window), BoostBadgeController (the x2 chips), VipController (the chat tag, the lobby crown) |
| `smoke_redo_hybrid.lua`, `smoke_redo_fusion.lua`, `smoke_redo_daily.lua` | the window redo's server half (spec 2026-11-06, plan `2026-11-06-window-redo.md`): a hybrid's `SpecialFrom` in the def, the saves, the client snapshot, battles and evolution (`hybrid_moves_*`); `Fusion("Mix", body, style, moves)` and `EquippedHybrids` field 6 (`fusion_moves`, `pet_attr_hybrid_elements`); the daily 10-minute unlock, the hold and `ClaimPlayAll` (`daily_unlock`, `daily_unlock_hold`, `daily_unlock_hop`, `daily_claim_all`) |
| `smoke_redo_geom.lua`, `smoke_redo_picker.lua`, `smoke_redo_train.lua`, `smoke_redo_daily_ui.lua`, `smoke_redo_fusion_ui.lua` | the window redo's client half: `RedoGeom` (text >= 14 px, targets >= 44 px, inside the screen and under the top bar, no overlaps) and the shared pet picker, the Training Place window and its mats row, the Gifts window (Daily page, the locked CLAIM, Play time boxes, CLAIM ALL), the Fusion Machine window and the move chips, each at 844x390, 1280x720, 1920x1080 and on a portrait phone |
| `smoke_hc_hud.lua` | held-calls lane `hc-hud` (wave 1a: C10, C13, C11, C26; `.superpowers/held-calls/PLAN.md`), phone world, its own `hc(...)` line in `smoke.py`: `hc_c10_lobby_slim` (the slim vitals bar on short landscape touch phones in the lobby, on the pad, in a match on the same foot, beside a dock or stepped aside; the full card on PC, tablets and portrait; a fighter's slot kept), `hc_c13_invite_fits` (a practice duel invite whole between the pill and the name tab at 640x360, 667x375, 844x390), `hc_c11_short_dock` (`NeonKit.SideRect` docks at 66% of a short landscape screen, 44% elsewhere; the Arena window's words whole and the menu tiles beside it at 640x360; the menu hint beside a dock; the Pet Index's title and group header whole on large phones, 896x414 to 956x440; Credits keeps the 44% dock), `hc_c26_settings_whole` (Settings and What's New may take a portrait screen's full height: every row and the note without scrolling, the wallet strips clear; Credits and the Arena keep the 56% sheet) |
| `smoke_hc_pets.lua` | held-calls lane `hc-pets` (wave 1a: C61, C37, I10; `.superpowers/held-calls/PLAN.md`), the phone world: `hc_i10_card_names` (every Pets card in the Phone layout at 844x390, 640x360, 390x844 and 360x640, for every catalog pet, its Golden and Rainbow copies and the longest hybrid names, shows the whole name under its picture on at most two 14 px lines, real face widths, never cut, a tier copy its pet's name with its G / R chip; 160 px cards); `hc_c61_three_columns` (portrait 360x640, 375x667, 390x844, 480x854, 768x1024: three cards or more in the first row and at least as many as the old 104 px grid fit, one width <= 104 px that fills the room from slot 1 to the scroll bar, neighbours 6 px apart (the kit's shared divider), the first card on slot 1 and the next two within 6 px of their slots on the small phones, the last card's wood edge 1 px clear of the bar, the fighter card's drawn stars centred between its chips); `hc_c37_back_left` (pick mode at 844x390, 640x360, 390x844, 360x640, 1024x768 (touch), 1280x720, 960x640 and 948x640 (mouse): a stone "Back" chip (SignLook Stone) with the left arrow at the banner's left, >= 200 px from the close X on a phone (half the 336 px window at 360x640), 44 px touch targets, 16 / 20 px text, on PC right after the sort chip (1280x720) or in its place on a narrow well (960x640, 948x640), the banner's line whole, a tap ends pick mode, keeps the window open and brings the sort back; on a landscape phone a quick second tap on the uncovered B chip sends no TeamSelect); its own `hc(...)` line in `smoke.py`. Render view `pets:names` (`dump_gui.lua`): a Golden and a Rainbow copy, the longest hybrid name and a Golden hybrid |
| `smoke_hc_signs.lua` | held-calls lane `hc-signs` (wave 1a: TOUCHWORDS, C54, C56, C55; `.superpowers/held-calls/PLAN.md`); both worlds, its own `hc(...)` line in `smoke.py`. TOUCHWORDS: `hc_touch_signs` (server: the free gates' nameplates and the FREE HOME board read "Claim it at the gate", the Food Machine sign "Berries -> XP" at every level; no world sign marked: no `NC_DeviceWords` tag, no `DeviceText`), `hc_touch_signs_client` (the real signs on a 360x640 touch phone and a keyboard: the same words, unmarked, nothing resized, each line whole, the nameplate 12 px clear of the screen sides), `hc_touch_words` (the touch words: "tap", no key list on a ring / duel start toast, "TARGET picks the enemy, DASH dodges", no clause ending on a bare "tap"; keyboard unchanged, gamepad "press X"). C54: `hc_c54_sign_arrows` (server: every pad sign with a level line shows the kit's pixel arrow between `LevelLabel` and `NextLabel`, no typed "->", the row within 4 px of the typed one's drawn width, the Prestige pad too; no arrow on a Build or locked sign; the Food Machine sign's Info row "Berries", the arrow, "XP"). C56: `hc_c56_footer_words` (the lobby board footer "New scores in m:ss · next page in 0:ss, or tap a tab" / "Next page in 0:ss, or tap a tab", one line, 20 px or more each side of the 800 px canvas). C55: `hc_c55_time_format` (`DailyController.ClockText`: "13m", "1h 13m", "45s", 59:01-59:59 "1h 0m"; at 1280x720, 390x844 and the landscape phones 640x360 to 844x390, 0 to 49 min played, every Play time countdown keeps its clock mark, a whole PixelIcon size of 9 px or more, one mark size and one text size a row, the same a minute later, inside the box beside its whole text at 14.4 px or more (the one exception, the owner's open call: the 3 h gift while it can still read "2h 20m" or more in a 640x360 / 390x844 box); a claimed Tokens / Gems day's token / gem mark, one size a row, never cutting its number: a claimed week at 568x320 to 1280x720) |
| `smoke_hc_fight.lua` | held-calls lane `hc-fight` (wave 1b: C21, TOASTFIGHT, I11, I3, I16; `.superpowers/held-calls/PLAN.md`); both worlds, its own `hc(...)` line in `smoke.py`. Stage S, the server halves of C21 and I3 (the lane note: `docs/superpowers/plans/2026-11-29-hc-fight-stage-s-note.md`), server world: `hc_c21_quiet_rounds` (a won ring round and a cleared or lost dungeon room send no toast, `Rewards.LevelUps` / the Loot's `LevelUps` keep the count; the run's last End carries the pets that levelled, `Rewards.Run.Ups` / the dungeon End's `Ups` = `{ Name, Level, Ready }`, or on a lost run `Ready` on the loss rows `Pets`, never both, each End under 1 KB; a toast that repeats a card goes: the run-over toast, "Your whole team fainted", the dungeon's first clear; a climber the server found away from the ring keeps the run-over toast; raids, duels and the Food Machine keep their level-up toast; `TeamSet` sends no "Team N saved.", a refused one its refusal), `hc_i3_live_share` (a 3-player raid: `BattleState` "Share" `{ Share }` to each fighter at most once a second, its own share by the sim's rule, leavers' damage counted; none to a spectator or a leaver; one last `Share` with `Final` before the End, equal to the share the medal is paid by, also with `BattleService.PayRaidRewards = false`; the win toast names the top raider still in and that raider's paid percent, eight raiders, a tie, a zero-damage raider, a disconnect; one raider: no "Top damage"), `hc_pay_same` (stage S's money check, green on the base by design: a ten-round ring run, a lost ring run, a dungeon floor with its first clear and chest, a lost dungeon room, a 3-player raid and a duel pay exactly the numbers in `PAY_RECORD`, recorded on the lane's base before the first `src` edit; the record with one number changed fails; `KEPT_BYTES`: the payers and tables that are called and never edited are byte-identical to the base). The second round, from the design read of the lane note (its section 13): in `hc_c21_quiet_rounds` a pet that levels in two rounds and a ten-round run (each pet once, at its last level), a round that ends `Draw`, a shutdown in a round and between two rounds, an error between two rounds, an End that cannot be sent and an end that fails after its payer (the run-over toast is kept), junk in `run.Ups` / a member's `Ups` (white-box: no payer, End or release breaks), a three-member dungeon room (each End its own list), three pets all ready (every last message under 1 KB); in `hc_i3_live_share` shares just under a medal (24.96% is sent as 0.249, never 0.25), a watcher who walks in, the best raiders leaving, a 20-letter name in 2- and 3-byte letters, the last `Share` of a lost fight, a shutdown and a result without `Shares`, no `Share` in a dungeon fight; in `hc_pay_same` 45 more numbers (294): every level-up's source, the rng's next number after the raid, the helper's `AddPetXp` fallback (pet care not ready, pet care that throws) and a Pro pack owner (the source string is money: the Ring x1, the Dungeon x1.5). Review round 1 (the stage S adversarial review): in `hc_c21_quiet_rounds` a WON round whose end fails after its payer still gets the run-over toast, a text owed for a won round is dropped when the run goes on, and the scenario's raid is the positive control of its two "no `Share`" lines; in `hc_i3_live_share` a raid whose end fails (no last `Share`, the End "Error" still goes out) and a fight with no damage at all (every `Share` 0, no "Top damage"); and `hc_probe_exploit` (the exploiter's sequences through the real remotes: LEAVE x41 in the frame the champion falls, LEAVE and `Ring` replayed between two rounds and with no run, the same account back after a disconnect in a ring round and in a raid, a leaver who watches its old fight, 600 commands against the `Share` rate, a room's end and `Quit` replayed: nothing is paid twice, nobody who left is paid, no `Share` reaches anyone but a raider still in; its own user ids). Stage C adds the client half, phone world: `hc_c21_cards` (the ring's between-round card: the pay row and the level-ups in words, "3 level ups!", or the chevron and the count where the words would reach DASH, the card's ink 4 px off DASH's at 640x360, 667x375 and 844x390 with and without Tokens; the Dungeon's loot chip: the chevron and the count after the whole words, inside the chip, at 640x360, 667x375 and 844x390, and at 926x428, 932x430 and 956x440 with Roblox's top band reported and a whole wallet, where the chip leaves the band for a count it cannot hold beside the whole words (clear of the wallet, back in the band once the flash is over; a loot with no level up keeps the band), the chip measuring its words at real widths through `DungeonController.Metrics.MEASURE`; the run's end card, the Dungeon's end card and the loss screen's names and their gold "ready to evolve!" tag), `hc_toastfight_strip` (the slim strip under the fight's top card on a short landscape phone, for a fighter only: none for a spectator or while a window is docked; its right end short of a key beside it; one line at a time; a repeat's "  x2" inside the strip; a long accented word cut on whole UTF-8 letters), `hc_toastfight_forms` (each fight-time toast's strip form, the raid start's "DASH out of glowing circles!" among them, against the server's own text), `hc_i11_wallet_away` (the wallet steps aside for a Raid or a Dungeon fight; on a small portrait phone the enemy list stands beside the fighter card in the freed spot, in the real dungeon run with its chip, two rows and "+3 more" or "+3" where the whole tag would reach a helper, no row on the fighter card, a helper, a key, CHEER or the run chip), `hc_i3_share_row` (the share row or pill: the pill's forms in order, each taken only where every one before it broke a rule, `ShareTried`; a landscape phone's card under 45 % of the height; no pill more alone on a row; the meter's blocks >= 8 px; a won raid's last `Share` never shows the card again; a rebuilt HUD), `hc_i16_watching_strip` (WATCHING and each side's fighter; the card short of the Gifts button and the wallet strips with a full wallet; accented names cut whole; a rebuilt HUD). `battle_hud_no_overlap.py` adds `toasts:battle:raid`, `toasts:battle:raid:full`, `toasts:battle:ring:next8` and `battle:ring:next8:tokens`, the share meter's blocks >= 8 px, and battle:raid's lone-pill and 45 % rules; `dump_gui.lua` adds the views `dungeon:loot` (the room's fight ended first), `toasts:raidstart`, `toasts:spectatedock` and `battle:spectate:wallet`. Fable gate round 1: `hc_c21_cards`' Tokens line at 568x320, 640x360, 667x375, 812x375, 844x390, 896x414 and 932x430 and its DASH cases: the level-up part keeps 4 px of ink off the inline LEAVE's edge and rides a pay row (no card height added), the chevron only where the words had no place before it (`UpsPlaces`, `FormsOffLeave`) or every form before it reached past DASH; `hc_i16_watching_strip`: the tutorial's folded quest strip (step 18) up before and arriving during the watch, a watched raid and a duel at 640x360, 667x375 and 844x390 (pitch4 raidfold, owner decision 38 A; round 1's card-under-the-strip pins replaced): the card keeps its top-band place (as with no tutorial), the strip folds to Nimbus' lone tile beside it (8 px of ink off the card, the coin pill and the Gift tile; level with the card's top, else 8 px under the coin pill), the tile takes no tap during the watch, the strip back whole within 1.5 s of the end; (pitch4 Task 5) at 640x360 a toast that folds the strip as the watch starts and outlasts it: the strip comes back once, whole, only after both are gone; a docked window and a level-up toast during the watch: the tile 8 px off the card, 4 px off the window, no toast on it, the strip back whole after; (pitch4 hc-fold, the Opus stand-in gate's fix round 1) read on every frame: that case at 640x360, 667x375, 780x360 and 844x390 with the window's open and close, the tile 4 px off the vitals and the touch keys too and never at a stale spot (no slide while a block shows); RF1, a turn during the watch (640x360 to 844x390, 667x375 and back): the guide 8 px off the card on every frame, moving only with the card, ending where a fresh watch puts it; RF5's neighbours at 640x360 and 667x375 (a watch starting in the strip's 1.5 s hold, a toast arriving during the watch, the watch's end and a toast on one frame): the strip never shows under a toast and comes back once, after both are gone; toasts during a watched raid and duel at the five gate sizes (a short toast, then a tall level-up 0.3 s after): none within 4 px of the drawn tile, sliding or at rest, none at rest within 4 px of the shown vitals, the tile aside only while a toast stands over its place, none lost, the tile back; (the Opus stand-in gate's fix round 2) in those cases, read on every frame: each toast's resting place (its slot's left and right edge) does not change while it shows but on a frame a toast arrives, the newest is never replaced by an older one, between two hides the tile never shows for fewer than 3 frames, and where every toast rests clear of the tile (the raid at 640x360 and 667x375, required there) the tile is out of sight on no frame; one toast that fits during a watched raid at 640x360 and 667x375: the tile out of sight on no frame, its arrival and its going included; the toast order at 844x390 (a duel, the level-up then '+25', tutorial on) and 896x414 (a duel, '+25' then the level-up, tutorial off): no resting place changes, the newest never replaced; `battle_hud_no_overlap.py`'s QUEST group counts Nimbus' portrait too (the lone tile beside the card); the card clear of DASH, RUN and the vitals; whole names at 844x390 (`PetNames`), the clock at 640x360; `hc_i3_share_row`: at 320x568 the share keeps 4 px of ink off MOVE, DASH and RUN or joins the players pill or stays off (`ShareTried` "key"). `battle_hud_no_overlap.py` adds `battle:spectate:tutorial`, the quest strip as a group, the next round's pay rows and level-up part 4 px off its LEAVE, and the spectator's clock at 640x360; `dump_gui.lua` adds `battle:spectate[:raid]:tutorial`. Fable gate round 2: `hc_c21_cards`' record round and the server's own Tokens round (round 10's first win as `BattleCatalog.RingRewards` pays it: 240 XP, 100 tokens and the record line; Cash 375 and 34500), each with no level up and with three, at 640x360, 667x375, 812x375 and 844x390 (the pay rows in reading order, every part (the title too) whole and inside the card, the level-up part 4 px off LEAVE, the card 4 px off DASH, the boss round at 640x360 in its shortest form less on DASH than held-calls' 5.0 px, the chevron on a pay row with the card no taller than with none), the record round at 360x640 and 384x640 4 px off the fighter card, and review C's rule back in every C21 case (the chevron only where every words form reaches past DASH or LEAVE, the words on a row of their own at their real width; round 1's "rides a pay row" pin dropped). `battle_hud_no_overlap.py` adds `battle:ring:next8:record[0]`, `battle:ring:next10:boss[0|k|k0]` (812x375 too) and `battle:spectate:raid:tutorial`, and the card's title and rows inside its box; `dump_gui.lua` adds those views (the between-round card's views measure with the renderer's font metrics) and marks `battle:ring:next8:tokens` as not a server payload Lane hc-small (item 5, hc-fold #8; `.superpowers/held-calls/PLAN_hc-small.md` 6): `hc_i16_watch_wide` at 844x390, a watched raid and duel with the tutorial on (step 18, Nimbus' lone tile beside the card), text wrapped as Roblox wraps it (`Mock.ClampWrappedLines`) and read on every frame: the level-up alone rests at the rect it takes with the tutorial off, the tile out of sight while it rests there and back within 1 s of the column emptying; no toast rests wrapped to more lines than at the wide column in a narrower one; both toast orders keep `judgeTrack`'s and `badReads`' lines; '+25 cloud tokens' alone, and after the column has been empty for 1 s, keeps its narrow place clear of the tile, the tile in sight. Its I16 helpers come from `i16Kit()`, shared with `hc_i16_watching_strip` |
| `smoke_hc_windows.lua` | held-calls lane `hc-windows` (wave 1b: C12, C14, C38, C50, I12; `.superpowers/held-calls/PLAN.md`); both worlds, its own `hc(...)` line in `smoke.py`. Server: `hc_i12_near_cards` (every home name card shows within 32 studs, carries the `NC_HomePlate` tag and its 460x110 base size; the lobby's other tags keep their ranges). Client: `hc_c38_flag_icon` (the Stats "Matches played" tile draws the one-ink 9x9 `flag`, the trophy's ink; no tile draws the mountain). Phone world: `hc_c12_no_lone_rail` (Store off at six sizes: no rail, the machines from the window's inner edge, PC's Fast hatch switch in the header band and live, two whole machines at 844x390, the Celestial card whole at 1024x768; a second tab brings the rail back; Store on: the five tabs' pinned boxes), `hc_c14_fuse_confirm` (Mix: FUSE! opens "Fuse these two?" with the Used up / You get / Starts at rows; only Fuse! sends, once; Not yet / Esc / the shade change nothing, and a double tap's second tap on the shade, Not yet or Fuse! does nothing; the 690x356 PC box under the lit header; phones: rows whole at real widths, 44 px buttons, "Read all" while it scrolls; the two longest finish names wrap; Upgrade fires at once), `hc_c50_one_dialog_box` (640x360 and 667x375 touch: all six NPC cards at the left edge, one width, the tiles aside and back, one-row planks with one name size, "PROF. AXOLOTL" on the plank only), `hc_i12_phone_scale` (a home name card 368x88 at x0.8 on a phone, 460x110 on PC, kept after a claim and a free) |
| `smoke_hc_arena.lua` | held-calls lane `hc-arena` (wave 1b: C52, C16, I9; `.superpowers/held-calls/PLAN.md`); both worlds, its own `hc(...)` line in `smoke.py`. C16 step 1, the ladder table (the opt-in mode `SIM_BATTLE="ladder"` of `sim_battle.lua`, pure, one check per knob): `hc_c16_ladder_optin` (the word `ladder`: never a section, the report's 14 sections and its output as before, the word alone runs the ladder and nothing else; a refused run is an error from the command line, `SIM.cli`), `hc_c16_ladder_rungs` (`step=`, `tiers=`: the plan's 31 rungs, each the tier's reference team with only Level moved, inside the tier), `hc_c16_ladder_pick` (`confirm=`, fights faked by level: goal A eight teams 70% on every boss, goal B three teams half; the one-level refinement, the 48-seed confirm that moves a pick up or down, "none" at the ladder's rungs with the levels run with 48 seeds named, N rounded up to two digits, the fixture only from a run with the plan's seeds; "every sweep rung meets" only after each rung under a full score was run with 48; the fixture's count of cells read from the log), `hc_c16_ladder_cells` (`seeds1=` / `seeds3=` / `seeds8=`, `bosses=`, `out=` / `fixture=`, `cost`; real fights: a cell is `SIM.raidCell`'s own result, the cells log a killed run resumes from, the table's levels and TeamPower; a cell logged under another boss HpTier / attack damage / `BossRules` number is fought again), `hc_c16_ladder_gameteams` (the game's own teams beside the reference species: `SIM.ladderGameTeams`, 48 seeds in each goal's group size, a pick flagged where a game team at or above N fails, a "none" where one meets the goal, `SIM.ladderNHolds`, the cells logged and resumed, a cell = `SIM.raidCell`'s own result, and the committed fixture's block and flags agreeing with its rows). Client world: `hc_i9_chapter_counter` (I9: the card's counter "Chapter 1 · 5/9" at nine steps of the four chapters, whole; the block row one block a step of this chapter; the folded strip's "5/9" over the chapter's cells; on five phones (844x390, 640x360, 390x844, 360x640, 568x320, RUN and DASH on screen) the opened card keeps the counter at every step, never dropped: the long form wherever it fits beside the fold (at the 20 px caption, the guide's own measure; every step at 844x390 and 640x360), the short "5/9" only where it does not (every step at 568x320); clear of the fold, the plank, the title, the row and the portrait; a shown block row is this chapter's (n blocks, or groups of three, the current one) and has no block under 10 px; folded, the strip's cells are one width, each block as wide as its cells, the row filling its room), `hc_c52_tier_legend` (C52: one muted legend row, crown "Boss level", sword "Boss hits", coin "Rewards", over the dare panel's tier rows and in the Raid page's "Your tier" tile, whole on one line inside its box at 1280x720, 844x390, 736x414, 667x375, 640x360, 568x320 and 390x844, with the renderer's font metrics in the mock's layout; the words' form held: the first of the long words 16 px apart, 8 px apart, "Level", "Hits", "Rewards" whose row fits as laid out (the Raid tile long at 667x375 and 736x414, the dare panel long at 568x320, the tile short at 568x320 and 390x844), a word's width following its icon's inset; the dare panel's rows and Dare buttons inside its body, its intro where the panel has the room; a turn or a shorter window with the panel left open (1280x720 -> 1280x400, 390x844 -> 844x390) keeps the rows inside and exactly one legend row with its words and icons under the intro and above the rows, and the turn back brings the intro line back; pitch4 dare A, owner decision 23: a Starter team's three rows and their Dare blocks inside the body at 640x360, 667x375, 780x360 and 800x360, each Dare block 76.8 x 44.8 screen px or more (96 x 56 design px at the phone's 0.8, the base's block; never under 44 px tall on touch); hc-pins: a tight row's steps, chip and fact tags inside the row, above its lip and left of its Dare block at 640x360, 667x375, 780x360, 800x360, 812x375, the dare panel (its holder and the drawn DarePanel, the panel inside its holder) inside the screen at every open and after each turn; where the rows fit as built (1280x720, 844x390, 390x844 Starter; a Mid team at 640x360, 667x375, 780x360, 800x360, 844x390; a Max team's empty panel at 640x360, 667x375, 844x390) every shown part's box and words equal the base record `tools/fixtures/hc_dare_base.txt` (held-calls 59e0ab36; record mode `NC_HC_DARE_RECORD=1` writes only `<record>.new` and fails); at 568x320 the rows in the kit's wood-bar scrolling view, inside the body, whole rows only at rest; a turn 640x360 -> 844x390 -> 640x360 with the panel open lands on the fresh open's boxes, the rows not built again on the next ticks, and a turn 640x360 -> 568x320 -> 640x360 lands back on the fresh 640x360 open's boxes), `hc_guide_here_words` (the hc-signs handover: at the gate the travel guide's chip reads "You're here" / "tap Enter" on touch, at four phones and a 1024x768 tablet, the gate prompt's action named; "press E" on a keyboard and "press X" on a gamepad unchanged; both lines whole, the touch line no wider than "You're here"). **Lane `hc-gate` (C16, the owner's answer Q4 = C with both fixes; `.superpowers/held-calls/PLAN_hc-gate.md`)**, checks first and red on the base 4b7f38a8, every line marked (R) red on the base or (S) the same there: pure `hc_c16_recommended` (the catalog's `Recommended` / `RecommendedParty` equal the fixture's goal-A N and party where the game's own teams hold it, none on Starter and Max, `Validate` refuses a missing, fractional or too large party and a zero, negative, fractional or falling power; step 18's text, hint and `RaidGateSeen`, the step ids in order; two drift pins: the fixture's three Starter fights and one eight-party fight a boss at Mid's and High's N rung run again to the recorded result; its note line gives the pins' cost in real seconds, `Mock.RealClock`, since the mock's `os.clock` is the stepped game clock), `hc_c16_prize_kept` (the payer path keeps the base's bytes: `advance`, `payChapter`, `persist`, `enterStep`, `finish`, `HandleEvent`, `onTutorialEvent`, `EVENT_COMPLETES`, `DataService.GetTutorial` / `AddTokens`, the whole `Remotes`; `RaidGateSeen` is not in `EVENT_COMPLETES`), `hc_c16_docs` (the README's First steps and Boss Raids name the new step and the tile's row with the catalog's numbers); server `hc_c16_gate_look_only` (within 20 studs of `ArenaInfo.Gate` completes step 18 with no fight: 15 and 19 studs yes, 21 and 30 no, the gate's own footprint, the passage's inner corners, above the gate no; a raid joined or fought still completes it; not inside an obby match; another player's place or fight completes nothing; no Gate: the floor; a player on `team` with no team set and a player on `dungeon` with no room cleared each stay on their own step 15 studs from the gate for 3 s, and each step still completes there by its own rule; the kind is named in the kinds table, `satisfied`, `impossible` and both listeners) and `hc_c16_prize_once` (one completion pays and leaves exactly the base's record, +500 Tokens, the toast once, Step 19 stored, by the gate, by 15 studs, by Next; three causes in one frame, Next at 30 calls a second and junk through the remote pay once or nothing; a rejoin and a second server copy pay nothing more; a provisional save pays nothing until the real save is read, then once; a replay and a Skip pay nothing; no other step reaches the prize); client `hc_c16_tab_line` (the tile's row at 1280x720, 844x390, 640x360: its words, sword, ink under / at / over N, the catalog's numbers, one row, never wrapped, cut or shrunk, written with the chip) and phone world `hc_c16_tab_line_phone` (1024x768, 667x375, 780x360, 800x360, 568x320, 390x844: one row where its box fits, two rows of the same words where it does not; a turn with the Raid tab left open, 390x844 -> 844x390 -> back and 640x360 -> 360x640 -> back, for a Starter, a Mid and a High team: every pin of the row after each turn, and the row laid out as a fresh open at that size lays it out). Renders: `arena:raid:tier:<starter|mid-under|mid-over|high-under|high-over|max>[:foot]` (`dump_gui.lua`) |
| `smoke_hc_cards_srv.lua` | held-calls lane `hc-cards`, the I2 **server stage** (branch `hc-cards-srv`, wave 1c; the lane note `.superpowers/held-calls/evidence/cards/lane_note_I2.md` rev 4, sections 4 to 13), its own `hc(...)` line in `smoke.py`; both worlds (`ARGS.context` picks the half). Every test player has the tutorial done (`SetTutorial` Step 99 + `Reload`, asserted) unless the case asks for a fresh one. Server world, booted: the dungeon restart on `DungeonRequest` (`Again` / `Next` / `Stay`, the `Restart` kind of `DungeonState`: the birth `Open`, the `For` Open, `Go`, `Off`): `hc_i2_dungeon_next`, `hc_i2_exploits` (every refusal beside its positive control; fix round 1: a lost run, a stranger's tap), `hc_i2_restart_timing` (fix round 1: the leader's decline in OPEN and PENDING), `hc_i2_unlucky` (fix round 1: a leader in a join queue, the leader leaving in the 3 s, a member who acked and then left the game, made plans of their own or is refused by canEnter; fix round 2: in every case each member left out keeps the ended run's rewards and nothing more, holds no pocket and has a run, or their own plan, at once), `hc_i2_staggered` (the leader at the clear keeps the lead), `hc_i2_ack`, `hc_i2_begin_fail`, `hc_i2_messages`, `hc_i2_solo_only` (both `RestartParty` switches), `hc_i2_pad_kept` (green on the base by design: the pad's 30-stud rule; its red proof is a mutation run), `hc_i2_seed_fresh`, `hc_i2_wait` (W1 to W17: the "waiting for your party" state, the hooks raising), `hc_i2_tutorial` (T0 to T5: no restart for a player on the tutorial; the helpers' seams), `hc_i2_leader_rule` (L1 / L2: the leader rule in one place, by table and by source). The obby restart on `ObbyPick(level, mode)`: `hc_i2_obby_again`, `hc_i2_obby_solo_note` (lane `hc-obbypay`, owner decision 2026-12-22: a player alone in the match waits the party's 3.5 s note too, by the server's clock, under a flood of taps; the same count as a party's leader; Leave and a disconnect in the note; a tap at the end screen's last moment), `hc_i2_obby_again_pay` (lane `hc-obbypay2`, owner decision 53: real matches through the pad and the remote; the pad and "Try <next>" pay a win bonus of 10 / 20 / 35 / 60 / 100, "Play again" 0 / 5 / 20 / 45 / 85, the coins never cut, solo and in a party, a chain stays on the smaller one, the pad pays in full again; the payers, the profile and the card agree), `hc_i2_obby_exploits`, `hc_i2_obby_unlucky` (with the obby hooks raising), `hc_i2_obby_step` (one real frame between the old match's cleanup and the new match), `hc_i2_handoff` (the pad's first player leads the match). Money: `hc_i2_pay_same` (record-first: `PAY_RECORD` holds what a fresh run paid on the base, the second run of every case goes through the restart once the restart is there and must pay the same, an Easy Play again win 10 less since lane `hc-obbypay2` (`X.AGAIN_LESS`); prints `*I2.PATH`), `hc_i2_pay_path` (it reads what `hc_i2_pay_same` found, so it runs after it in the same call, as the suite's order has it; alone it is red), `hc_i2_kept_bytes` (the payers' bytes, `KEPT_BYTES`; `Dg.onRoomEnd` / `Dg.enterTreasure` whole, each with its one restart line taken out, `KEPT_FUNC_BYTES`). The records are filled from a run with the table empty (it prints the lines and fails "no record yet") and never edited by hand; their red proof is the switch `NC_HC_I2_TAMPER=<case.key>` (one number + 1 in the scenario's copy), `NC_HC_I2_TAMPER=kept.<n>` (one pinned length + 1) or `kept.onRoomEnd` / `kept.enterTreasure` (one character fewer). Client world, in the same call as the server checks: `hc_i2_cards_replay` (the I2 cards stage; it replaced `hc_i2_today_client`: the same players picked by content from the server run's replication log, the same warm-up and control without the new messages and fields; now with the cards: outside the row (`Actions`, OK, the footer) the texts after every End and result card are the control's, every card the traffic calls a row for shows one (a clear whose run's birth Open came with no Off before it; a won result with an own `Lead`; never passes empty), the control is today's cards, the only sends are the CL4 acks, once per record; no error). The cards stage owns the cards' own client checks in `smoke_hc_cards.lua` |
| `smoke_hc_hatch.lua` | held-calls lane `hc-hatch` (wave 1c: I8, I1; `.superpowers/held-calls/PLAN.md`), its own `hc(...)` line in `smoke.py`, phone world (each case sets its size and touch flags): `hc_i8_copy_note` (a copy's note "1 of 3 Epic pets · copy 2", one green GARDEN HELPER tag in the nameplate at the EVOLVED tag's size, the plate +42 px at 1080p / +35 at 720p / +30 on a phone (gap, tag and its 2 px drawn edge), its edge 2 px or more under the note's words and over the plate's lip, none on a new pet, a stack-full substitute or an x3 column; 1280x720, 844x390 and 568x320 too) and `hc_i1_put_in_team` (`PetsController.TeamOffer` / `BaseName`; the sword "Power ... · Stronger than X!" line and the green Put in team plank: one TeamSet with the key in the weakest's slot, "In your team" only on the sync, back green on a "bad" Notify or 3 s; x3 "Put best in team"; none for a weaker, in-team, busy (Training, Garden) key or a stack-full substitute; the ACTIVE preset (2 too); a sync without the key leaves it waiting; disabled while a Spin again is pending, the next roll's plank a fresh offer's; a team changed under a standing offer re-reads it (renamed, or gone with Done green); the check mark in the words' ink; the bar at 1920x1080 / 1280x720 / 390x844 / 640x360 / 667x375 / 844x390 / 568x320, its drawn blocks >= 2 px apart, an x3 at 568x320 held against the plain x3 of that size; Spin again's words wherever a words form fits (all but 568x320, where a tap on the greyed coin-and-price plank says why); the line's drawn words centred on the plate (1 px); the line's name ladder: full, base name, initials one word at a time, a PC dropping "Power" first; the game's two faces modelled (the stage measures in Builder Sans Bold, the engine's TextBounds give a Nunito ExtraBold label its drawn width, the renderer's model): the line's parts as drawn apart (the Power words >= 4 px after the sword, the gold words a space after the dot), >= 4 px inside the plate's gold edge, for the copy case, the line alone, an empty slot and the long name at the seven sizes, 568x320's inline tag 8 px after the note's drawn words, labels whose TextBounds arrive after the first layout; the line's words plain labels (no CanvasGroup) that the chain's fade still reaches) |
| `smoke_hc_cards.lua` | held-calls lane `hc-cards` (wave 1c: I2, I6; `.superpowers/held-calls/PLAN.md`, I6's plan `PLAN_hc-cards_I6.md`). I6, the green + Invite block: `hc_i6_mock_doubles` (the mock's `SocialService` doubles, `Mock.Invite` / `Mock.InviteReset`), `hc_i6_invite_plank` (client world, PC: asked once a session, the Obby panel's block left of Leave, a click prompts once, hidden when full / false / an error, a late answer reaches both cards, the Dungeon title row's block, greens exactly Invite + Ready / Start, no third place, short desktop windows 683x700 / 640x650 / 1280x520 and laptops 1366x768 / 1536x864 / 1600x900, the plan cache with the window left open; the PC sizes 1920x1080, 1280x720, 2560x1440, 3840x2160, 1920x1009, 1512x982, 1742x980 with the plus by the dock's scale band: the 9 px plus under 0.909, the 18 px plus from 0.909 to 0.999 (it may overlap the shine's lower row), from 1 the window's kit icons' cell with the shine whole (the title row grows at 1.25, the floor rows and the box's rows kept; Floors, Party and the Footer unchanged at every size, the grown row's too), the plus inside the block's face everywhere, the face over the drawn lip printed, the kit drop shadow exactly where `Finish.SmallBlock` says (kept at 1.25)), `hc_i6_invite_plank_phone` (phone world: >= 44 px, the title ladders, Ready / Leave whole in the box, the Dungeon block 4 px of drawn air from Ready / Leave, the slim bar off the pad; phones on the title row; touch screens that are not phones (tablets 1024x768 / 768x1024 / 1024x600 / 1366x1024, touch windows 700x800 / 500x600) with the block on the Ready / Leave row's free end (the owner's Q6 (c)): the title row unchanged, the same rows in the box (500x600 printed), the floor rows kept, the own member row in view, the block's text Ready / Leave's size (16 px at 0.8), the kit's full frame and lip like Ready / Leave with its word on their line (the owner's Q5), Roblox's touch controls hidden while it shows; touch screens with no keyboard at the dock's 1.0 / 1.25 (1920x1080, 2560x1440) where Ready / Leave must be 44 px and the block is their height; the title-row blocks (PC, phones) slim, edge 2 / lip 4; the floor rows printed and the tablets' Ready / Leave heights printed (PLAN R18)), `hc_i6_hidden_same` / `hc_i6_hidden_same_phone` ("same as base": both cards with the answer false, an error and a full party equal the records `tools/fixtures/hc_cards_i6_base_pc.txt` / `_phone.txt`: the PC record is e0e040b0's whole, the phone record too but for 56 lines of lane `hc-small3`, the Dungeon window's own-party lines at 568x320, 640x360, 844x390 (the order of the box's rows) and 390x844 (Ready / Leave 225.6 wide), so the phone check is red on e0e040b0; record mode `NC_HC_CARDS_I6_RECORD=1` writes `<record>.new` and fails); `hc_i6_seam_on_top` (mobile world, the I2 cards stage: at the 8 touch sizes of the Ready / Leave row, party and leader, the block is drawn after Leave, `InviteButton.ZIndex > LeaveButton.ZIndex`, so Leave's drop shadow goes under its edge; 16 cases, never empty). **I2, the cards stage** (`PLAN_hc-cards_I2cards.md` section 5; helpers in `C3`: the server's `DungeonState` "Restart" Open / Go / Off, the own `MatchResult`'s `Lead` / `Next`, `MatchState` "Ended" with `Restart` and `Members[i].Stay`; the sends read from `Mock.RemoteLog`): `hc_i2_cards` (3 PC sizes: 1280x720, 1366x768, 1536x864) and `hc_i2_cards_big` (1600x900, 1920x1080, 2560x1440; the I6 follow-up split them for the 600 s deadline), `hc_i2_cards_phone` (15 phones) and `hc_i2_cards_tablet` (6 touch tablets; fix round 2 split it out of `_phone` for the 600 s deadline), with the obby card's looks in `hc_i2_cards_obby` / `hc_i2_cards_phone_obby` (fix round 1: split for the 600 s scenario deadline, every assertion kept): every state of the dungeon End card (solo, leader, no next floor, the wait, member, note) and the obby result card (leader, a new unlock, the longest level name, member, note) with its names, words (or the short form, `FitRung`), 18 design px or more, whole, one green on a planks row and none on a line row, 44 px or a pad, whole px, inside the card, clear of RUN / DASH (they step aside under a row that would meet them and show again once the card goes) and the X, the obby card inside its `Room` (or, where today's card does not fit either, Micro-B and no taller than today's); without a record or `Lead` today's card. Fix round 1: `FitRung` under 5; each plank and its 44 px pad clear of Roblox's jump button and stick while `GuiService.TouchControlsEnabled` (the level-ups End too, solo / leader / no next floor) and, on the obby card, of the X's own pad; the obby row on whole screen px of the card with its planks' wood on the stat rows' edges, one text size, even side air, 2 screen px or more between the words' ink and the lip, the owner's full words on Full / Compact ("Play again", "The leader picks what's next") and the level's name in the note at every size; a short landscape phone's card gives the controls back at 14 s in the wait and comes back at the For / the Go. `hc_i2_cards_ack` (once per record, only on screen within 0.7 s, none when it comes on screen later; every CL3 window (the menu, Index, Fusion, Care, Arena, the obby picker, the Dungeon window) or an obby match blocks it on both cards; the leader never acks), `_decline` (Leave, the obby X, a window over the note: "Stay", false, id at once, every 0.5 s until the Off, 4 at most; obby `LeaveMatch` once, a window over the acked obby note too; InMatch over the acked dungeon note declines; Leave closes the card), `_hold` (the card held through the wait, 50 s at most, and the For window, after a Go to its start + 3 s; today's 14 s without a record; taps at For - 0.6 s sent, at For - 0.4 s locked; obby: the pending card outlives the safety net, no tap at 1.0 s left), `_early` (the role's row on the End's first frame; an id seen again never hands an earlier run's record to the new End), `_tap` (a tap locks, 1.5 s unlock, the Go's note; the leader's window / X is not a cancel), `_wait` ("Waiting for your party", locked; Leave live), `_note_back` (a Go brings the closed card back as the note, acks, declines when covered; not in a run or a match), `_solo_count` ("Floor 4 starts in 3", 2, 1, never 0; lane `hc-obbypay`: a player alone in an obby match gets "Easy starts in 3", 2, 1 too, and a second tap where "Play again" was does not leave in the note's first 0.7 s; lane `hc-obbypay2`, owner decision 54: a party's leader too, on "Try <next>" too, after the party left, and with the note 0.5 s late; In = 0 no count), `hc_i2_cards_bonus` / `_bonus_phone` (lane `hc-obbypay2`: the obby card says the win bonus that was paid; a win without one says 0 in the same place on the same card, Full to Micro, owner decision 57; Micro-B shows neither coins nor bonus; a lost match's card is as before), `hc_i2_pick_words_phone` (the level picker promises the full bonus, whole and clear of its PICK tag at 568x320 to 1024x768), `_obby_member` ("The leader picks what's next" and Leave; MatchState's Lead alone draws nothing; the leader gone before the pick: today's card; a card built again shows its tokens at once), `_malformed` (every malformed Restart / MatchResult / MatchState field ignored whole: no row, nothing sent, beside its well-formed control), `_tutorial` (no Open / own Lead: today's cards, nothing sent), `_toast` (no client toast of its own; the server's reason is one toast). Fix round 2 added: the obby footer's line box 2 screen px or more under the planks' wood and shadow at every size (a Micro-B card short of room like today's: the footer steps aside, `FootAside`), one text size per state on the Full tier, the note on two lines never leaves the count alone, the party leader's note kept through In = 3, 2, 1, 0 with no footer and no "Back to lobby" under a solo In = 0 start (`_solo_count`), the dungeon card's owner words required at every size. The I6 follow-up (2026-12-21) added: phones put the Dungeon block on the Ready / Leave row too (every touch size shows it, 568x320 included, with the same rows in the box, 44 px wide and tall), the Obby touch block's text Leave's size wherever it shows, the grown title row and block whole screen px at the dock's 1.25, `hc_i6_invite_retry` (an error asks once more about 30 s later, never a third time; a false never; a newer question drops it), a cancelled restart's footer counting on to today's deadline (`_hold`), a second In = 0 broadcast keeping the solo leader locked (`_solo_count`, G3-M1), a member's first Restart at In = 0 getting the note and its ack (`_obby_member`, G3-M3), the broken note's 1.15 line pitch (`_phone_obby` / `_obby`, G3-M5). **Lane `hc-small3`** (2026-12-22, `.superpowers/held-calls/WAVE_hc-small3.md`; phone world, the Dungeon window's own-party box): `hc_s3_party_row_phone` (10 phones: Ready / Leave keep one box with and without + Invite, 108.8 px at 390x844; the READY line whole in the box, right under Ready / Leave at 568x320, 640x360, 667x375 and 844x390), `hc_s3_party_floor_phone` (the party's floor named in view after a Join, a floor change and a turn; after the party ends the list shows the floor SOLO / PARTY start), `hc_s3_party_keys_phone` (touch + keyboard, small and narrow PC windows), `hc_s3_party_scroll_phone` (the real way in: scroll to JOIN / PARTY, tap, the answer: the new box starts at its top) and `hc_s3_party_second_tap_phone` (13 touch sizes and a PC: taps after the box became another one do nothing for 0.7 s, 0.5 s more after each ignored tap, 1.5 s at most; READY / START act at once; real news of the same box starts no wait). The last two feed a battle team and put the found profile back, so they do not depend on the scenarios before them. Its own `hc(...)` line in `smoke.py` |
| `smoke_hc_saves.lua` | held-calls lane `hc-saves` (wave 2a: the save fields I5, I13 and I15 need; `.superpowers/held-calls/PLAN.md`): wave 0 scaffold, no scenarios yet; both worlds, its own `hc(...)` line in `smoke.py` |
| `smoke_hc_clock.lua` | held-calls lane `hc-clock` (wave 2a: I4; `.superpowers/held-calls/PLAN.md`): wave 0 scaffold, no scenarios yet; both worlds, its own `hc(...)` line in `smoke.py` |
| `smoke_hc_luck.lua` | held-calls lane `hc-luck` (wave 2b: I13, I14; `.superpowers/held-calls/PLAN.md`): wave 0 scaffold, no scenarios yet; both worlds, its own `hc(...)` line in `smoke.py` |
| `smoke_hc_obby.lua` | held-calls lane `hc-obby` (wave 2b: I15; `.superpowers/held-calls/PLAN.md`): wave 0 scaffold, no scenarios yet; both worlds, its own `hc(...)` line in `smoke.py` |
| `smoke_hc_tasks.lua` | held-calls lane `hc-tasks` (wave 2b: I5; `.superpowers/held-calls/PLAN.md`): wave 0 scaffold, no scenarios yet; both worlds, its own `hc(...)` line in `smoke.py` |
| `smoke_hc_chest.lua` | held-calls money lane `hc-chest` (`.superpowers/held-calls/PLAN_hc-chest.md`; branch from hc-cards 1e8d2afb), its own `hc(...)` line in `smoke.py`; server world, booted. White-box reads: `DungeonService.St` / `.Dg`, the lane's `Dg.chestServerStart()` / `Dg.chestInput(run, slot)`, `debug.getupvalue(Dg.chestInput)` for the module-local `Chest` table (its round keys); a call-through spy on `BattleCatalog.DungeonChest` reads every input. `hc_chest_never_replays` (F15: one leader, floor 3 / 4, pad Solo, a party's Start, "Again", "Next" in mixed order and a server restart (St.seq rewound + `Dg.chestServerStart()`): no chest starts its roll from a stream state an earlier chest used, no chest input appears twice, none of the 40 chests is the public formula `run.Seed + slot x 7919`; each comparison proven able to fail on made-up pairs; fix round 2: in each run one chest is opened the way a player does (standing at chest 2 / 3 / 4, the DungeonRequest remote "Chest") and rolls exactly that chest's own input, once). `hc_chest_secret` ((a) two fresh servers with the same public values roll different inputs, pad and "Again"; (b) no opened input is the public formula; (c) live leak scans: in the hall, in the alcove before a pick, after one pick and after the run (16 scans) no attribute / Value outside ServerStorage + ServerScriptService and no remote payload holds that run's inputs, nor (fix round 2) one of the server's six round keys, also right after a server start; the four closed chests look alike to a client, and (fix round 2) so do the three still closed after the first pick, a chest's looks now including its children's classes and the parts' colour / material / transparency / size and the lights; every scan proven on a planted input or key; (d) the public values fixed, 2000 fresh secrets give the catalog's odds; (e) the source: a start makes a NEW `Random.new()` with no argument and draws a GUID; fix round 2: both reach the keys (the GUID held to a constant, 2000 starts give >= 1990 distinct first inputs; the generator held to one seed, 200 starts >= 199; both held, one input; >= 6 integers drawn a start); (f) strength: 2000 starts in one mock second >= 1990 distinct first inputs; 20 000 consecutive inputs no constant step, lag 1 / lag 4 kinds independent; fix round 2: 40 000 consecutive inputs (past the counter's 32 768 wrap) all distinct integers in [0, 2^30)). `hc_chest_odds` ((a) floors 1..7, 20 000 inputs a floor from five fresh secrets against 20 000 base-formula inputs and the catalog's odds, chi-square p > 1e-4, the roll 1..100 uniform, the same amounts; (b) the payer pays the catalog's drop of the input it rolled, the inputs pinned so one Cash, one Tokens, one 2 Gems and one 5 Gems are paid, red proof `NC_HC_CHEST_TAMPER=pay`; fix round 2: each Chest message holds exactly Kind, Amount, Slot). `hc_chest_view` (fix round 2: three fresh servers with the same public values, other secrets and the inputs pinned to other chest KINDS show a client the same world (every instance outside the server-only services, its attributes, a list of properties) and the same remote payloads in the hall, in the alcove before a pick and after the player picks chest 1; masks for the wallet, run counters, MeshLibrary status, event-board clocks, ArenaState and DailyState; the comparison proven able to fail). `hc_chest_load` (fix round 2: the DungeonService ModuleScript cloned and required fresh: the load itself makes the generator from `Random.new()` with no argument and draws a GUID, three loads three first inputs; fix round 3: right after each load no client-readable place holds one of the keys that load drew). Fix round 3: `hc_chest_never_replays` also wraps `Chest.perm` and `Dg.begin` call-through (each of the ten real starts draws exactly four counter values in its own `Dg.begin`, its run's inputs are `Chest.perm(counter before + slot)` in order, the permutation is called nowhere else) and requires every one of the 40 chests, the auto pick too, to roll exactly `run.ChestIn[slot]` once; `hc_chest_secret` (c) a player joining after a server start is sent no key, (e) all six generator draws reach the inputs and all six round keys are used; `hc_chest_odds` (a) floors 3..7 pooled (100 000 inputs), (b) the four pinned chests also picked by hand through the remote and paid exactly; `hc_chest_view` runs a party of two, adds every instance's tags and the CFrames under a ChestBox, compares a fourth time after the leader leaves the alcove while the mate still owes a chest, and compares only the messages DungeonService's own code sends (attributed by the call stack through `Mock._onRemote`; DungeonState as sent but four run counters, Notify with digits kept; other services' clocked pushes such as LeaderboardState, ArenaState, DailyState, ProfileSync are left out and counted; this replaces fix round 2's masks, which were red on the correct product behind some lists); new `hc_chest_pin` (the module-local `Chest` table and `run.ChestIn` named only inside the secret's block, the block's bytes (1835 B, adler32 96876654), `Dg.chestServerStart` called at two places and `Dg.chestInput` at two, DungeonService's two `FireClient` sites and no `FireAllClients`). Lane `hc-small3` (checks only): `hc_chest_view_edge` (`hc_chest_view` with a Double Rewards start placed inside the three servers' comparison, also when the scenario begins less than 55 s before one; `hc_chest_view` itself runs past any edge due within 400 s first), `hc_chest_member_floors` (a party of two on floors 1, 2 and 5: the member's pick by hand, a second pick refused, the auto pick on leaving; each chest rolls its run's own input and pays the picker only; Cash to the coin, by the catalog's Amount and by an income), `hc_chest_props` (the chests' own pieces read with a derived property list) and `hc_chest_pin` counting every form that reaches `Dg.chestServerStart` / `Dg.chestInput` (`pcall(f)`, an alias, a method, a string key, a one-line function) |
| `smoke_hc_playbugs1.lua` | held-calls lane `hc-playbugs1` (the owner's playtest bugs of 2026-12-26, `.superpowers/held-calls/WAVE_hc-playbugs1.md`), its own `hc(...)` line in `smoke.py`; both worlds. A gui made in code with no `ZIndexBehavior` is `Global` in the engine (the mock's default too since this lane; it was Sibling): a child whose ZIndex is under its parent's is painted behind the parent, so the home's stone cards covered their own words. `hc_pb1_gui_behaviour` (pure): every ScreenGui / BillboardGui / SurfaceGui a script makes says `Sibling` by name (an exception goes on the scan's `GLOBAL_ON_PURPOSE` list). `hc_pb1_home_signs`, `hc_pb1_world_signs`, `hc_pb1_client_signs`: the real signs in every state, no word and no pixel icon under a later opaque fill (`SmokeCommon.Contrast.Hidden` over `Contrast.GuiList`, the paint order under the gui's own behaviour). `hc_pb1_trove_sign`: no FREE GIFT board while `Config.Trove` has no group (0 or missing); in a lobby built with GroupId 777 it stands clear of the Sky Trove, the lid's whole swing, the prompt, the walk and the rest of the lobby, on the real mesh Bounds of `shared/MeshManifests` and on the Parts. `hc_pb1_trove_lid`: the lid mesh turns on the published chest's own hinge (`LidHinge`) at rest and through the swing, the Part lid still shuts on the Part chest, the glow between treasure and lid. `PB1_AUDIT=1` prints what each behaviour hides per gui, and the dressed props whose mesh reaches into a neighbour. In renders a mirrored world sign keeps its own behaviour (`dump_gui.lua` `mirrorInto`, `zGlobal` in the dump) |
| `smoke_hc_melee_fix.lua` | held-calls lane `hc-melee-fix` (owner decision 70; `.superpowers/held-calls/PLAN_melee1.md` sections 2, 3.1 and 5, `WAVE_hc-melee-fix.md`), client world, its own `hc(...)` line in `smoke.py`: the gates of the melee attack on real fights (BattleSim at 10 Hz, 80 ms late, mesh pets from the committed manifests, moving targets, the four bosses, a dungeon crowd, a flurry, 60 and 30 fps). Every distance is measured on the voxel twin of the drawn mesh laid on the drawn root, never asked of the game. `hc_mf_box` the mock's model box turns with the PrimaryPart (it was world-aligned: no check could see a wrong gap); `hc_mf_bodies` `client/PetBodies.lua` is what a bake of today's sculpts gives; `hc_mf_bite` G1 the mouth meets the body; `hc_mf_height` G2 every melee pet 0.55 over the floor, never in it at the bite; `hc_mf_jumps` G3; `hc_mf_tempo` G7 no old leap, slow pets rest; `hc_mf_time` G8 the bite's time is the server's; `hc_mf_cost` G10; the effects: `hc_mf_fx_bite` (G4), `hc_mf_fx_looks` every DRAWN piece of a bite watched on every frame for all 8 elements x 7 rarities, on a small enemy and a boss, my bites and the enemy's, and on Graphics Low (nothing on the enemy before the bite, no spike or root over 0.8 x a small enemy's height, nothing left of the bite before it once the pet runs again, the claws / spikes and the burst on the bite, none in the biter or behind its nose, none sliding, the trail on the pet), `hc_mf_fx_hp` (G5, a boss in a crowd too), `hc_mf_fx_fall` a knocked-out pet falls on the bite, `hc_mf_fx_raid` (G9, also with ranged pets and their shots), `hc_mf_fx_twist` a Double strike's and a Thorns' sparks at the teeth, `hc_mf_fx_crowd` (G6). A `'` in its list of bites: another part of the face met the body (a brow at an overhanging belly). Lane `hc-melee-swoop` (owner decision 79, `WAVE_hc-melee-swoop.md`), Swoop's own gates on the same fights: `hc_ms_curve` a small pet dives in a leaning curve, a big heavy one low and flat, one rule by body size (`AttackFx` `BITE.Heft`), no part of it in the floor; every pet not evolved yet has the owner's curve within a tenth of the pitch film's numbers, at that film's camera, at the camera a duel is played at and in a room (every fight has the game's camera behind the trainer, `zoom` studs off; `front`: the trainer looks at their own front; never the one another scenario left); `hc_ms_hit` the snap into the bite, the dead stop, the enemy's jolt, also in the middle of its own shot; `hc_ms_view` a dive never covers the trainer, fills the picture or leaves a 10-stud corridor, also with the trainer in the lane; `hc_ms_rooms` no judder with two or three enemies, from behind and from the front; `hc_ms_walkin` never thrown about on its way to the first enemy; `hc_ms_cast` a bite during the pet's own special draws nothing on a far enemy; `hc_ms_cover` eight pets, Double strike, Thorns, fast biting, 30 fps, 200 ms, Graphics Low. |
| `smoke_hc_fountain.lua` | held-calls lane `hc-fountain` (owner decisions 73 and 76, `.superpowers/held-calls/WAVE_hc-fountain.md`), its own `hc(...)` line in `smoke.py`; server world, booted. `hc_fountain_soft`: the home fountain at levels 1-3: the lamps' light (0.35 / 8 at level 1, the same total at 2 and 3), the stone tint 226,226,232 on the mesh (High, `_low`, every LOD swap) and on the Part build, no Neon part brighter than level 1's lamp. `hc_fountain_only`: the other stations' lanterns and the lobby are untouched |
| `smoke_hc_lagpad.lua` | held-calls lane `hc-lagpad` (owner decision 59, `.superpowers/held-calls/WAVE_hc-lagpad.md`), its own `hc(...)` line in `smoke.py`; server world, booted; courses with fixed seeds. Four scenarios call `MatchService`'s own look at a player (`processPlayerPlaying`, found through `StartMatch`'s upvalues) on courses built by `CourseBuilder` with the clock set by hand, two play real matches. `hc_lag_pads`: an honest walker (run + every dash, centre line and corners cut), five levels, 16 courses, every pad, stalls of 0.5 / 1 / 1.25 / 1.5 / 2 / 3 s centred before, on and after the pad: the pad counts on their own trail; also after 5 s of standing first, and with the catch-up shown as a slide or a burst. `hc_lag_runs`: whole runs with two stalls (one ends on the finish, touch first) win with no refusal. `hc_lag_not_early`: walkers who pause but are seen all the time get no pad early. `hc_lag_attacks` (green before the lane too): teleports to the finish, over one or more pads after standing 0.3 to 30 s, quick hops round a pad, pads out of order; the quickest stand-and-jump run is slower than touching pad after pad. `hc_lag_server_moves`: rescue, revive, respawn and the park on the finish give only the team's checkpoint, and the team's checkpoint does not move by a pad nobody was seen on. `hc_lag_touch`: the finish's own touch (`onFinishTouched`) also looks at the trail; after a stall at most one of any number of touches between two looks of the server runs the whole test over the course's steps (counted, not timed), the touch that ends a stall gives the last pad at once, touches that began up to 11 frames too early for a real speed have it by the server's next look, and a pad whose part is gone is not given |
| `smoke_hc_pets1.lua` | held-calls lane `hc-pets1` (owner words 68 and 69; `.superpowers/held-calls/WAVE_hc-pets1.md`), client world, its own `hc(...)` line in `smoke.py`: `hc_p1_wait_gap` / `hc_p1_fighter_gap` / `hc_p1_follow_gap` (the clear gap from a pet's real corners to the player's body in every fight mode and for the followers, standing, running, turning, backing up, teleported; the waiting fighter also while my camera is flicked round, in every frame, and never a step over 2 studs), `hc_p1_wing_tips` (the waiting fighter and the two helpers never touch: the real distance between their parts over fifteen wing beats, each 24 degrees apart, so the list's order does not decide), `hc_p1_down_stays` (a knocked-out pet lies where it fell: dungeon, duel, raid with their End; I stand on it, beside it, walk away; fighting or not; replaced or my last one; another player's; up again and in the next room at its place), `hc_p1_won_stays` (a won dungeon room, raid and duel: until the floor goes no pet of mine jumps), `hc_p1_end_once` (the end of a raid or duel, won, lost or left early: one team of each player on the screen in every frame, the followers come when the fight's pets go and start where those stood; I run off, go home or fight again at once; my rival's pets, a duel I watch), `hc_p1_next_round` (the next Champion Ring round / dungeon room, whose models are carried over), `hc_p1_walls` (a corner), `hc_p1_run_size` / `hc_p1_run_leave` (the Dungeon's drawn size, `Config.Pets.Dungeon`: looks only, back without a jump), `hc_p1_camera` (the camera keeps its own direction while the player faces and runs any way, small looks and a quick look back, a 10 studs wide corridor: no pet between it and the player), `hc_p1_door` (`DungeonBuilder`'s own corridors, straight and with a bend, and the closed barred door: walking in and out, standing there, small steps, the camera all round and swaying; hidden share, screen share, walls, rays, and all three pets there in every frame), `hc_p1_door_back` (out of a bend into the hall from five moments: full size again within 2 s), `hc_p1_hall_rest` (standing in the hall: a pet with a wall at its place finds another and stays there), `hc_p1_bend` (the first corner of a bend: stopped there, looking to the hall, the camera all round, leaning on a wall: as at the door, and the pets rest), `hc_p1_bend_side` (that corner reached any other way: waited near the mouth, along the hall's wall, teleported, at every moment of the looks' cycle; the open hall stays open), `hc_p1_door_party` (a party of four there), `hc_p1_cost` (rays, instances). The mock's `Model:ScaleTo` / `GetScale` really scale since this lane; `workspace:Spherecast` is new (a part's box grown by the ball's radius) |
| `smoke_hc_trove.lua` | held-calls lane `hc-trove` (wave 1c micro: C43; `.superpowers/held-calls/PLAN.md`, lane hc-trove): the proof that the Sky Trove's switch is ONE number. `hc_c43_soon_shipped` (server): `Config.Trove.GroupId` ships 0 (the loaded Config and its source text); a player who joins under the shipped Store switch (`SmokeCommon.StoreShipped`, in Studio) gets `StorePreview` false from StoreService itself and State Soon, not Preview; the booted lobby's Join sign "Group rewards coming soon!" with no JoinTitle / JoinReward and no FREE GIFT board, the prompt's Group row Soon, a `TroveRequest("Joined")` makes no call and pays nothing; `README.md` "The Sky Trove" gives the switch-on steps in order (set the number, rebuild, publish, then one live test straight away) and promises no test "before players see it" (a publish reaches them at once). `hc_c43_one_number` (server): only GroupId = 777 (set and restored inside; the loaded `Config.Trove` equals the block `Config.lua` ships, every other field evaluated from the source text, at the start and again at the end): State Open, a lobby built under 777 (a second `LobbyBuilder.Build()`, the booted lobby set aside and put back) reads "JOIN THE GROUP!" exactly (the source "Join the group!" in the Title role's capitals) over "2,000 Cash + 200 Tokens", one verified `IsInGroupAsync(777)` pays exactly 2,000 Cash + 200 Tokens once, a second request, a second server (DataService + TroveService copies) and a rejoin pay nothing more; back at 0 a fresh build reads "Group rewards coming soon!" and State is Soon. `hc_c43_soon_shipped_client` / `hc_c43_one_number_client` (client): the row "Coming soon" with no button for Soon; Join for the server's Open state while the client's own Config copy says 0, and a click then runs PromptJoinAsync with the server's 777 and sends "Joined" once (the client neither reads nor gates on its copy; again at 555: 777 again), Done disabled, back to "Coming soon". Green on the base by design (PLAN.md section 1, rule 4's named exception); the lane shows each one red on a scratch src with the switch broken |
| `smoke_hc_dock_o1.lua` | held-calls lane `hc-dock-o1` (micro after wave 1b: O1, the owner's DOCK-A A, toasts use the free foot room while a phone window is open; `.superpowers/held-calls/PLAN.md` section 4b): four checks, phone world. `hc_o1_toast_foot`: the Pet Index, the Pet Garden, the Food Machine and the Dungeon window docked at 568x320, 640x360, 667x375 and 844x390, one toast then two, no toast on the window, a menu tile, the slim bar, RUN or DASH; at 568x320 the newest under the tiles with every line; at 640x360 two toasts; every toast's card and lip on whole screen px (the Fable gate's round 1: at 667x375 the narrowed column's stack scale was off the screen factor); the same at 780x360 and 800x360 (owner decision 21, the O1 follow-up), where the newest toast stands under the tiles and two toasts show, each under the tiles (beside the Pet Garden and the Food Machine it lay on the window's title); there with the tutorial folded beside the Pet Garden (step 11) and the Food Machine (step 14), Nimbus' lone tile under the column (owner decision 22, the follow-up's stand-in round 1): the newest toast under the tiles, off the window, 4 px of ink off the guide; two raised, none within 4 px of the guide, none lost, the one that waited off the guide and the window at rest; (owner decision 31) the tall evolve "(max)" feed toast: no toast within 4 px of the drawn guide while it shows (the tile steps aside), the guide back in its place once it has gone. `hc_o1_floor_back`: the positive control (a toast under the old 72% floor with the thumbstick hidden), the corner and the floor back on close, no toast on the thumbstick, the jump button, RUN or DASH with no window or a dock that keeps the thumbstick. `hc_o1_not_elsewhere`: "same as base", the toast rectangles on PC sizes, a touch tablet, portrait and a ring fight against `tools/fixtures/hc_dock_o1_base.txt` (taken on the lane's base by record mode, `NC_HC_DOCK_O1_RECORD=1`, which writes only `hc_dock_o1_base.txt.new` and fails). `hc_o1_pta_dock_case`: `pta_toast_clear`'s 640x360 dock case re-homed in the phone world, its assertions word for word, a real window tapped open, at the four sizes; its own `hc(...)` line in `smoke.py` |
| `smoke_hc_dock_o2.lua` | held-calls lane `hc-dock-o2` (micro after wave 1b: O2 = DOCK-B pick A, the folded tutorial strip narrows beside a docked window; `.superpowers/held-calls/PLAN.md` section 4b), phone world, its own `hc(...)` line in `smoke.py`: `hc_o2_strip_fits` (beside the Pet Index, the Pet Garden, the Food Machine, the Dungeon and the Ring window at 568x320, 640x360, 667x375 and 844x390, and (hc-pins) 780x360 and 800x360 with the lone tile's place there as a record (as built, 0.5 px): the strip narrowed and whole beside the Garden and the Food Machine at 844x390, at or over `STRIP_MIN_W`, no text cut at any of the 21 steps; elsewhere only Nimbus' tile; clear of the window, the menu tiles, the vitals and the touch keys; the guide back as before when the window closes), `hc_o2_tile_tap` (T1 decided in plan: while a docked window is open a tap on the tile does nothing and nothing of the guide takes the tap; the positive control: no window, a tap opens the card), `hc_o2_tile_vs_toast` (hc-pins: in a loaded player's wallet, Cash 0 and Gems 0, three strips; with a 1024x768 tablet and a 900x600 PC window (mouse and keyboard), the strip beside the Pet Garden and the Food Machine with one and two toasts, each 4 px off the strip, the menu tiles and the window; on the branch that holds `hc-dock-o1`, merged in: the lone tile beside the Pet Index and the Dungeon at the four sizes and, Fable gate round 1, the narrowed strip beside the Pet Garden and the Food Machine at 844x390, with one and two toasts raised: no toast within 4 px of the guide's ink or of the docked window, the guide and every shown toast whole; where the room holds one toast beside the guide the second waits, none lost, and it keeps off the guide and the window where it rests when it comes back; the playtest's long Index toast is never sent onto the window by the guide: measured against the same toast with the tutorial off; Opus stand-in gate 2 round 1: beside the narrowed strip every toast keeps 4 px of ink off the menu's drawn tiles and fold tab; owner decision 31, the tile steps aside: the Food Machine's own feed toasts (ate-berries, level-up and evolve lines) and the long Index toast at 568x320, 640x360, 667x375, 844x390, 736x414, 780x360 and 800x360, one the room above Nimbus' lone tile holds keeps 4 px off the shown tile, while one it cannot hold shows the tile is out of sight and the toast stands where it does with the tutorial off, whole and off the window at the gate sizes, and the toast gone the tile is back in its place; the tile through a toast's life at 640x360 and 780x360 (expiry, the tutorial's next step, a second toast before or after it, the window closed): never a toast within 4 px of the drawn tile, out of sight only while a toast stands over its place, back once the column is empty), `hc_o2_strip_vs_toast` (pitch4 stripfold, owner decision 33 B, lane `hc-fold`; moved out of `hc_o2_tile_vs_toast` by the Opus stand-in gate's fix round 1, its 600 s scenario deadline: with no window open at 640x360 and 667x375, one toast and two raised 0.3 s apart, on every frame a toast card within 4 px of the folded strip's place has the strip show as Nimbus' lone tile, no toast within 4 px of the tile, folded until it unfolds 1.5 s (`K.UNFOLD_HOLD`, +- a frame) after the last card has left the place, the strip back whole; the toasts show as with the tutorial off (the same cards on the same frames, each resting in the same place); 844x390 unchanged), `hc_o2_close` (beside the Pet Index, the Food Machine, the Dungeon and the Ring at 640x360, 667x375, 844x390 and (hc-pins) 780x360 and 800x360 the guide on every frame of 1/30 s while the window opens (30) and closes (75): never off the screen, on a touch key, a menu tile or the shown vitals; back as before after the close), `hc_o2_toast_frames` (pitch4 Task 5, owner decisions 35 and 36 and the decision 31 minors, lane `hc-fold`: beside the docked Food Machine at step 14 at 640x360, 667x375 and 780x360, every frame of 1/30 s: none lost; no toast within 4 px of the drawn guide, the window docked or not; no toast that fits rests within 4 px of the tile's place for 0.5 s or more (the gate's probe, red on mutant M2); two toasts that fit never hide the tile and the one pushed out never shows again (it goes at once); the window closed and reopened after 0.3 s and 1.2 s, and closed, toast, reopened, while the tall '(max)' toast shows; the column empty, the tile back in its place; fix round 1 of the Opus stand-in gate: the Food Machine opened while a toast that fits shows, the tile out of sight on at most one frame where no toast meets its place; the Shop, the Pets window and the Food Machine at 1280x720 (PC), the Shop and the Food Machine at 844x390 and the Food Machine at 640x360 closed while a toast shows: the guide out of sight on no frame after the close, the lone tile beside a closing dock only while the dock is still listed and on the frame it goes, DOCK_WAIT's hand-over as on the base; fix round 2: the Food Machine opened 0.1 s after the last toast started to leave, at 640x360, 667x375 and 780x360: the tile out of sight on at most one frame where no toast meets its place). `hc_o2_tile_vs_toast` adds, at 736x414, owner decision 36's line: the Food Machine's two evolve toasts stand under the menu tiles, whole and 4 px off the window, with the tutorial off and beside the guide (red on the lane and its base: not built, see `WAVE_hc-fold.md`) |
| `smoke_hc_index.lua` | held-calls lane `hc-index` (micro after wave 1b: IDX, the Pet Index's rarity tabs as a rail down the side; `.superpowers/held-calls/PLAN.md` section 5b): ten checks (`hc_idx_record_safe` pure; `hc_idx_pc` client; `hc_idx_rail`, `hc_idx_no_snap`, `hc_idx_head`, `hc_idx_claim_row`, `hc_idx_marker`, `hc_idx_more_below`, `hc_idx_portrait_same`, `hc_idx_turn` phone world) and the base records in `tools/fixtures/hc_index_base/` (taken by `NC_HC_INDEX_RECORD=1`, which only ever writes `<name>.txt.new`); its own `hc(...)` line in `smoke.py`. **The "same as base" pins fold two kit parts** (`folded()`; PLAN 5b.5 "The fold"): the footer's `SignKit.FitBlocks` blocks (`/Footer/Bar/Block<n>` and their Face and Lip) are read without their rectangles, and the window's X (`NeonKit.CloseBlock`) by its centre, so no pin reads the footer blocks' rectangles or the X's size: the integrator's case B run cannot see them, and the lane's gates read them on the pixel-identical 390x844 and 1920x1080 renders (5b.8). Retakes use the task-0 record command word for word. **Lane `hc-indexrail`** (`.superpowers/held-calls/PLAN_pitch4.md` Task 2, owner decisions 26 C and 38: the rail on small tablets and PC windows with the reward row's short words) adds lines to four of them and two records (`rail_1180x820`, `rail_1280x720`, taken on its cut 59e0ab36): `hc_idx_rail` (1024x768, 1080x810 and 1133x744 touch, and 1133x744 with Roblox's Body measure: the rail, its rows, Elements' word; every pet's card at 1024x768 with its three tags and name whole, the card's share kept; 1180x820 same as today), `hc_idx_claim_row` (the short words exactly, whole by real widths and 4% wider; Claim 120 x 44.8 screen px or more), `hc_idx_pc` (1100x700 and 1200x700 the rail, 1000x700 the strip, 1280x720 same as today, and the same again after a phone opened the Index first: the window's rects do not depend on what opened it before), `hc_idx_turn` (1180x820 -> 1024x768 -> 1180x820 with the window open: the fresh-open trees). Its lines run under `atGame`: a face role's text (Font Unknown) measured as the game measures it, Builder Sans Bold times `Theme.MeasureSpare.Body`. Its fix round 1 after the Fable gate adds: the group meter at 1080x810 and 1024x768 with FredokaOne's real widths (every box 8 screen px or more with its edge, no pips), a Rainbow copy and a Golden hybrid on the 1024x768 card line, the short-words line on PC 1040..1100x700 (the rail on its short words never with the caption 'at 6 / 6'), the X's own size after a phone, and seven resize / turn pairs with the window open that must equal a fresh open (`resizedLikeFresh`). Lane `hc-small` (`.superpowers/held-calls/PLAN_hc-small.md`, client world): `hc_idx_cards_pc` (owner answer Index 1: every card, the fused copies and hybrids too, at PC 1066..1220x700, 1100/1200x720 and 1100x740 with the mock's and the game's measure: every tag whole in the card's body; a card the base record `cards_pc.txt` marks whole keeps its View and banner heights exactly, one it marks cut gets a picture under `VIEW_H_CARD_MIN` and at least `VIEW_H_CARD_TIGHT`, no smaller than its tags need; the body's rect as recorded) and `hc_idx_header_pc` (owner answer Index 6: every group's header at PC 1280x800..2560x1440 and touch 1024x768..1366x1024 at the game's real widths: the title whole in its box and 4 px or more before the boxes, the boxes 4 px or more before the count's ink, or the boxes hidden and the count whole at the right end 4 px from the title; never the old fill or pips; every (size, group) the base record `header_pc.txt` marks ok exactly as recorded; 1536x864 <-> 1920x1080 with the window open equals a fresh open) |

### Mesh mode: `--mesh` (Phase 6)

`python3 tools/smoke.py --quick --mesh` runs the pet scenarios again on Blender-mesh pets (about 1 minute). Real
games get their meshes from Roblox asset ids, and the mock has none, so this mode sets `NC_MESH_FIXTURES=1`:
`smoke_p6_pets.lua` installs fake MeshIds and fixture templates built from the committed
`src/shared/MeshManifests/*.lua` (every pet-class key: `pet_`, `wing_`, `acc_`, `hyb_`, `evo1_`, `evo2_`, `evowing_`,
`star_gold`) into the real `MeshLibrary` on both worlds, so `PetBuilder.Build` takes the mesh path.

* Without `--only` it runs a fixed set of pet scenarios (petbuilder, evolved, p3evo_pets, storm_pet, client_pets,
  the follower / looks / evolved / fusion scenarios ...). With `--only a,b` it runs those plus the two
  `*_mesh_on` install scenarios.
* A mesh pet carries `ML_Mesh = true`. Checks that count voxels (part floors, "two nostril dots", ">= 20 magma
  cracks", "High detail = more parts than Low") are gated on that attribute (recipe 4.9): in mesh mode they check that
  the named part is there, that the model stays under the same part cap, and read `PB_Detail` for the detail level.
  Name checks (`Basalt`, `HydraHead`, `EyeIris` Neon on Glow pets ...) still apply in both modes.
* `tools/run_checks.sh` runs it as the step "Smoke test, mesh mode" after the normal smoke test (skipped when you
  pass `--only`).

## Save round trip: main's saves against this branch (release step 1)

`py -3.12 tools/save_roundtrip.py` answers the release question "will the live game's saves survive this branch, and
will a rollback survive it too?" without a real DataStore, a network or an API key.

- MAIN's code is read from git (`origin/main` by default, `--main-ref <commit>` for another one; the commit id is
  printed) and booted as a real server in its own Lua world. This branch boots the same way in other worlds.
- All worlds share ONE fake DataStore that lives in the Python process (`tools/save_roundtrip.lua` replaces
  `Mock.DataStore.Data` with a proxy), so one server really reads what another wrote, and two branch servers really are
  two servers with two lock ids.
- `build`: main's own save code writes the fake saves: a new player, a maxed player (every field, big numbers, every
  pet), two saves with missing fields, two v1 legacy saves, a player with nothing stored, and four players whose home was
  number 13 to 16 (gone since ring12: only the "last home" hint may go, the plates note stays owed).
- `load`: main's reading of each save against this branch's reading, field by field; and the record each one stores.
- `rollback`: this branch writes the saves (lock fields, Store / Daily / Trove / Pity, progress, and two Week Wisps,
  a pet main's catalog does not know), main reads and saves them, this branch reads them again.
- `crash`: a branch server dies before a player's first full save and the next server is main: a v1-only player's
  Tokens must reach main (the claim's record carries them), a brand-new player stays brand-new; then the branch reads
  main's save, and the dead server's own record.
- `lock`: two servers, a rejoin, a server hop with a slow last save, a crash (the lock expires), and a mixed fleet
  (a main server and a branch server on one save, both ways).

Every difference is printed in the FIELD DIFFERENCES list with the reason it is allowed; one that is not in the allowed
list fails the run. Lines marked ROLLBACK COST are what a player loses if the owner restores main and the player then
plays on main (`docs/release/step1-rollback.md`). `--only build,lock` runs some phases (`load`, `rollback`, `crash`,
`lock`; `build` always runs), `-v` prints passing checks,
`--json FILE` writes the checks and differences, `--dump FILE` writes the fake saves. `--branch-root DIR` tests a copy
of the branch: break the copy on purpose and the run must go red. `tools/run_checks.sh` runs it after the smoke test.

## Gate vortex textures (Phase 6 W2b)

`blender/textures/build_vortex.py` (numpy + Pillow, seeded, about a second) writes the white + alpha PNG layers of the
gates' swirling vortex to `blender/textures/vortex/` (disc, core, arms, fine, streaks, rim, crackle 1-4) and the index
`blender/textures/textures.json`; `python3 blender/textures/build_vortex.py --sheet x.png` adds a contact sheet. They
are uploaded later with `python3 tools/upload_assets.py --textures` (dry run by default; `--upload` only with the
player's OK), which writes `src/shared/TextureIds.lua` (numbers only, check.mjs rule `texture-ids`); if Roblox hands
back Decal ids, `--textures --set-id KEY=<image id>` swaps in the Image ids (`docs/phase6/OWNER_UPLOAD.md` section 6). Until then
`client/PortalVortex.lua` draws the effects-only fallback (Beam spiral arms, inward particle streaks, rim crackles);
with every id present it shows the textured SurfaceGui layers. `tools/smoke_p6_portalfx.lua` covers both modes.

## Phase 6 tools: the Blender models

The Blender kit itself is described in `blender/README.md`; the upload checklist for the owner and the upload session
is `docs/phase6/OWNER_UPLOAD.md`. Blender runs as a Python module: `/tmp/claude-0/bpyenv/bin/python` (setup in
`blender/README.md`). Everything here works offline; nothing talks to Roblox unless `upload_assets.py` gets `--upload`.

**Build the meshes:** `blender/build_all.py` reads `blender/catalog/<class>.json` and writes `blender/out/<key>.fbx`
(+ `.manifest.json`, `.tris.json.gz`; not committed), the committed `src/shared/MeshManifests/<key>.lua` and
`blender/meshes.json` (the uploader's index: fbx, displayName, contentHash, structureHash, fbxSha256).

```sh
/tmp/claude-0/bpyenv/bin/python blender/build_all.py --class pets             # one class (repeatable)
/tmp/claude-0/bpyenv/bin/python blender/build_all.py --key pet_dog --key acc_crown
/tmp/claude-0/bpyenv/bin/python blender/build_all.py --all                    # every class
/tmp/claude-0/bpyenv/bin/python blender/build_all.py --class pets --preview   # + Cycles sheets of the class's previews
python3 blender/build_all.py --class home --no-export                         # no bpy: manifests + numbers, no FBX
python3 blender/build_all.py --list                                           # every class and key
```
Classes: `calibration` (cal_axes + the test key prop_portal_reference), `pets`, `evolved`, `creatures`, `gates`,
`lobby`, `home`, `arenadungeon` (798 uploadable keys, `_low` keys included; `home`'s 80 `_low` keys and
`prop_plot_low` are new in W3). A key over its budget fails the build (exit 1), and so does any catalog `set` over its budget.
`--no-export` still rewrites the manifests and `meshes.json`: finish with an export build. meshes.json then has
"fbxSha256": null for every key whose contentHash changed, and tools/upload_assets.py refuses that key until an export
build with /tmp/claude-0/bpyenv/bin/python. Same input = same bytes and the same `contentHash`.

**Budgets:** `python3 tools/mesh_budget.py` prints the triangle / MeshPart sum of a scene from the committed
manifests (default: the busiest phone view, 12 players x 3 pets in the lobby + every gate / lobby key + 4 max-tier
home plots, budget 300k triangles / 400 parts). `--keys` adds every key, `--scene <file.json>` sums another scene
(for example `docs/phase6/review/home/plot_scene.json`), `--check` exits 1 when the scene is over its budget.

**Name contract:** `python3 tools/mesh_names.py` lists every part / palette name the game or a test looks up by name
(those must never be baked into a `Fixed` part); `python3 tools/mesh_names.py --check blender/out/*.manifest.json`
exits 1 when a built key bakes one. The kit uses the same list.

**Key contract:** `python3 tools/mesh_keys.py` lists every complete literal key in a `Mesh.tag(<target>, "<key>"` call
in `src` and whether it has a manifest; `--check` exits 1 when a tagged key has no `src/shared/MeshManifests/<key>.lua`
or a key the lobby-shop build made (`BUILD_KEYS`; `gem_world_low` reserved) is named nowhere in `src`. Prefixes joined
with `..`, variables and comments are skipped. `tools/test_mesh_keys.py` tests the scanner offline; `run_checks.sh`
runs both (the unit tests and `mesh_keys.py --check`).

**Look at a mesh** (no Studio; the manifest's boxes coloured like the game colours them):
```sh
python3 tools/render_model.py meshkey:pet_dog:pebble_pup -o key.png      # one key, coloured for a pet's look
python3 tools/render_model.py meshpet:pebble_pup -o pet.png              # body + wings + accessory (add :Low)
python3 tools/render_model.py meshevo:twilight_dragon:2 -o evo.png       # evolved body + its evo wings (1 or 2, add :Low)
```
(`python3 tools/render_model.py --list` shows them too.) `meshpet` picks the body variant from the pet id (`waffle_corgi` -> `pet_dog_corgi`)
and puts the accessory at its manifest's `Meta.attach`; `meshevo` puts the wings at the wing manifest's attach.

**Tests:** `python3 tools/test_upload_assets.py` runs the uploader against a local fake of the Open Cloud Assets API
on 127.0.0.1 (create, PATCH keeping the id, new asset on a structure change, 429 retry, resume after a timeout,
refresh, moderation, creator lock, throttle, the no-duplicate create rules (`pendingCreate`, `--adopt`,
`--not-created`), stale-FBX refusals, images never PATCHed, `--set-id`, `--class`, the check.mjs PortalVortex rule;
76 checks). `python3 blender/kit/selftest.py` checks the kit (hooks,
recipes, determinism, manifests). `python3 tools/smoke.py --quick --mesh` runs the pet scenarios on mesh pets (see
"Mesh mode" above). The Phase 6 smoke files: `smoke_p6_mesh.lua` (MeshLibrary: empty ids = no-op, fit, loader,
Assemble, Swap, Tag / Dress), `smoke_p6_pets.lua` (the pet mesh path), `smoke_p6_evofx.lua` (PetFx),
`smoke_p6_creatures.lua`, `smoke_p6_gates.lua`, `smoke_p6_lobby.lua` (world meshes),
`smoke_p6_portalfx.lua` (gate animation + vortex); the arena, dungeon and home mesh checks live in
`smoke_p3_arenaworld.lua`, `smoke_p5_dungeon.lua` and `smoke_p2_homeworld.lua` (`p3arena_mesh`, `p5dgn_mesh`,
`p2home_mesh`).

**Upload (dry run):** `python3 tools/upload_assets.py --help` explains everything. Without `--upload` it only
prints the requests it would send (the key hidden) and writes nothing:
```sh
python3 tools/upload_assets.py                    # every key in blender/meshes.json
python3 tools/upload_assets.py --only cal_axes    # some keys (repeatable or comma separated)
python3 tools/upload_assets.py --class pets       # every upload key of blender/catalog/pets.json (+ --only keys)
python3 tools/upload_assets.py --textures         # the vortex images (blender/textures/textures.json)
python3 tools/upload_assets.py --textures --set-id vortex_arms=123   # Decal id -> Image id (sends nothing)
```
`--upload` (real; only with the owner's OK, see `docs/phase6/OWNER_UPLOAD.md`) needs `ROBLOX_API_KEY`,
`ROBLOX_CREATOR_ID` and `ROBLOX_CREATOR_TYPE` in the environment and writes `blender/upload_state.json` +
`src/shared/MeshIds.lua` (or `blender/textures/upload_state.json` + `src/shared/TextureIds.lua`). Other flags:
`--refresh` (re-read moderation), `--force` (send unchanged keys; refused for images), `--poll-timeout N` (seconds,
default 300). `--class C` (repeatable / comma separated) adds the keys of `blender/catalog/C.json` without
`"upload": false`, `_low` keys included; an unbuilt one is refused with the build command. `--textures --set-id
KEY=ID` records the Image id as `assetId`, keeps the Decal id as `decalAssetId` and rewrites `TextureIds.lua`
(written only with `--upload`; it refuses unknown keys, non-numbers, the Decal id and mesh keys unless
`--allow-mesh-set-id`).
If a key says "the create of KEY may have reached Roblox": look in Creator Hub > Creations for its name. Found:
`python3 tools/upload_assets.py --upload --only KEY --adopt KEY=<id>`. Not there:
`python3 tools/upload_assets.py --upload --only KEY --not-created KEY`. A key that says "was not exported from this
contentHash" has `"fbxSha256": null` (a `--no-export` build) or another FBX: rebuild it with
`/tmp/claude-0/bpyenv/bin/python blender/build_all.py --key KEY`.

**Vortex textures:** `python3 blender/textures/build_vortex.py` (no `--help`: it builds at once) rewrites the 10 PNG
layers and `textures.json`; see "Gate vortex textures" above.
