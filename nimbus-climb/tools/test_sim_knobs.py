#!/usr/bin/env python3
"""Checks of the wave-2 knobs of tools/sim_tycoon.py (held-calls PLAN.md 2.6: --pity, --index, --obby-once, --tasks,
--double with --battle-tokens). Plain Python, light, no slot (the sim's own rule). Exit code 0 = all passed.

    py -3.12 tools/test_sim_knobs.py                 every check (about 3.5 minutes: the seven rows run once each)
    py -3.12 tools/test_sim_knobs.py --skip-rows     the knob checks only (about 1 minute; not the gate)
    py -3.12 tools/test_sim_knobs.py --save-base     write the "before" outputs again from the commit before the knobs
    py -3.12 tools/test_sim_knobs.py --cross-check   the numbers page's rows once more through the knobs (see below)

WHAT IT CHECKS, with the numbers the owner approved (owner decision 9; PLAN 12.1). They are typed here a second time on
purpose: a number changed in the sim alone turns this red.
  --pity        over 200,000 seeded pulls a machine the top egg's rate is the hard-pity formula's value
                p / (1 - (1 - p)^N), 2.31 / 5.74 / 3.84 / 2.56% for 100 / 40 / 50 / 75, within 0.1 point, and no dry
                streak reaches the count. Control: without the knob the rate is p and a streak does reach the count.
  --index       the seven prizes add up to exactly 54,810 tokens for a player who completes every set, each credited
                once, at the minute its set completes; the Cash perk is x1.03 with three sets, never over x1.07; it
                multiplies with the x2 pass (x2.14, not x2.07); a set claimed during the run raises the factor from the
                first scoop after the claim (Result.cash_factor); a set paid twice stops the run with an error, not a hang.
  --obby-once   the one-time obby tokens add up to exactly 1,695 for a player who earns every flag, and to nothing more
                on a second clear.
  --tasks       a sim day credits 65 to 80 tokens (three of the five tasks 20 / 30 / 25 / 25 / 20), never a fourth
                task; the weekly adds 5 gems a week to --gems.
  --double      --double H --battle-tokens R adds exactly H x R tokens a sim day, and nothing with either at 0.
  --obby-chain [hc-small2, PLAN_hc-small2.md item 2; report-only, no target] the obby loop input reads
                src/shared/Config.lua (Match.PartyCountdown / IntroCountdown / EndScreenSeconds / TokenBonusOnWin /
                TokenBonusOnAgain, typed here a second time) and moves with it (a copy with PartyCountdown 30 moves only
                the pad case, by 15 s); instant < note < pad between two wins; the shipped pay (lane hc-obbypay2, owner
                decision 53): in the note case a day's first win comes from the pad with the full bonus, each later one
                from "Play again" with the smaller one, so a typical child earns the pad's Tokens an hour within 5%; the
                chain's Tokens go into the knob wallet and buy floor(Tokens / 50) Cloud spins, the kid away from the
                yard meanwhile; --obby-chain / --obby-rates through the command line print simulate()'s / obby_loop()'s
                numbers, --obby-rates exits 0 (report only).
  wallet        every 50 knob tokens are a Cloud spin at any rate (worked out again in fractions), bought at the minute
                the 50th token is in; what is left stays under one spin. Five rates are compared purchase for purchase
                with grants of 50 tokens at the exact minutes, so a plain float wallet (a spin a minute or a day late,
                often with the same count at the end) turns red.
  command line  every flag through sim_tycoon.py's command line (how the matrix lines run it), alone and all at once:
                the print says what it was told and its timeline player is simulate()'s with the same knobs; the Monte
                Carlo players (every target is judged on them) are simulate()'s with the same knobs too.
  held sets     (owner question 3 may turn this) --index N picks the paid band of --cash-mult x1.0N; no set held, or
                sets claimed on the way, keep the plain band.
  off           with no knob the six matrix rows of run_checks.sh (and the plain player, --gems and --check) print
                output identical to the commit before the knobs (KNOBS_BASE): a diff against the saved outputs in
                <main checkout>/.superpowers/held-calls/evidence/integrator/knobs_rows_base_<commit>/ (--save-base
                writes them from `git show`, so they can always be made again); sim_tycoon.py --check is ok.

--cross-check (PLAN 2.6 "the cross-check is owed"; about 8 minutes, light, one run at a time)
  The numbers page the owner approved was made WITHOUT the knobs: its sim rows stood in for them with --grant and
  --cash-mult (pitch2/numbers/run_tycoon_series.py). This mode reads those rows from pitch2/numbers/model.json (blocks
  obby_sim, tasks.sim, index.sim, combined_sim; the flags of each from tycoon_series.json), runs each once more through
  the knobs (CROSS below says how each row is expressed) and compares: the Villa and first-prestige minutes within 2
  minutes, and the same verdict lines (the last line, and the same targets MISSED). It also sets the page's luck-meter
  rates beside the knob's. Exit 0 = every row agrees. A row that disagrees is NOT a tool detail to tune away: the owner
  approved the numbers on the page's result, so both results go to the owner (--json FILE keeps them).
"""
import argparse
import contextlib
import io
import itertools
from fractions import Fraction
import json
import os
import random
import re
import subprocess
import sys
import tempfile
import unittest
import warnings

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import sim_tycoon as S  # noqa: E402

SCRIPT = os.path.join(HERE, "sim_tycoon.py")
KNOBS_BASE = "2641cb90"  # held-calls, the commit before the knobs

# ---- the approved numbers (owner decision 9; PLAN 12.1), typed here independently of the sim ----
MACHINES = ["Cloud", "Storm", "Sky", "Celestial"]
PITY_AT = {"Cloud": 100, "Storm": 40, "Sky": 50, "Celestial": 75}
PITY_RATE_PCT = {"Cloud": 2.31, "Storm": 5.74, "Sky": 3.84, "Celestial": 2.56}
TOP_EGG = {"Cloud": "Epic", "Storm": "Legendary", "Sky": "Mythic", "Celestial": "Secret"}
TOP_P = {"Cloud": 0.02, "Storm": 0.05, "Sky": 0.03, "Celestial": 0.02}  # the top egg a spin today
INDEX_PRIZES = [150, 360, 900, 2400, 6000, 15000, 30000]  # Common .. Secret
INDEX_TOTAL = 54810
OBBY_LEVELS = ["Easy", "Medium", "Hard", "Extreme", "Saint"]
OBBY_FLAGS = ["first", "bronze", "silver", "gold"]
OBBY_PRIZES = {"first": [25, 50, 90, 150, 250], "bronze": [10, 20, 35, 60, 100], "silver": [15, 30, 55, 90, 150],
               "gold": [25, 50, 90, 150, 250]}
OBBY_TOTAL = 1695
OBBY_PER_LEVEL = [75, 150, 270, 450, 750]
TASK_PRIZES = [20, 30, 25, 25, 20]
WEEKLY_GEMS = 5
PULLS = 200000
PULL_SEED = 1128  # the numbers page's Monte Carlo seed (pitch2/numbers/econ_model.py)

# [hc-small2] the obby loop input: the Config values it must read, typed from src/shared/Config.lua (held-calls f5dfc4cc)
OBBY_MATCH = {"PartyCountdown": 15, "IntroCountdown": 5, "EndScreenSeconds": 10}
OBBY_WIN_BONUS = {"Easy": 10, "Medium": 20, "Hard": 35, "Extreme": 60, "Saint": 100}
OBBY_AGAIN_BONUS = {"Easy": 0, "Medium": 5, "Hard": 20, "Extreme": 45, "Saint": 85}  # [hc-obbypay2] owner decision 53
CONFIG_LUA = os.path.join(ROOT, "src", "shared", "Config.lua")

# the rows whose output must not move while every knob is off: (saved name, flags)
ROWS = [
    ("plain", ["--quiet"]),
    ("row1_daily_grant", ["--quiet", "--daily", "--grant", "2000@3,200"]),
    ("row2_daily_vip", ["--quiet", "--daily", "--vip"]),
    ("row3_cash2", ["--quiet", "--cash-mult", "2"]),
    ("row4_xp2", ["--quiet", "--xp-mult", "2"]),
    ("row5_cash2_xp2", ["--quiet", "--cash-mult", "2", "--xp-mult", "2"]),
    ("row6_everything", ["--quiet", "--cash-mult", "2", "--xp-mult", "3", "--dungeon", "0.1", "--daily", "--grant", "2000@3,200"]),
    ("gems", ["--gems"]),
    ("check", ["--check"]),
]
SKIP_ROWS = False


def catalogs():
    """The game's catalogs through the sim's own loader (lupa); its open() calls are never closed, which is not this
    test's business."""
    with warnings.catch_warnings():
        warnings.simplefilter("ignore", ResourceWarning)
        return S.load_catalog(with_pets=True, with_battle=True)


def main_checkout():
    """The main checkout (git's common dir; every worktree shares its .superpowers folder), or None."""
    try:
        res = subprocess.run(["git", "-C", HERE, "rev-parse", "--path-format=absolute", "--git-common-dir"],
                             capture_output=True, timeout=30)
        if res.returncode == 0:
            common = res.stdout.decode("utf-8").strip()
            if common:
                return os.path.dirname(os.path.normpath(common))
    except (OSError, subprocess.SubprocessError, UnicodeDecodeError):
        pass
    return None


def held_calls_dir():
    top = main_checkout()
    return os.path.join(top, ".superpowers", "held-calls") if top else None


def base_dir():
    hc = held_calls_dir()
    return os.path.join(hc, "evidence", "integrator", "knobs_rows_base_" + KNOBS_BASE) if hc else None


def run_sim(flags, script=SCRIPT, cwd=ROOT):
    """(exit code, stdout + stderr) of one sim run, the way run_checks.sh's matrix_line reads it."""
    env = dict(os.environ, PYTHONIOENCODING="utf-8", PYTHONDONTWRITEBYTECODE="1")
    p = subprocess.run([sys.executable, "-B", script] + list(flags), capture_output=True, cwd=cwd, env=env)
    text = (p.stdout + p.stderr).decode("utf-8", "replace").replace("\r\n", "\n")
    return p.returncode, text


