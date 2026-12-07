#!/usr/bin/env python3
"""Checks of the wave-2 knobs of tools/sim_tycoon.py (held-calls PLAN.md 2.6: --pity, --index, --obby-once, --tasks,
--double with --battle-tokens). Plain Python, light, no slot (the sim's own rule). Exit code 0 = all passed.

    py -3.12 tools/test_sim_knobs.py                 every check (about 4 minutes: the seven rows run once each)
    py -3.12 tools/test_sim_knobs.py --skip-rows     the knob checks only (under a minute; not the gate)
    py -3.12 tools/test_sim_knobs.py --save-base     write the "before" outputs again from the commit before the knobs
    py -3.12 tools/test_sim_knobs.py --cross-check   the numbers page's rows once more through the knobs (see below)

WHAT IT CHECKS, with the numbers the owner approved (owner decision 9; PLAN 12.1). They are typed here a second time on
purpose: a number changed in the sim alone turns this red.
  --pity        over 200,000 seeded pulls a machine the top egg's rate is the hard-pity formula's value
                p / (1 - (1 - p)^N), 2.31 / 5.74 / 3.84 / 2.56% for 100 / 40 / 50 / 75, within 0.1 point, and no dry
                streak reaches the count. Control: without the knob the rate is p and a streak does reach the count.
  --index       the seven prizes add up to exactly 54,810 tokens for a player who completes every set, each credited
                once, at the minute its set completes; the Cash perk is x1.03 with three sets, never over x1.07.
  --obby-once   the one-time obby tokens add up to exactly 1,695 for a player who earns every flag, and to nothing more
                on a second clear.
  --tasks       a sim day credits 65 to 80 tokens (three of the five tasks 20 / 30 / 25 / 25 / 20), never a fourth
                task; the weekly adds 5 gems a week to --gems.
  --double      --double H --battle-tokens R adds exactly H x R tokens a sim day, and nothing with either at 0.
  off           with no knob the six matrix rows of run_checks.sh (and the plain player, --gems and --check) print
                output identical to the commit before the knobs (KNOBS_BASE): a diff against the saved outputs in
                <main checkout>/.superpowers/held-calls/evidence/integrator/knobs_rows_base_<commit>/ (--save-base
                writes them from `git show`, so they can always be made again); sim_tycoon.py --check is ok.
"""
import argparse
import contextlib
import io
import itertools
import json
import os
import random
import re
import subprocess
import sys
import tempfile
import unittest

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


def longest_dry(pets, top):
    dry = longest = 0
    for p in pets:
        if p["r"] == top:
            dry = 0
        else:
            dry += 1
            longest = max(longest, dry)
    return longest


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

    def test_junk_sets_never_pass_the_cap(self):
        a = S.simulate(seed=1001, runs=1, index=99)
        b = S.simulate(seed=1001, runs=1, cash_mult=1.07)
        self.assertEqual(a.ms, b.ms)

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
        res = S.simulate(seed=3, runs=1, max_minutes=200, tasks=150, day_minutes=90)
        self.assertEqual(res.task_tokens, 300)  # minutes 85 and 175

    def test_the_weekly_adds_5_gems_a_week(self):
        rt, cat, pc, config, battle = S.load_catalog(with_pets=True, with_battle=True)
        for minutes in (30, 90):
            rows0, _ = S.gem_income(config, battle, minutes)
            rows1, _ = S.gem_income(config, battle, minutes, weekly_gems=S.WEEKLY_GEMS)
            self.assertEqual(len(rows1), len(rows0) + 1)
            self.assertAlmostEqual((sum(r[1] for r in rows1) - sum(r[1] for r in rows0)) * 7, WEEKLY_GEMS, places=9)

    def test_gems_with_the_knob(self):
        rt, cat, pc, config, battle = S.load_catalog(with_pets=True, with_battle=True)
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
            self.assertTrue(0 <= res.wallet < S.KNOB_SPIN_TOKENS, res.wallet)
            self.assertGreater(res.knob_spins, 0)

    def test_the_one_pet_player_gets_no_pet_from_them(self):
        res = S.simulate(seed=1, runs=1, mode="one", max_minutes=120, tasks=75, obby=S.OBBY_NEW_PLAYER)
        self.assertEqual(len(res.pets), 1)
        self.assertGreater(res.task_tokens, 0)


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
    args, rest = ap.parse_known_args()
    if args.save_base:
        return save_base()
    SKIP_ROWS = args.skip_rows
    prog = unittest.main(argv=[sys.argv[0]] + rest, exit=False, verbosity=2)
    return 0 if prog.result.wasSuccessful() else 1


if __name__ == "__main__":
    sys.exit(main())