def save_base():
    """Write the "before" outputs again: sim_tycoon.py of KNOBS_BASE (git show) run with each row's flags. The file is
    put in a temp copy of tools/ beside a link-free copy of nothing else: --quiet rows need no other file; --gems and
    --check read src/ of THIS checkout, which no tools-only commit changes."""
    out = base_dir()
    if not out:
        print("no main checkout found (git): cannot save", file=sys.stderr)
        return 2
    os.makedirs(out, exist_ok=True)
    top = subprocess.run(["git", "-C", HERE, "rev-parse", "--show-toplevel"], capture_output=True).stdout.decode("utf-8").strip()
    rel = os.path.relpath(SCRIPT, top).replace(os.sep, "/")
    blob = subprocess.run(["git", "-C", HERE, "show", "%s:%s" % (KNOBS_BASE, rel)], capture_output=True)
    if blob.returncode != 0:
        print("git show %s:%s failed: %s" % (KNOBS_BASE, rel, blob.stderr.decode("utf-8", "replace")), file=sys.stderr)
        return 2
    old = os.path.join(HERE, "_sim_tycoon_%s.py" % KNOBS_BASE)  # in tools/, so HERE / ROOT (the catalog paths) hold
    with open(old, "wb") as fh:
        fh.write(blob.stdout)
    try:
        for name, flags in ROWS:
            code, text = run_sim(flags, script=old)
            with open(os.path.join(out, name + ".txt"), "w", encoding="utf-8", newline="\n") as fh:
                fh.write(text)
            print("saved %s (exit %d): %s" % (name, code, text.strip().split("\n")[-1][:100]))
    finally:
        os.remove(old)
    return 0


def read_saved(name):
    d = base_dir()
    path = os.path.join(d, name + ".txt") if d else None
    if not path or not os.path.isfile(path):
        return None
    with open(path, encoding="utf-8") as fh:
        return fh.read().replace("\r\n", "\n")


def pull(machine, n, pity, seed):
    """n seeded pulls on one machine through the sim's own roll(): (top-egg rate, longest dry streak, sure pulls)."""
    rng = random.Random(seed)
    state = {} if pity else None
    top = S.top_egg(machine)
    tops = sure = dry = longest = 0
    for _ in range(n):
        p = S.roll(rng, machine, "random", state)
        if p["r"] == top:
            tops += 1
            dry = 0
            sure += 1 if p.get("sure") else 0
        else:
            dry += 1
            longest = max(longest, dry)
    return tops / float(n), longest, sure


# the once-only rule of the Index broken on purpose (Index.test_a_set_paid_twice_...): a finished set pays again
PAYS_AGAIN = ("import os, sys; sys.path.insert(0, os.environ['SIM_TOOLS']); import sim_tycoon as S\n"
              "def again(self, ri, n):\n"
              "    self.seen[ri].add(n)\n"
              "    if len(self.seen[ri]) < S.INDEX_SET_SIZE[ri]:\n"
              "        return 0\n"
              "    self.claimed += 1\n"
              "    return S.INDEX_PRIZES[ri]\n"
              "S.IndexBook.discover = again\n"
              "S.simulate(seed=7, runs=1, max_minutes=60, grant=[(0, 30, 50 * 400)], index=0)\n")

QUICK = ["--quiet", "--mc", "3"]  # a command-line run of a couple of seconds (3 Monte Carlo players)
THIS_PLAYER = re.compile(r"this player: sure top eggs (\d+) / (\d+) / (\d+) / (\d+); Index sets claimed (\d+) \(([^)]*)\), "
                         r"perk x([\d.]+); Tokens: Index ([\d,]+), obby ([\d,]+), tasks ([\d,]+) over (\d+) day\(s\), "
                         r"double (\d+); they bought (\d+) Cloud spins \((\d+) left\)")


def this_player(text):
    """The timeline player's knob numbers in a print ("this player: ..."), or None when the print has no such line."""
    m = THIS_PLAYER.search(text)
    if not m:
        return None
    g = m.groups()
    num = lambda s: int(s.replace(",", ""))  # noqa: E731
    return dict(sure=[int(x) for x in g[0:4]], claimed=int(g[4]), sets=g[5], perk=float(g[6]), index=num(g[7]), obby=num(g[8]),
                tasks=num(g[9]), days=int(g[10]), double=int(g[11]), spins=int(g[12]), left=int(g[13]))


def as_printed(r):
    """The same numbers from a simulate() Result."""
    return dict(sure=[r.pity_sure[m] for m in MACHINES], claimed=r.index_claimed,
                sets=", ".join("%s at %d min" % (S.RARITIES[ri], m) for m, ri, _ in r.index_sets) or "none in the run",
                perk=round(S.index_perk(r.index_claimed), 2), index=int(r.index_tokens), obby=int(r.obby_tokens),
                tasks=int(r.task_tokens), days=len(r.task_days), double=int(round(r.double_tokens)), spins=r.knob_spins,
                left=int(round(r.wallet)))


MC_P1 = re.compile(r"^  1st prestige\s+p10\s+(\S+)\s+median\s+(\S+)\s+p90\s+(\S+)\s+\((\d+) players\)$", re.M)
MC_KNOBS = re.compile(r"wave-2 knobs by the first prestige \(median player\): Index sets claimed (\d+) \(most (\d+)\), knob Tokens (\d+) "
                      r"\(most (\d+)\), Cloud spins from them (\d+) \(most (\d+)\); after 3 runs: sets claimed (\d+) \(most (\d+)\), "
                      r"players with a sure top egg (\d+) of (\d+)")


def monte_carlo_printed(text):
    """The Monte Carlo players' first prestige (p10, median, p90, players) and their knob line, as a print gives them."""
    p1, knobs = MC_P1.search(text), MC_KNOBS.search(text)
    return (p1.groups() if p1 else None), (tuple(int(x) for x in knobs.groups()) if knobs else None)


def monte_carlo_of(n, **kw):
    """The same two from simulate() on the Monte Carlo players' seeds (1000 ..), 3 runs each, the way run_report counts."""
    rs = [S.simulate(seed=seed, runs=3, **kw) for seed in range(1000, 1000 + n)]
    p1 = [r.ms["run1"] for r in rs if "run1" in r.ms]
    at = [r.at_p1 for r in rs if r.at_p1]
    first = (S.fmt(S.pct(p1, .1)), S.fmt(S.pct(p1, .5)), S.fmt(S.pct(p1, .9)), str(len(p1)))
    if not at:
        return first, None
    col = lambda i: [a[i] for a in at]  # noqa: E731
    ends = [r.index_claimed for r in rs]
    return first, (int(S.pct(col(0), .5)), max(col(0)), int("%.0f" % S.pct(col(1), .5)), int("%.0f" % max(col(1))),
                   int(S.pct(col(2), .5)), max(col(2)), int(S.pct(ends, .5)), max(ends),
                   sum(1 for r in rs if sum(r.pity_sure.values())), n)


def settings(text):
    """The "wave-2 knobs: ..." line of a print (what the run was told), or None."""
    m = re.search(r"^  wave-2 knobs: (.*)$", text, re.M)
    return m.group(1) if m else None


def bands(text):
    """What a print's Targets block judges a row on (the bands and floors), without the medians it measured."""
    out = {}
    for key, pat in (("villa", r"Villa at (\S+) min"), ("first prestige floor", r"first Prestige after .*, floor (\d+)\)"),
                     ("first EVOLVE", r"first EVOLVE moment after (\S+) min"), ("prestige gems", r"prestige Gems <= (\d+) per hour")):
        m = re.search(pat, text)
        out[key] = m.group(1) if m else None
    return out


def longest_dry(pets, top):
    dry = longest = 0
    for p in pets:
        if p["r"] == top:
            dry = 0
        else:
            dry += 1
            longest = max(longest, dry)
    return longest


# ------------------------------------------------------------------------------------------------
# --cross-check: the page's rows once more through the knobs
# ------------------------------------------------------------------------------------------------
OBBY_LEAN = {"first": [15, 30, 55, 90, 150], "bronze": [5, 10, 20, 30, 50], "silver": [10, 20, 35, 60, 100], "gold": [15, 30, 55, 90, 150]}
OBBY_GEN = {"first": [50, 100, 175, 300, 500], "bronze": [20, 40, 70, 120, 200], "silver": [30, 60, 105, 180, 300], "gold": [50, 100, 175, 300, 500]}
PERK_HALF = {"INDEX_PERK": [0.005, 0.035]}  # the page's "+0.5% a set" rows (x1.015 with three sets, x1.035 at the cap)
PERK_TWO = {"INDEX_PERK": [0.02, 0.14]}  # the page's option C, +2% a set (x1.06 with three sets, x1.14 at the cap)
FREE = ["--daily", "--grant", "2000@3,200"]
# (block, the page's row, the knob flags, constants patched for this row only, what the row is). "approved" = the
# owner's pick for that item, or a row with no wave-2 number in it; the others are the options not taken, run with their
# own numbers patched in, so the page's whole picture is checked and not only the winner.
CROSS = [
    ("obby_sim", "plain", [], {}, "the plain player (reference)", True),
    ("obby_sim", "obby_plan", ["--obby-once"], {}, "I15 the approved prizes (option B), the page's new player", True),
    ("obby_sim", "obby_lean", ["--obby-once"], {"OBBY_PRIZES": OBBY_LEAN}, "I15 option A prizes (not taken)", False),
    ("obby_sim", "obby_gen", ["--obby-once"], {"OBBY_PRIZES": OBBY_GEN}, "I15 option C prizes (not taken)", False),
    ("tasks.sim", "tasks_lean", ["--tasks", "75"], {}, "I5 the approved option A as the page paid it: 75 a 30-minute day", True),
    ("tasks.sim", "tasks_plan", ["--tasks", "150"], {}, "I5 option B, 150 a day (not taken)", False),
    ("tasks.sim", "tasks_gen", ["--tasks", "300"], {}, "I5 option C, 300 a day (not taken)", False),
    ("tasks.sim", "tasks_reg_plan", ["--tasks", "150", "--day-minutes", "90"], {}, "I5 option B, a 90-minute day (not taken)", False),
    ("tasks.sim", "tasks_reg_gen", ["--tasks", "300", "--day-minutes", "90"], {}, "I5 option C, a 90-minute day (not taken)", False),
    ("index.sim", "cash103", ["--index", "3"], {}, "I14 the approved perk with three sets held (x1.03)", True),
    ("index.sim", "cash107", ["--index", "7"], {}, "I14 the approved perk at its cap (x1.07)", True),
    ("index.sim", "cash200", ["--cash-mult", "2"], {}, "the Cash x2 pass alone (reference)", True),
    ("index.sim", "cash214", ["--cash-mult", "2", "--index", "7"], {}, "I14 the cap on the pass (x2.14)", True),
    ("index.sim", "cash1035", ["--index", "7"], PERK_HALF, "I14 a +0.5% perk at its cap (x1.035; not taken)", False),
    ("index.sim", "cash114", ["--index", "7"], PERK_TWO, "I14 option C at its cap (x1.14; not taken)", False),
    ("index.sim", "cash228", ["--cash-mult", "2", "--index", "7"], PERK_TWO, "I14 option C on the pass (x2.28; not taken)", False),
    ("combined_sim", "free_now", FREE, {}, "the free player today (reference)", True),
    ("combined_sim", "free_lean", FREE + ["--index", "3", "--obby-once", "--tasks", "75"], dict(PERK_HALF, OBBY_PRIZES=OBBY_LEAN),
     "the free player, everything lean (perk x1.015, obby A, tasks A)", False),
    ("combined_sim", "free_plan", FREE + ["--index", "3", "--obby-once", "--tasks", "150"], {},
     "the free player, the plan's old defaults (perk x1.03, obby B, tasks B)", False),
    ("combined_sim", "free_gen", FREE + ["--index", "3", "--obby-once", "--tasks", "300"], dict(PERK_TWO, OBBY_PRIZES=OBBY_GEN),
     "the free player, everything generous (perk x1.06, obby C, tasks C)", False),
    ("combined_sim", "all_plan", ["--index", "3", "--obby-once", "--tasks", "150"], {},
     "the plain player, the plan's old defaults (perk x1.03, obby B, tasks B)", False),
    ("combined_sim", "all_gen", ["--index", "3", "--obby-once", "--tasks", "300"], dict(PERK_TWO, OBBY_PRIZES=OBBY_GEN),
     "the plain player, everything generous (perk x1.06, obby C, tasks C)", False),
]
PATCHED_RUN = ("import json, os, sys; sys.path.insert(0, os.environ['SIM_TOOLS']); import sim_tycoon as S\n"
               "for k, v in json.loads(os.environ['SIM_PATCH']).items(): setattr(S, k, v)\n"
               "sys.argv = ['sim_tycoon.py'] + json.loads(os.environ['SIM_FLAGS']); sys.exit(S.main())")


def run_patched(flags, patch):
    """One sim run in its own process with some module constants replaced first (an option the owner did not take)."""
    env = dict(os.environ, PYTHONIOENCODING="utf-8", PYTHONDONTWRITEBYTECODE="1", SIM_TOOLS=HERE,
               SIM_PATCH=json.dumps(patch), SIM_FLAGS=json.dumps(list(flags)))
    p = subprocess.run([sys.executable, "-B", "-c", PATCHED_RUN], capture_output=True, cwd=ROOT, env=env)
    return p.returncode, (p.stdout + p.stderr).decode("utf-8", "replace").replace("\r\n", "\n")


def read_row(text):
    """The numbers the page kept of a run (run_tycoon_series.py's patterns)."""
    m = re.search(r"Villa at .* \(median ([\d.]+)\)", text)
    villa = float(m.group(1)) if m else None
    m = re.search(r"first Prestige after .* \(median (\d+) min, floor (\d+)\)", text)
    p1, floor = (float(m.group(1)), float(m.group(2))) if m else (None, None)
    lines = text.strip().split("\n")
    return dict(villa=villa, p1=p1, floor=floor, missed=re.findall(r"\[MISSED\] (.*)", text), verdict=lines[-1] if lines else "")


def target_of(line):
    """A MISSED line without its numbers: which target it is."""
    return re.sub(r"\d[\d.,:]*", "#", line)


def cross_check(json_path=None):
    hc = held_calls_dir()
    numbers = os.path.join(hc, "pitch2", "numbers") if hc else None
    if not numbers or not os.path.isfile(os.path.join(numbers, "model.json")):
        print("no pitch2/numbers/model.json under %s" % hc, file=sys.stderr)
        return 2
    with open(os.path.join(numbers, "model.json"), encoding="utf-8") as fh:
        model = json.load(fh)
    with open(os.path.join(numbers, "tycoon_series.json"), encoding="utf-8") as fh:
        series = json.load(fh)
    blocks = {"obby_sim": model["obby_sim"], "tasks.sim": model["tasks"]["sim"], "index.sim": model["index"]["sim"],
              "combined_sim": model["combined_sim"]}
    named = set((b, r) for b, r, _, _, _, _ in CROSS)
    left_out = sorted("%s/%s" % (b, r) for b, rows in blocks.items() for r in rows
                      if (b, r) not in named and r != "plain")  # "plain" stands in all four blocks: run once
    print("cross-check: the numbers page's sim rows (pitch2/numbers/model.json) once more through the knobs of sim_tycoon.py")
    print("  agree = Villa and first prestige within 2 minutes AND the same verdict lines; one run at a time\n")
    out, bad = [], 0
    for block, name, flags, patch, what, approved in CROSS:
        page = blocks[block][name]
        code, text = run_patched(["--quiet"] + flags, patch)
        got = read_row(text)
        why = []
        if got["villa"] is None or abs(got["villa"] - page["villa"]) > 2:
            why.append("Villa %s against %s" % (got["villa"], page["villa"]))
        if got["p1"] is None or abs(got["p1"] - page["p1"]) > 2:
            why.append("first prestige %s against %s" % (got["p1"], page["p1"]))
        if got["verdict"] != page["verdict"] or sorted(map(target_of, got["missed"])) != sorted(map(target_of, page["missed"])):
            why.append("verdict lines differ")
        bad += 1 if why else 0
        row = dict(block=block, row=name, what=what, approved=approved, page_flags=series.get(name, {}).get("args"),
                   knob_flags=" ".join(flags), patch=patch, page=dict(villa=page["villa"], p1=page["p1"], verdict=page["verdict"],
                                                                     missed=page["missed"]),
                   knobs=got, agree=not why, why=why)
        out.append(row)
        print("%-9s %-13s %s%s" % ("AGREE" if not why else "DISAGREE", name, what, "" if approved else "  [an option not taken]"))
        print("    page : Villa %5.1f  first prestige %3.0f  %s   (flags: %s)" % (page["villa"], page["p1"], page["verdict"], row["page_flags"] or "none"))
        for line in page["missed"]:
            print("           [MISSED] %s" % line)
        print("    knobs: Villa %5s  first prestige %3s  %s   (flags: %s%s)" % (
            got["villa"], "%.0f" % got["p1"] if got["p1"] is not None else None, got["verdict"], " ".join(flags) or "none",
            "; patched " + ", ".join(sorted(patch)) if patch else ""))
        for line in got["missed"]:
            print("           [MISSED] %s" % line)
        if why:
            print("    -> %s" % "; ".join(why))
    # the luck meter: the page measured it by its own Monte Carlo (model.json luck.options); the knob's pulls beside it
    print("\nI13, the luck meter (the page's Monte Carlo against 200,000 pulls through the knob; agree = within 0.1 point):")
    luck = []
    for i, m in enumerate(MACHINES):
        n = PITY_AT[m]
        page = next((o[m] for o in model["luck"]["options"].values() if o[m]["pity"] == n), None)
        rate, longest, sure = pull(m, PULLS, True, PULL_SEED + i)
        ok = page is not None and abs(rate - page["rate"]) * 100 <= 0.1 and longest <= page["cap"]
        bad += 0 if ok else 1
        luck.append(dict(machine=m, pity=n, page_rate=page and page["rate"], page_rate_mc=page and page["rate_mc"],
                         page_longest=page and page["longest_mc"], knob_rate=rate, knob_longest=longest, agree=ok))
        print("%-9s %-9s count %3d: page %.3f%% by the formula, %.3f%% measured, longest dry run %s; knob %.3f%%, longest %d" % (
            "AGREE" if ok else "DISAGREE", m, n, (page["rate"] if page else float("nan")) * 100,
            (page["rate_mc"] if page else float("nan")) * 100, page["longest_mc"] if page else None, rate * 100, longest))
    agree = sum(1 for r in out if r["agree"])
    print("\n%d of %d sim rows agree (%d of the %d rows with the approved numbers); the luck meter: %d of 4" % (
        agree, len(out), sum(1 for r in out if r["agree"] and r["approved"]), sum(1 for r in out if r["approved"]),
        sum(1 for r in luck if r["agree"])))
    if left_out:
        print("page rows not run: %s" % ", ".join(left_out))
    if json_path:
        with open(json_path, "w", encoding="utf-8", newline="\n") as fh:
            json.dump(dict(base=KNOBS_BASE, rows=out, luck=luck, left_out=left_out), fh, indent=1)
    print("CROSS-CHECK %s" % ("AGREES" if not bad else "DISAGREES in %d place(s): both results go to the owner (PLAN 2.6)" % bad))
    return 0 if not bad else 1


class OffByDefault(unittest.TestCase):
    def test_module_defaults(self):
        self.assertIs(S.PITY, False)
        self.assertIsNone(S.INDEX)
        self.assertIsNone(S.OBBY_ONCE)
        self.assertIsNone(S.TASKS)
        self.assertEqual(S.DOUBLE_HOURS, 0)
        self.assertEqual(S.BATTLE_TOKENS, 0)

    def test_a_plain_run_carries_no_knob_token(self):
        r = S.simulate(seed=3, runs=1)
        self.assertEqual((r.index_tokens, r.obby_tokens, r.task_tokens, r.double_tokens, r.knob_spins), (0, 0, 0, 0, 0))
        self.assertEqual(sum(r.pity_sure.values()), 0)

    def test_help_names_every_knob(self):
        code, text = run_sim(["--help"])
        self.assertEqual(code, 0)
        for flag in ("--pity", "--index", "--obby-once", "--tasks", "--double", "--battle-tokens", "--day-minutes"):
            self.assertIn(flag, text)


class Pity(unittest.TestCase):
    def test_the_approved_counts_and_top_eggs(self):
        self.assertEqual(S.PITY_AT, PITY_AT)
        for m in MACHINES:
            self.assertEqual(S.RARITIES[S.top_egg(m)], TOP_EGG[m])
            odds = getattr(S, "ODDS_" + m)
            self.assertAlmostEqual(odds[S.top_egg(m)] / float(sum(odds)), TOP_P[m], places=12)

    def test_rate_is_the_hard_pity_formula_and_no_streak_reaches_the_count(self):
        for i, m in enumerate(MACHINES):
            p, n = TOP_P[m], PITY_AT[m]
            want = p / (1 - (1 - p) ** n)
            self.assertEqual(round(want * 100, 2), PITY_RATE_PCT[m], m)  # 2.31 / 5.74 / 3.84 / 2.56
            rate, longest, sure = pull(m, PULLS, True, PULL_SEED + i)
            print("  pity %-9s N=%3d: top egg %.3f%% over %d pulls (formula %.3f%%, today %.0f%%), longest dry streak %d, sure pulls %d"
                  % (m, n, rate * 100, PULLS, want * 100, p * 100, longest, sure))
            self.assertLessEqual(abs(rate - want) * 100, 0.1, "%s: %.3f%% against %.3f%%" % (m, rate * 100, want * 100))
            self.assertLessEqual(longest, n - 1, "%s: a dry streak of %d reached the count %d" % (m, longest, n))
            self.assertGreater(sure, 0, m)

    def test_control_without_the_knob(self):
        for i, m in enumerate(MACHINES):
            p, n = TOP_P[m], PITY_AT[m]
            rate, longest, sure = pull(m, PULLS, False, PULL_SEED + i)
            self.assertLessEqual(abs(rate - p) * 100, 0.1, m)
            self.assertGreaterEqual(longest, n, "%s: without the knob a streak must reach %d (got %d)" % (m, n, longest))
            self.assertEqual(sure, 0, m)

    def test_a_natural_top_egg_starts_the_count_again(self):
        state = {"Storm": 12}

        class Fixed(object):  # the next pull is a natural Legendary (the top 5 of 100)
            def random(self):
                return 0.999

            def randrange(self, n):
                return 0
        p = S.roll(Fixed(), "Storm", "random", state)
        self.assertEqual(S.RARITIES[p["r"]], "Legendary")
        self.assertFalse(p.get("sure"))
        self.assertEqual(state["Storm"], 0)

    def test_spin_n_is_the_sure_one(self):
        class Dry(object):  # every natural pull is the machine's first row, never the top egg
            def random(self):
                return 0.0

            def randrange(self, n):
                return 0
        for m in MACHINES:
            state = {}
            got = [S.roll(Dry(), m, "random", state) for _ in range(2 * PITY_AT[m])]
            tops = [i + 1 for i, p in enumerate(got) if p["r"] == S.top_egg(m)]
            self.assertEqual(tops, [PITY_AT[m], 2 * PITY_AT[m]], m)  # spin N and spin 2N, nothing between
            self.assertTrue(all(got[i - 1].get("sure") for i in tops), m)

    def test_in_the_simulation(self):
        top = S.top_egg("Cloud")
        reached = 0
        for seed in range(1, 6):  # 1,000 Cloud spins at minute 5 (a grant's Tokens are Cloud spins); ROLLS is Cloud until 55
            kw = dict(seed=seed, runs=1, max_minutes=40, grant=[(0, 5, 50 * 1000)])
            off = S.simulate(**kw)
            on = S.simulate(pity=True, **kw)
            reached += 1 if longest_dry(off.pets, top) >= PITY_AT["Cloud"] else 0
            self.assertLessEqual(longest_dry(on.pets, top), PITY_AT["Cloud"] - 1, seed)
            self.assertGreater(on.pity_sure["Cloud"], 0, seed)
            self.assertEqual(sum(off.pity_sure.values()), 0, seed)
        self.assertGreater(reached, 0, "the control never met a dry streak of 100: the check proves nothing")


class Index(unittest.TestCase):
    def test_the_approved_numbers(self):
        self.assertEqual(S.INDEX_PRIZES, INDEX_PRIZES)
        self.assertEqual(sum(S.INDEX_PRIZES), INDEX_TOTAL)
        self.assertEqual(S.INDEX_PERK, [0.01, 0.07])

    def test_every_set_pays_54810_each_once(self):
        book = S.IndexBook()
        total = 0
        for ri, size in enumerate(S.INDEX_SET_SIZE):
            for n in range(size):
                got = book.discover(ri, n)
                self.assertEqual(got, INDEX_PRIZES[ri] if n == size - 1 else 0, (ri, n))
                total += got
        self.assertEqual(total, INDEX_TOTAL)
        self.assertEqual(book.claimed, 7)
        for ri, size in enumerate(S.INDEX_SET_SIZE):  # every pet once more: nothing is paid twice
            for n in range(size):
                self.assertEqual(book.discover(ri, n), 0, (ri, n))
        self.assertEqual(book.claimed, 7)

    def test_sets_held_from_the_start_are_not_paid_again(self):
        book = S.IndexBook(3)  # Common, Uncommon, Rare claimed before minute 0 (I14: "not topped up")
        self.assertEqual(book.claimed, 3)
        paid = sum(book.discover(ri, n) for ri, size in enumerate(S.INDEX_SET_SIZE) for n in range(size))
        self.assertEqual(paid, sum(INDEX_PRIZES[3:]))

    def test_the_perk(self):
        want = {0: 1.0, 1: 1.01, 3: 1.03, 7: 1.07, 8: 1.07, 99: 1.07}
        for sets, factor in want.items():
            self.assertEqual(S.index_perk(sets), factor, sets)
        self.assertEqual(max(S.index_perk(n) for n in range(0, 200)), 1.07)  # never over the cap
        self.assertEqual(S.IndexBook(3).perk(), 1.03)

    def test_the_perk_pays_like_the_same_cash_multiplier(self):
        """--index 3 with no further set = --cash-mult 1.03, purchase for purchase; --index 7 = --cash-mult 1.07."""
        compared = 0
        for seed in range(1000, 1006):
            for sets, mult in ((3, 1.03), (7, 1.07)):
                a = S.simulate(seed=seed, runs=1, index=sets)
                if a.index_sets:  # a fourth set finished on the way: its prize spins make it another run
                    continue
                b = S.simulate(seed=seed, runs=1, cash_mult=mult)
                self.assertEqual(a.ms, b.ms, (seed, sets))
                self.assertEqual(a.gaps, b.gaps, (seed, sets))
                self.assertEqual(a.index_claimed, sets)
                compared += 1
        self.assertGreaterEqual(compared, 6)
        # review round 2: the game's Cash multiplier also pays on the Ring Cash and the Dungeon Cash, so the perk does too
        for seed in (1001, 1002, 1003):
            for sets, mult in ((3, 1.03), (7, 1.07)):
                kw = dict(seed=seed, runs=1, ring=0.25, dungeon=0.1)
                a = S.simulate(index=sets, **kw)
                if a.index_sets:
                    continue
                b = S.simulate(cash_mult=mult, **kw)
                self.assertGreater(a.dungeon_runs, 0, (seed, sets))
                self.assertEqual(a.ms, b.ms, (seed, sets, "ring 0.25, dungeon 0.1"))
                self.assertEqual(a.gaps, b.gaps, (seed, sets, "ring 0.25, dungeon 0.1"))
                compared += 1
        self.assertGreaterEqual(compared, 12)

    def test_junk_sets_never_pass_the_cap(self):
        a = S.simulate(seed=1001, runs=1, index=99)
        b = S.simulate(seed=1001, runs=1, cash_mult=1.07)
        self.assertEqual(a.ms, b.ms)

    def test_the_perk_multiplies_with_the_pass(self):
        """I14 "multiplying with the Cash x2 pass (x2.14)": --cash-mult 2 --index 7 pays purchase for purchase like
        --cash-mult 2.14, and not like the perk added to the pass (x2.07)."""
        for seed in (1001, 1002, 1003):
            a = S.simulate(seed=seed, runs=1, cash_mult=2, index=7)
            times = S.simulate(seed=seed, runs=1, cash_mult=2.14)
            plus = S.simulate(seed=seed, runs=1, cash_mult=2.07)
            self.assertEqual(a.ms, times.ms, seed)
            self.assertEqual(a.gaps, times.gaps, seed)
            self.assertNotEqual(a.ms, plus.ms, seed)

    def test_a_set_claimed_on_the_way_raises_the_factor_from_the_next_scoop(self):
        """I14, a set claimed during the run (the row to watch's case; "the scoop before a claim pays x1.02, the next
        one x1.03"): the Cash factor a scoop pays is the pass alone until the first claim, then the pass x
        index_perk(the sets claimed so far), from the first scoop after each claim. Seed 7, no set held, the x2 pass,
        400 Cloud spins at minute 30 (several sets complete there). Result.cash_factor = (second, factor) at each scoop
        whose factor changed."""
        res = S.simulate(seed=7, runs=1, max_minutes=240, cash_mult=2, grant=[(0, 30, 50 * 400)], index=0)
        claimed = []  # (minute, sets claimed by the end of that minute)
        for m, _, _ in res.index_sets:
            n = (claimed[-1][1] if claimed else 0) + 1
            if claimed and claimed[-1][0] == m:
                claimed[-1] = (m, n)
            else:
                claimed.append((m, n))
        self.assertTrue(claimed and claimed[0][0] == 30 and claimed[0][1] >= 3, claimed)
        self.assertEqual([f for _, f in res.cash_factor], [2.0] + [2 * S.index_perk(n) for _, n in claimed])
        for (t, _), (m, _) in zip(res.cash_factor[1:], claimed):
            self.assertTrue(m * 60 < t <= m * 60 + 60 + S.SCOOP_EVERY, (t, m))  # the first scoop after the claim

    def test_a_set_claimed_on_the_way_changes_the_run_from_its_minute_on(self):
        """The same run with a perk worth nothing (INDEX_PERK [0, 0]) claims the same sets, buys the same pads up to
        the first claim, and prestiges later (the review's reading: 4487 s against 4567 s)."""
        kw = dict(seed=7, runs=1, max_minutes=240, grant=[(0, 30, 50 * 400)], index=0)
        res = S.simulate(**kw)
        saved = S.INDEX_PERK
        S.INDEX_PERK = [0.0, 0.0]
        try:
            flat = S.simulate(**kw)
        finally:
            S.INDEX_PERK = saved
        self.assertEqual(res.index_sets, flat.index_sets)
        first = res.index_sets[0][0] * 60
        self.assertEqual([g for g in res.gaps if g[1] < first], [g for g in flat.gaps if g[1] < first])
        self.assertLess(res.ms["P1"], flat.ms["P1"])

    def test_a_set_paid_twice_stops_the_run_instead_of_hanging(self):
        """If the once-only rule broke, the prize spins would feed each other without end and eat the PC's memory. The
        sim must stop with an error instead. The fault is put in a child process, stopped after 15 s at most."""
        env = dict(os.environ, PYTHONIOENCODING="utf-8", PYTHONDONTWRITEBYTECODE="1", SIM_TOOLS=HERE)
        try:
            p = subprocess.run([sys.executable, "-B", "-c", PAYS_AGAIN], capture_output=True, cwd=ROOT, env=env, timeout=15)
        except subprocess.TimeoutExpired:
            self.fail("a set paid twice: the prize spins ran 15 s without end (the child was stopped)")
        err = p.stderr.decode("utf-8", "replace")
        self.assertNotEqual(p.returncode, 0, err)
        self.assertIn("a set was paid twice", err)

    def test_each_prize_once_at_the_minute_its_set_completes(self):
        """400 Cloud spins at minute 30: the sets that complete are claimed at the minute of the roll that completed
        them (worked out again here from the pets), each once, for the approved prize."""
        res = S.simulate(seed=7, runs=1, max_minutes=60, grant=[(0, 30, 50 * 400)], index=0)
        seen = {}
        done = {}
        for p in res.pets:
            got = seen.setdefault(p["r"], set())
            got.add(p["n"])
            if p["r"] not in done and len(got) == S.INDEX_SET_SIZE[p["r"]]:
                done[p["r"]] = p["m"]
        self.assertGreaterEqual(len(done), 3, done)  # Common, Uncommon and Rare at least
        self.assertEqual(sorted((m, ri, INDEX_PRIZES[ri]) for ri, m in done.items()), sorted(res.index_sets))
        self.assertEqual(len(set(ri for _, ri, _ in res.index_sets)), len(res.index_sets))
        self.assertEqual(res.index_tokens, sum(INDEX_PRIZES[ri] for ri in done))
        self.assertEqual(res.index_claimed, len(done))

    def test_set_sizes_are_the_catalogs(self):
        code, text = run_sim(["--check"])  # --check compares INDEX_SET_SIZE with PetCatalog.IndexGroups()
        self.assertEqual(code, 0, text)
        self.assertEqual(len(S.INDEX_SET_SIZE), 7)


class ObbyOnce(unittest.TestCase):
    def test_the_approved_prizes(self):
        self.assertEqual(S.OBBY_LEVELS, OBBY_LEVELS)
        self.assertEqual({k: list(v) for k, v in S.OBBY_PRIZES.items()}, OBBY_PRIZES)
        self.assertEqual(sum(sum(v) for v in S.OBBY_PRIZES.values()), OBBY_TOTAL)

    def test_every_flag_pays_1695_and_a_second_clear_nothing(self):
        every = [(5 + 3 * li, lvl, flag) for li, lvl in enumerate(OBBY_LEVELS) for flag in OBBY_FLAGS]
        once = S.simulate(seed=3, runs=1, max_minutes=60, obby=every)
        self.assertEqual(once.obby_tokens, OBBY_TOTAL)
        self.assertEqual(len(once.obby_paid), 20)
        for li, lvl in enumerate(OBBY_LEVELS):
            self.assertEqual(sum(t for _, l, _, t in once.obby_paid if l == lvl), OBBY_PER_LEVEL[li], lvl)
        again = every + [(m + 20, lvl, flag) for m, lvl, flag in every] + every
        twice = S.simulate(seed=3, runs=1, max_minutes=60, obby=again)
        self.assertEqual(twice.obby_tokens, OBBY_TOTAL)
        self.assertEqual(twice.obby_paid, once.obby_paid)

    def test_the_new_players_schedule(self):
        """The page's typical player (pitch2 run_tycoon_series.py "obby_plan"): 35 at minute 10, 85 at 40, 155 at 90."""
        res = S.simulate(seed=3, runs=1, max_minutes=100, obby=S.OBBY_NEW_PLAYER)
        by_minute = {}
        for m, _, _, t in res.obby_paid:
            by_minute[m] = by_minute.get(m, 0) + t
        self.assertEqual(by_minute, {10: 35, 40: 85, 90: 155})
        self.assertEqual(res.obby_tokens, 275)

    def test_a_flag_is_paid_at_its_minute_not_before(self):
        res = S.simulate(seed=3, runs=1, max_minutes=30, obby=S.OBBY_NEW_PLAYER)
        self.assertEqual(res.obby_tokens, 35)


class Tasks(unittest.TestCase):
    def test_the_approved_prizes(self):
        self.assertEqual(S.TASK_PRIZES, TASK_PRIZES)
        self.assertEqual(S.TASKS_A_DAY, 3)
        self.assertEqual(S.WEEKLY_GEMS, WEEKLY_GEMS)
        sums = sorted(sum(c) for c in itertools.combinations(TASK_PRIZES, 3))
        self.assertEqual((sums[0], sums[-1], sum(sums) / 10.0), (65, 80, 72.0))

    def test_a_day_pays_three_tasks_65_to_80_never_a_fourth(self):
        days = []
        for seed in range(1, 41):
            res = S.simulate(seed=seed, runs=2, tasks="approved")
            want_days = len([d for d in range(10 ** 4) if ((d + 1) * 30 - S.TASKS_CLAIM_BEFORE_END_MIN) * 60 <= res.total_t])
            self.assertEqual([d for d, _, _ in res.task_days], list(range(len(res.task_days))), seed)  # each day once
            self.assertIn(len(res.task_days), (want_days, want_days - 1), seed)
            for day, ids, tokens in res.task_days:
                self.assertEqual(len(ids), 3, (seed, day))
                self.assertEqual(len(set(ids)), 3, (seed, day))
                self.assertTrue(all(0 <= i < 5 for i in ids), (seed, day))
                self.assertEqual(tokens, sum(TASK_PRIZES[i] for i in ids), (seed, day))
                self.assertTrue(65 <= tokens <= 80, (seed, day, tokens))
            self.assertEqual(res.task_tokens, sum(t for _, _, t in res.task_days), seed)
            days += [t for _, _, t in res.task_days]
        self.assertGreater(len(days), 200)
        self.assertEqual(sorted(set(days)), [65, 70, 75, 80])
        mean = sum(days) / float(len(days))
        print("  tasks: %d sim days, %s tokens a day, %.1f on average (72 expected)" % (len(days), sorted(set(days)), mean))
        self.assertLessEqual(abs(mean - 72), 1.5)

    def test_a_flat_number_a_day(self):
        res = S.simulate(seed=3, runs=1, tasks=75)
        self.assertGreater(len(res.task_days), 2)
        self.assertEqual(set((ids, t) for _, ids, t in res.task_days), {((), 75)})

    def test_the_day_length(self):
        res = S.simulate(seed=3, runs=3, max_minutes=180, tasks=150, day_minutes=90)
        self.assertEqual([(d, t) for d, _, t in res.task_days], [(0, 150), (1, 150)])  # claimed at minutes 85 and 175

    def test_the_weekly_adds_5_gems_a_week(self):
        rt, cat, pc, config, battle = catalogs()
        for minutes in (30, 90):
            rows0, _ = S.gem_income(config, battle, minutes)
            rows1, _ = S.gem_income(config, battle, minutes, weekly_gems=S.WEEKLY_GEMS)
            self.assertEqual(len(rows1), len(rows0) + 1)
            self.assertAlmostEqual((sum(r[1] for r in rows1) - sum(r[1] for r in rows0)) * 7, WEEKLY_GEMS, places=9)

    def test_gems_with_the_knob(self):
        rt, cat, pc, config, battle = catalogs()
        want = [(str(minutes), "%.1f" % (sum(r[1] for r in S.gem_income(config, battle, minutes)[0]) + WEEKLY_GEMS / 7.0))
                for minutes in (30, 90)]  # 8.3 and 27.4 gems a day today, + 5 / 7
        code, text = run_sim(["--gems", "--tasks"])
        self.assertEqual(code, 0, text)
        self.assertIn("5 gems every 7 days", text)
        got = re.findall(r"player who never prestiges \((\d+) min a day\): ([\d.]+) gems a day", text)
        self.assertEqual(got, want)
        print("  gems: a 30 / 90 minute player gets %s / %s free gems a day with the weekly task" % (got[0][1], got[1][1]))


class Double(unittest.TestCase):
    CASES = [(0.125, 135, 30), (0.5, 135, 30), (0.375, 516, 90), (1.5, 516, 90)]  # a quarter and all of a 30 / 90 minute day

    def test_h_times_r_a_sim_day(self):
        for hours, rate, day in self.CASES:
            res = S.simulate(seed=3, runs=2, double=hours, battle_tokens=rate, day_minutes=day)
            full = res.double_days[:-1]  # the last day may have been cut by the end of the run
            self.assertGreaterEqual(len(full), 2, (hours, rate, day))
            for d, tokens in enumerate(full):
                self.assertAlmostEqual(tokens, hours * rate, places=9, msg=str((hours, rate, day, d)))
            self.assertAlmostEqual(res.double_tokens, sum(res.double_days), places=6)
            print("  double: %.3f h x %d tokens an hour, a %d-minute day: %s tokens a day over %d full days (H x R = %s)"
                  % (hours, rate, day, sorted(set(round(t, 9) for t in full)), len(full), hours * rate))

    def test_nothing_with_either_at_zero(self):
        plain = S.simulate(seed=3, runs=1)
        for hours, rate in ((0.5, 0), (0, 135), (0, 0)):
            res = S.simulate(seed=3, runs=1, double=hours, battle_tokens=rate)
            self.assertEqual(res.double_tokens, 0, (hours, rate))
            self.assertEqual(res.knob_spins, 0, (hours, rate))
            self.assertEqual(res.ms, plain.ms, (hours, rate))

    def test_more_hours_than_the_day_is_refused(self):
        code, text = run_sim(["--quiet", "--double", "1", "--battle-tokens", "135"])  # a 30-minute day holds 0.5 h
        self.assertEqual(code, 2, text)
        self.assertIn("longer than the play day", text)  # the knob's own refusal, not argparse's "unrecognized"


class Wallet(unittest.TestCase):
    def test_every_knob_token_is_a_cloud_spin_or_still_in_the_wallet(self):
        for seed in (3, 1001, 1002):
            res = S.simulate(seed=seed, runs=2, pity=True, index=0, obby=S.OBBY_NEW_PLAYER, tasks="approved",
                             double=0.125, battle_tokens=135)
            earned = res.index_tokens + res.obby_tokens + res.task_tokens + res.double_tokens
            self.assertAlmostEqual(earned, res.knob_spins * S.KNOB_SPIN_TOKENS + res.wallet, places=6)
            self.assertTrue(0 <= res.wallet < S.KNOB_SPIN_TOKENS - 1e-6, res.wallet)  # a full spin's Tokens never wait
            self.assertGreater(res.knob_spins, 0)

    def test_a_days_doubled_tokens_buy_their_spin_at_the_minute_they_are_in(self):
        """Review round 2 (major): the wallet rounded each minute's Tokens to 9 decimals, so at 200 battle Tokens an hour
        (3.333... a minute) a day's 50 summed to 49.999999995 and the spin waited for the next day's first Token, 16
        minutes later. 0.25 h of a 30-minute day at 200 an hour is 50 Tokens in minutes 0-14 of each day: one spin a
        full day, bought at minute 14 of the day, purchase for purchase like a grant of 50 Tokens at that minute."""
        res = S.simulate(seed=3, runs=1, double=0.25, battle_tokens=200)
        full = sum(1 for tokens in res.double_days if abs(tokens - 50) < 1e-9)
        self.assertGreaterEqual(full, 5, res.double_days)
        self.assertEqual(res.knob_spins, full, "spins %d for %d full days, wallet %r" % (res.knob_spins, full, res.wallet))
        self.assertLess(res.wallet, 1e-6)
        grant = S.simulate(seed=3, runs=1, grant=[(0, 30 * d + 14, 50) for d in range(30)])
        self.assertEqual(res.ms, grant.ms)
        self.assertEqual(res.gaps, grant.gaps)
        self.assertEqual(res.pets, grant.pets)

    def test_every_50_tokens_buy_a_spin_at_any_rate(self):
        """Every 50 knob Tokens are a Cloud spin, at any --battle-tokens rate (a stated input; owner question 5 asks
        whether 135 is right), the approved 135 / 516 and rates whose minutes are not whole numbers alike. The exact
        Tokens are worked out again here in fractions from the seconds of each day's window (rate x seconds / 3600)."""
        for hours, rate, day in ((0.25, 200, 30), (0.125, 200, 30), (0.5, 100, 30), (0.25, 500, 30), (0.125, 135, 30),
                                 (0.5, 135, 30), (0.375, 516, 90), (1.5, 516, 90),
                                 (0.2, 250, 30)):  # gate 3: a plain float wallet ends this one a spin short (6 for 7)
            res = S.simulate(seed=3, runs=2, double=hours, battle_tokens=rate, day_minutes=day)
            seconds = [int(round(tokens * 3600 / rate)) for tokens in res.double_days]
            exact = sum(Fraction(rate) * s / 3600 for s in seconds)
            spins = int(exact // S.KNOB_SPIN_TOKENS)
            case = (hours, rate, day, "exact %s, spins %d, wallet %r" % (float(exact), res.knob_spins, res.wallet))
            self.assertGreater(spins, 0, case)
            self.assertEqual(res.knob_spins, spins, case)
            self.assertAlmostEqual(res.wallet, float(exact - spins * S.KNOB_SPIN_TOKENS), places=6, msg=str(case))
            self.assertTrue(0 <= res.wallet < S.KNOB_SPIN_TOKENS - 1e-6, case)

    @staticmethod
    def spin_minutes(hours, rate, day, minutes):
        """The play minutes at which the doubled Tokens of `--double hours --battle-tokens rate` fill a Cloud spin, worked
        out here in fractions and without the sim: each play day's first `hours` are inside a window, a minute's share is
        rate x its seconds met / 3600, and a spin is bought in the minute its 50th Token is in (a minute may hold two)."""
        met_s = int(round(Fraction(str(hours)) * 3600))
        bank, out = Fraction(0), []
        for m in range(minutes):
            into = m % day
            bank += Fraction(str(rate)) * (min(met_s, into * 60 + 60) - min(met_s, into * 60)) / 3600
            while bank >= 50:
                bank -= 50
                out.append(m)
        return out

    def test_each_spin_is_bought_in_the_minute_its_50th_token_is_in(self):
        """Gate 3 (minor): the count of spins at the end does not see a plain float wallet (float sums, no rounding): at
        many rates it ends with the same count and only buys a spin late. So the run is compared purchase for purchase
        and pet for pet (a pet carries the minute of its spin) with the same run fed by grants of 50 Tokens at the exact
        minutes, worked out in spin_minutes() without the sim. Rates whose minute shares are not whole numbers: 250 an
        hour for 0.2 h (4.1666... a minute: the exact spins are at minutes 11, 41, 71, ...; a float wallet holds
        49.99999999999995 after minute 11 and buys them at 30, 60, 90, ... and one fewer), 100 for the whole day
        (1.6666...: exact 29, 59, 89, ...; a float wallet 30, 60, 90, ..., the same count, so only the minutes tell),
        200 for 0.125 h (25 a day, a spin every second day), the approved 135 and the mid player's 516 on a 90-minute
        day."""
        for hours, rate, day in ((0.2, 250, 30), (0.5, 100, 30), (0.125, 200, 30), (0.5, 135, 30), (0.375, 516, 90)):
            res = S.simulate(seed=3, runs=1, double=hours, battle_tokens=rate, day_minutes=day)
            last = res.total_t // 60  # the run's last second is in this minute or the one before
            minutes = self.spin_minutes(hours, rate, day, last + 2 * day)
            case = "--double %s --battle-tokens %s, a %d-minute day" % (hours, rate, day)
            self.assertGreaterEqual(len([m for m in minutes if m < last]), 2, case)  # the compare is not an empty one
            grant = S.simulate(seed=3, runs=1, grant=[(0, m, 50) for m in minutes], day_minutes=day)
            self.assertEqual([p["m"] for p in res.pets], [p["m"] for p in grant.pets], case)  # the minute of every spin
            self.assertEqual(res.pets, grant.pets, case)
            self.assertEqual(res.ms, grant.ms, case)
            self.assertEqual(res.gaps, grant.gaps, case)
            self.assertEqual(res.knob_spins, len([m for m in minutes if m * 60 < res.total_t]), case)
            print("  wallet: %s: %d Cloud spins at the exact minutes %s, the run purchase for purchase the grants'"
                  % (case, res.knob_spins, [m for m in minutes if m * 60 < res.total_t]))

    def test_the_one_pet_player_gets_no_pet_from_them(self):
        res = S.simulate(seed=1, runs=1, mode="one", max_minutes=120, tasks=75, obby=S.OBBY_NEW_PLAYER)
        self.assertEqual(len(res.pets), 1)
        self.assertGreater(res.task_tokens, 0)


class CommandLine(unittest.TestCase):
    """Every knob through the command line, the way run_checks.sh's matrix lines, the cross-check and the expected file
    run the sim (the checks above call simulate() with keyword arguments, so a dead flag would pass them). Each run is
    --quiet --mc 3 (a couple of seconds). The run must say what it was told ("wave-2 knobs: ...", typed here a second
    time) and its timeline player ("this player: ...", seed 3, 3 runs) must be what simulate() gives with the same
    knobs, and not what it gives without them."""
    EVERYTHING = "; ".join([
        "pity at 100 / 40 / 50 / 75 spins",
        "Index prizes 150 / 360 / 900 / 2,400 / 6,000 / 15,000 / 30,000 and +1% Cash a set (cap +7%), 0 set(s) held from minute 0",
        "obby one-time Tokens at minutes 10, 40, 90",
        "the day's three tasks (65-80 Tokens) a 30-minute play day",
        "Double Rewards 0.125 h of a 30-minute play day at 135 battle Tokens an hour (16.875 a day)"])
    PRIZES = "Index prizes 150 / 360 / 900 / 2,400 / 6,000 / 15,000 / 30,000 and +1% Cash a set (cap +7%)"
    # 120 Cloud spins at minute 5 for the timeline player of seed 1: one dry run reaches the count of 100 and three sets
    # complete (a bigger grant gives every Monte Carlo player its pets too: 1,000 spins make a run of 30 s)
    GRANT = (0, 5, 50 * 120)
    LUCKY = ["--seed", "1", "--grant", "0@5,6000"]
    # (flags, simulate() keywords of the same run, the settings line, the same run without the knob, what must show)
    ALONE = [
        (["--pity"] + LUCKY, dict(seed=1, pity=True, grant=[GRANT]), "pity at 100 / 40 / 50 / 75 spins",
         dict(seed=1, grant=[GRANT]), lambda p: p["sure"][0] > 0),
        (["--index"] + LUCKY, dict(seed=1, index=0, grant=[GRANT]), PRIZES + ", 0 set(s) held from minute 0",
         dict(seed=1, grant=[GRANT]), lambda p: p["claimed"] >= 3 and p["index"] > 0),
        (["--index", "3"], dict(index=3), PRIZES + ", 3 set(s) held from minute 0", dict(), lambda p: p["claimed"] == 3 and p["perk"] == 1.03),
        (["--obby-once"], dict(obby=S.OBBY_NEW_PLAYER), "obby one-time Tokens at minutes 10, 40, 90", dict(), lambda p: p["obby"] == 275),
        (["--obby-once", "10:Easy:first+bronze,40:Medium:gold"], dict(obby=[(10, "Easy", "first"), (10, "Easy", "bronze"), (40, "Medium", "gold")]),
         "obby one-time Tokens at minutes 10, 40", dict(), lambda p: p["obby"] == 25 + 10 + 50),
        (["--tasks"], dict(tasks="approved"), "the day's three tasks (65-80 Tokens) a 30-minute play day", dict(),
         lambda p: p["days"] > 2 and 65 * p["days"] <= p["tasks"] <= 80 * p["days"]),
        (["--tasks", "75"], dict(tasks=75), "tasks 75 Tokens a 30-minute play day", dict(), lambda p: p["days"] > 2 and p["tasks"] == 75 * p["days"]),
        (["--tasks", "150", "--day-minutes", "90"], dict(tasks=150, day_minutes=90), "tasks 150 Tokens a 90-minute play day", dict(tasks=150),
         lambda p: p["days"] > 0 and p["tasks"] == 150 * p["days"]),
        (["--double", "0.125", "--battle-tokens", "135"], dict(double=0.125, battle_tokens=135),
         "Double Rewards 0.125 h of a 30-minute play day at 135 battle Tokens an hour (16.875 a day)", dict(), lambda p: p["double"] > 0),
        # review round 2: other values than 0.125 and 135 (the plan's mid player), so a sim that always used those two fails
        (["--double", "0.375", "--battle-tokens", "516", "--day-minutes", "90"], dict(double=0.375, battle_tokens=516, day_minutes=90),
         "Double Rewards 0.375 h of a 90-minute play day at 516 battle Tokens an hour (193.5 a day)",
         dict(double=0.125, battle_tokens=135, day_minutes=90), lambda p: p["double"] > 0),
    ]

    @classmethod
    def setUpClass(cls):
        cls.plain_code, cls.plain = run_sim(QUICK)

    def timeline(self, seed=3, **kw):
        return as_printed(S.simulate(seed=seed, runs=3, **kw))

    def test_the_plain_run_has_no_knob_line(self):
        self.assertIn(self.plain_code, (0, 1), self.plain)
        self.assertIsNone(settings(self.plain))
        self.assertIsNone(this_player(self.plain))

    def test_every_knob_at_once(self):
        flags = ["--obby-once", "--tasks", "--pity", "--index", "--double", "0.125", "--battle-tokens", "135"]
        code, text = run_sim(QUICK + flags)
        self.assertIn(code, (0, 1), text)
        self.assertEqual(settings(text), self.EVERYTHING)
        got = this_player(text)
        self.assertEqual(got, self.timeline(pity=True, index=0, obby=S.OBBY_NEW_PLAYER, tasks="approved", double=0.125, battle_tokens=135))
        self.assertEqual(got["obby"], 275)
        self.assertTrue(got["days"] > 2 and 65 * got["days"] <= got["tasks"] <= 80 * got["days"], got)
        self.assertGreater(got["double"], 0)
        self.assertGreater(got["spins"], 0)
        print("  command line, every knob: %s" % text[text.index("this player:"):].split("\n")[0][:170])

    def test_the_monte_carlo_players_get_the_knobs(self):
        """Review round 2: every target is judged on the Monte Carlo players, not on the timeline player. With every knob
        on, their first prestige (p10 / median / p90) and their knob line must be what simulate() gives the same seeds
        with the same knobs, and not what it gives without them."""
        flags = ["--obby-once", "--tasks", "--pity", "--index", "--double", "0.125", "--battle-tokens", "135"]
        code, text = run_sim(QUICK + flags)
        self.assertIn(code, (0, 1), text)
        first, knobs = monte_carlo_printed(text)
        self.assertIsNotNone(first, text)
        self.assertIsNotNone(knobs, text)
        want = monte_carlo_of(3, pity=True, index=0, obby=S.OBBY_NEW_PLAYER, tasks="approved", double=0.125, battle_tokens=135)
        self.assertEqual((first, knobs), want)
        self.assertGreater(knobs[2], 0, "the median Monte Carlo player earned no knob Token by the first prestige")
        self.assertNotEqual(first, monte_carlo_of(3)[0], "the knobs moved no Monte Carlo player: the check proves nothing")
        print("  command line, the Monte Carlo players: first prestige p10 / median / p90 %s, knob Tokens %d (most %d)" % (
            " / ".join(first[:3]), knobs[2], knobs[3]))

    def test_each_flag_alone(self):
        for flags, kw, line, without, shows in self.ALONE:
            code, text = run_sim(QUICK + flags)
            self.assertIn(code, (0, 1), (flags, text))
            self.assertEqual(settings(text), line, flags)
            got = this_player(text)
            self.assertEqual(got, self.timeline(**kw), flags)
            self.assertNotEqual(got, self.timeline(**without), flags)
            self.assertTrue(shows(got), (flags, got))
            self.assertNotEqual(text, self.plain, flags)


class HeldSetsFloor(unittest.TestCase):
    """OWNER QUESTION 3 MAY TURN THIS (KNOBS_REPORT.md): which band a row with the Index perk is judged on. As built, the
    sets --index N holds from minute 0 pick the paid band (Villa, first prestige, first EVOLVE, prestige gems) the way
    --cash-mult does (PLAN 2.6 point 3: "a row with the perk on is judged on its own floor"; step 4: "114 min on a floor
    of 112"), and a set claimed on the way moves none. If the owner says no, this check is turned with the one line in
    run_report (TARGETS_PAID(max(CASH_MULT * index_held(), ...))), not the other way round."""

    def band(self, flags):
        code, text = run_sim(QUICK + flags)
        self.assertIn(code, (0, 1), (flags, text))
        return bands(text)

    def test_held_sets_pick_the_band_of_the_same_cash_mult(self):
        plain = self.band([])
        self.assertTrue(all(plain.values()), plain)
        for knob, same in ((["--index", "7"], ["--cash-mult", "1.07"]), (["--index", "3"], ["--cash-mult", "1.03"]),
                           (["--cash-mult", "2", "--index", "7"], ["--cash-mult", "2.14"])):
            got = self.band(knob)
            self.assertEqual(got, self.band(same), knob)
            self.assertNotEqual(got, plain, knob)
        print("  held sets: --index 7 is judged on %s (the plain player on %s)" % (self.band(["--index", "7"]), plain))

    def test_no_set_held_is_the_plain_band(self):
        self.assertEqual(self.band(["--index"]), self.band([]))
        lucky = CommandLine.LUCKY  # three sets claimed on the way (seed 1, 120 spins at minute 5) move no band
        code, text = run_sim(QUICK + ["--index"] + lucky)
        self.assertGreaterEqual(this_player(text)["claimed"], 3, text)
        self.assertEqual(bands(text), self.band(lucky))


class ObbyChain(unittest.TestCase):
    """[hc-small2] the obby loop input (wins/hour -> Tokens -> Cloud spins): the Fable money audit (2026-12-21) found solo
    "Play again" started at once where the pad makes solo wait 15 s; since lane hc-obbypay (the owner, 2026-12-22) it takes
    the party's note, and since lane hc-obbypay2 (owner decision 53) its win pays the smaller bonus: "note" is the game's
    rule, "instant" the old one (at once, the full bonus). Report-only: nothing here judges a target."""

    @staticmethod
    def haul(level, bonus):
        """a win's Tokens, exact: the share of the course's Tokens + the win bonus of `bonus`"""
        return Fraction(str(S.OBBY_COLLECT)) * Fraction(str(S.OBBY_COURSE_TOKENS[OBBY_LEVELS.index(level)])) + bonus[level]

    def test_off_by_default(self):
        self.assertIsNone(S.OBBY_CHAIN)
        r = S.simulate(seed=3, runs=1, max_minutes=60)
        self.assertEqual((r.chain_wins, r.chain_tokens, r.knob_spins), (0, 0, 0))

    def test_it_reads_the_real_config(self):
        c = S.obby_config()
        self.assertEqual({k: c[k] for k in OBBY_MATCH}, OBBY_MATCH)
        self.assertEqual(dict(c["TokenBonusOnWin"]), OBBY_WIN_BONUS)
        self.assertEqual(dict(c["TokenBonusOnAgain"]), OBBY_AGAIN_BONUS)
        self.assertEqual(list(S.OBBY_CASES), ["pad", "note", "instant"])
        for level in OBBY_LEVELS:
            for pace in S.OBBY_PACES:
                pad, inst = S.obby_loop(level, "pad", pace), S.obby_loop(level, "instant", pace)
                self.assertEqual(pad["wait_s"], OBBY_MATCH["EndScreenSeconds"] + S.OBBY_WALK_S + OBBY_MATCH["PartyCountdown"] + OBBY_MATCH["IntroCountdown"])
                self.assertEqual(inst["wait_s"], S.OBBY_TAP_S + OBBY_MATCH["IntroCountdown"])
                # the session's first win, from the pad: the full bonus; each later one by its case
                for case, again in (("pad", OBBY_WIN_BONUS), ("note", OBBY_AGAIN_BONUS), ("instant", OBBY_WIN_BONUS)):
                    x = S.obby_loop(level, case, pace)
                    self.assertEqual(x["tokens_win_q"], self.haul(level, OBBY_WIN_BONUS), (level, case, pace))
                    self.assertEqual(x["tokens_again_q"], self.haul(level, again), (level, case, pace))

    def test_a_moved_config_moves_the_loop(self):
        with open(CONFIG_LUA, encoding="utf-8") as fh:
            text = fh.read()
        self.assertEqual(text.count("PartyCountdown = 15,"), 1)
        self.assertEqual(text.count("Easy = 10, Medium = 20"), 1)
        self.assertEqual(text.count("Easy = 0, Medium = 5"), 1)
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "Config.lua")
            with open(path, "w", encoding="utf-8") as fh:
                fh.write(text.replace("PartyCountdown = 15,", "PartyCountdown = 30,").replace("Easy = 10, Medium = 20", "Easy = 11, Medium = 20")
                         .replace("Easy = 0, Medium = 5", "Easy = 3, Medium = 5"))
            moved = S.obby_config(path)
        self.assertEqual(moved["PartyCountdown"], 30)
        self.assertEqual(moved["TokenBonusOnWin"]["Easy"], 11)
        self.assertEqual(moved["TokenBonusOnAgain"]["Easy"], 3)
        for level in OBBY_LEVELS:
            for pace in S.OBBY_PACES:
                for case in S.OBBY_CASES:
                    a, b = S.obby_loop(level, case, pace), S.obby_loop(level, case, pace, config=moved)
                    self.assertAlmostEqual(b["loop_s"] - a["loop_s"], 15 if case == "pad" else 0, msg=(level, case, pace))
                    self.assertAlmostEqual(b["tokens_win"] - a["tokens_win"], 1 if level == "Easy" else 0, msg=(level, case, pace))
                    self.assertEqual(b["tokens_again_q"] - a["tokens_again_q"], (3 if case == "note" else 1) if level == "Easy" else 0, (level, case, pace))

    def test_the_cases(self):
        for i, level in enumerate(OBBY_LEVELS):
            for pace in S.OBBY_PACES:
                pad, note, inst = (S.obby_loop(level, c, pace) for c in ("pad", "note", "instant"))
                self.assertLess(inst["loop_s"], note["loop_s"])
                self.assertLess(note["loop_s"], pad["loop_s"])
                self.assertAlmostEqual(note["wait_s"], S.OBBY_TAP_S + S.OBBY_NOTE_S + OBBY_MATCH["IntroCountdown"])
                self.assertAlmostEqual(pad["loop_s"] - inst["loop_s"],
                                       OBBY_MATCH["EndScreenSeconds"] + S.OBBY_WALK_S + OBBY_MATCH["PartyCountdown"] - S.OBBY_TAP_S)
                for x in (pad, note, inst):
                    self.assertEqual(x["run_s"], S.OBBY_RUN_S[pace][i])
                    self.assertAlmostEqual(x["loop_s"], x["run_s"] + x["wait_s"])
                    self.assertAlmostEqual(x["wins_h"], 3600.0 / x["loop_s"])
                    self.assertAlmostEqual(x["tokens_h"], x["wins_h"] * float(x["tokens_again_q"]))
                    self.assertAlmostEqual(x["spins_h"], x["tokens_h"] / S.KNOB_SPIN_TOKENS)
                self.assertGreater(inst["tokens_h"], note["tokens_h"])
                # what the owner chose (WAVE_hc-obbypay.md 4.4, option D): Play again earns a typical child the pad's Tokens an
                # hour (-1 to +5%), a faster one up to a quarter more
                share = note["tokens_h"] / pad["tokens_h"]
                self.assertTrue(0.95 <= share <= (1.05 if pace == "typical" else 1.25), (level, pace, share))

    def test_the_input_is_used(self):
        """the chain's Tokens go into the knob wallet and buy Cloud spins; the kid is away from the yard meanwhile"""
        got = {}
        for case in S.OBBY_CASES:
            r = S.simulate(seed=3, runs=1, max_minutes=120, obby_chain=("Easy", case), obby_minutes=10, day_minutes=30)
            loop = S.obby_loop("Easy", case)
            per = int(600 // loop["loop_s"])  # wins a 10-minute session finishes
            self.assertEqual(r.chain_wins, 4 * per, case)  # four 30-minute play days in 120 minutes, a session at each one's end
            # each session's first win from the pad, the full bonus; in the note case each later one with Play again's
            day = self.haul("Easy", OBBY_WIN_BONUS) + (per - 1) * self.haul("Easy", OBBY_AGAIN_BONUS if case == "note" else OBBY_WIN_BONUS)
            self.assertEqual(Fraction(r.chain_tokens).limit_denominator(1000), 4 * day, case)
            self.assertEqual(r.knob_spins, int(4 * day // 50), case)
            for start in (20, 50, 80, 110):  # nothing bought while away (the scoops wait for the session's end)
                inside = [e for e in r.log if start * 60 + 10 < e[0] < (start + 10) * 60]
                self.assertEqual(inside, [], (case, start))
            got[case] = r.knob_spins
        self.assertGreater(got["instant"], got["pad"])
        self.assertGreaterEqual(got["note"], got["pad"])
        off = S.simulate(seed=3, runs=1, max_minutes=120)
        self.assertEqual((off.chain_wins, off.knob_spins), (0, 0))

    def test_the_chain_takes_a_pace(self):
        """[hc-obbypay] LEVEL:CASE:PACE: the runs of that pace (more wins in the same minutes); no pace = typical, as before"""
        wins = {}
        for pace in S.OBBY_PACES:
            r = S.simulate(seed=3, runs=1, max_minutes=60, obby_chain=("Easy", "note", pace), obby_minutes=10, day_minutes=30)
            wins[pace] = r.chain_wins
            self.assertEqual(r.chain_wins, 2 * int(600 // S.obby_loop("Easy", "note", pace)["loop_s"]), pace)
        self.assertLess(wins["typical"], wins["good"])
        self.assertLess(wins["good"], wins["clean"])
        plain = S.simulate(seed=3, runs=1, max_minutes=60, obby_chain=("Easy", "note"), obby_minutes=10, day_minutes=30)
        self.assertEqual(plain.chain_wins, wins["typical"])
        code, text = run_sim(["--quiet", "--mc", "3", "--obby-chain", "Hard:note:clean"])
        self.assertIn(code, (0, 1), text)
        self.assertIn("obby chain Hard (Play again after the note, clean pace), 10 min of each 30-minute play day (a win every %.1f s" % (
            S.obby_loop("Hard", "note", "clean")["loop_s"]), text)
        code2, text2 = run_sim(["--quiet", "--mc", "3", "--obby-chain", "Hard:note:sprint"])
        self.assertEqual(code2, 2, text2[-300:])

    def test_command_line_chain(self):
        code, text = run_sim(["--quiet", "--mc", "3", "--obby-chain", "Easy:instant"])
        self.assertIn(code, (0, 1), text)  # report-only: the targets' verdict is not this check's business
        self.assertIn("obby chain Easy (instant restart), 10 min of each 30-minute play day", text)
        r = S.simulate(seed=3, runs=3, obby_chain=("Easy", "instant"), obby_minutes=10, day_minutes=30)
        self.assertGreater(r.chain_wins, 0)
        self.assertIn("this player: %d obby wins, %s Tokens, %d Cloud spins from the knob Tokens" % (
            r.chain_wins, S.money(r.chain_tokens), r.knob_spins), text)
        code2, text2 = run_sim(["--quiet", "--mc", "3", "--obby-chain", "Saint:pad", "--obby-minutes", "20", "--day-minutes", "90"])
        self.assertIn(code2, (0, 1), text2)
        self.assertIn("obby chain Saint (pad), 20 min of each 90-minute play day", text2)
        r2 = S.simulate(seed=3, runs=3, obby_chain=("Saint", "pad"), obby_minutes=20, day_minutes=90)
        self.assertIn("this player: %d obby wins, %s Tokens" % (r2.chain_wins, S.money(r2.chain_tokens)), text2)
        code4, text4 = run_sim(["--quiet", "--mc", "3", "--obby-chain", "Medium:note"])  # [hc-obbypay2] both pays named
        self.assertIn(code4, (0, 1), text4)
        self.assertIn("76.95 Tokens, 61.95 after Play again)", text4)
        for bad in (["--obby-chain", "Easy"], ["--obby-chain", "Easy:fast"], ["--obby-chain", "Hardest:pad"],
                    ["--obby-chain", "Easy:pad", "--obby-minutes", "30"]):
            code3, text3 = run_sim(["--quiet", "--mc", "3"] + bad)
            self.assertEqual(code3, 2, (bad, text3[-300:]))

    def test_command_line_rates(self):
        code, text = run_sim(["--obby-rates"])
        self.assertEqual(code, 0, text)
        self.assertIn("report only", text)
        self.assertIn("PartyCountdown 15 s, IntroCountdown 5 s, EndScreenSeconds 10 s", text)
        self.assertIn("TokenBonusOnWin Easy 10 / Medium 20 / Hard 35 / Extreme 60 / Saint 100", text)
        self.assertIn("TokenBonusOnAgain Easy 0 / Medium 5 / Hard 20 / Extreme 45 / Saint 85", text)
        for level in OBBY_LEVELS:
            for pace in S.OBBY_PACES:
                pad, note, inst = (S.obby_loop(level, c, pace) for c in ("pad", "note", "instant"))
                line = [l for l in text.split("\n") if l.split()[:2] == [level, pace]]
                self.assertEqual(len(line), 1, (level, pace, text[-2000:]))
                for x in (pad, note, inst):
                    self.assertIn("%.1f" % x["wins_h"], line[0])
                    self.assertIn("%.0f" % x["tokens_h"], line[0])
                self.assertIn("%.2fx" % (note["tokens_h"] / pad["tokens_h"]), line[0])
                self.assertIn("%.2fx" % (inst["tokens_h"] / pad["tokens_h"]), line[0])

    def test_help_names_the_flags(self):
        code, text = run_sim(["--help"])
        self.assertEqual(code, 0)
        for flag in ("--obby-chain", "--obby-minutes", "--obby-rates"):
            self.assertIn(flag, text)


class OffIsIdentical(unittest.TestCase):
    def test_check_is_ok(self):
        code, text = run_sim(["--check"])
        self.assertEqual(code, 0, text)
        self.assertIn("sim_tycoon --check: the catalog matches the sim constants", text)

    def test_rows_print_what_the_commit_before_printed(self):
        if SKIP_ROWS:
            self.skipTest("--skip-rows")
        for name, flags in ROWS:
            saved = read_saved(name)
            self.assertIsNotNone(saved, "no saved output for %s in %s: run --save-base" % (name, base_dir()))
            code, text = run_sim(flags)
            last = text.strip().split("\n")[-1][:90]
            print("  off = identical: %-17s %s -> %s" % (name, "same" if text == saved else "DIFFERENT", last))
            self.assertEqual(text, saved, "%s (%s) differs from %s" % (name, " ".join(flags), KNOBS_BASE))


def main():
    global SKIP_ROWS
    ap = argparse.ArgumentParser(description="Checks of the wave-2 knobs of tools/sim_tycoon.py (PLAN 2.6)")
    ap.add_argument("--skip-rows", action="store_true", help="skip the seven-row 'off = identical' diff (about 3 minutes)")
    ap.add_argument("--save-base", action="store_true", help="write the saved 'before' outputs again from %s (git show)" % KNOBS_BASE)
    ap.add_argument("--cross-check", action="store_true", help="the numbers page's sim rows once more through the knobs (about 8 minutes)")
    ap.add_argument("--json", metavar="FILE", help="with --cross-check: keep both results of every row in this file")
    args, rest = ap.parse_known_args()
    if args.save_base:
        return save_base()
    if args.cross_check:
        return cross_check(args.json)
    SKIP_ROWS = args.skip_rows
    prog = unittest.main(argv=[sys.argv[0]] + rest, exit=False, verbosity=2)
    return 0 if prog.result.wasSuccessful() else 1


if __name__ == "__main__":
    sys.exit(main())
