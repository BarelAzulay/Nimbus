#!/usr/bin/env python3
"""film_compare.py: is a melee film true to Roblox? Compares a film's bites with the Studio probe's log (PLAN_melee1.md 4.4).

    py -3.12 tools/film_compare.py FILM_BITES STUDIO_LOG [--unit N] [--paws 0.2] [--share 0.8] [--bites 20]

FILM_BITES   logs/<scene>_<look>.probe.txt: what tools/film_probe.client.lua, the same script as in Studio, printed in the film's
             own fight. (Or the .bites.txt beside it: the film's own lines, told one frame earlier)
STUDIO_LOG   the Studio output pasted into a text file (other lines are ignored): the lines
             "[melee] unit 1 DashIn: mouth +2.0 studs from the enemy ... paws 1.4 over the floor, 60 fps, mesh=true"
             of tools/film_probe.client.lua (or the older evidence/melee1/engine/studio_probe.client.lua), played on
             the same pets at the same levels (scenes 1, 2 and 7, the ice pet)

Bite k of the film is compared with bite k of Studio (the first bite is taken with the pet still walking in, so a log
that starts later must be cut at a fight's start: --skip N drops the first N Studio bites). It passes when
  - paws over the floor: the two middles (medians) agree within 0.2 stud
  - the bite class (inside / touching / short / through; edge 0.75 stud) agrees on 16 of 20 bites (the same share of fewer)
  - the run: the time from the Hit to the bite agrees within one frame, when the lines end with "t=1.533 hit=1.083"
    (film_probe does; the older probe prints no times: this check then says "not measured" and the verdict stays OPEN)
  - every Studio line says mesh=true (else Studio drew the part build: another pet)
Exit code: 0 all pass, 1 a check fails, 3 nothing fails but something was not measured, 2 the input is unusable.
The three matched frames (L - 0.2, L, L + 0.2) are still a job for the eye: film_melee.py SCENE --stage draw --stills T1,T2,T3.
"""
import argparse
import re
import statistics
import sys

LINE = re.compile(r"\[melee\] unit (\d+) (\w+): mouth ([+-]?[\d.]+|[+-]?inf|-?nan\S*) studs.*?run ([\d.]+) studs, paws (-?[\d.]+) over the floor, (\d+) fps, mesh=(\w+)(.*)")
EDGE = 0.75


def bites(path, unit=None):
    out = []
    with open(path, encoding="utf-8-sig", errors="replace") as fh:
        for line in fh:
            m = LINE.search(line)
            if not m:
                continue
            u, pose, gap, run, paws, fps, mesh, rest = m.groups()
            if unit is not None and int(u) != unit:
                continue
            try:
                g = float(gap)
            except ValueError:
                g = float("nan")
            extra = dict((k, float(v)) for k, v in re.findall(r"\b(t|hit|land)=(-?[\d.]+)", rest))
            if "t" in extra and "hit" in extra and extra["t"] - extra["hit"] < 0.15:
                continue  # (the tail of a bite told again, the next one is already planned: a real run is 0.3 s or more)
            out.append(dict(unit=int(u), pose=pose, gap=g, run=float(run), paws=float(paws), fps=float(fps), mesh=mesh == "true", through="RIGHT THROUGH" in rest, **extra))
    return out


def klass(b):
    if b["through"]:
        return "through"
    if b["gap"] != b["gap"] or abs(b["gap"]) == float("inf"):
        return "misses"
    return "inside" if b["gap"] < -EDGE else ("short" if b["gap"] > EDGE else "touching")


def compare(film, studio, paws=0.2, share=0.8, want=20):
    """-> (rows, [(check, True | False | None, words)])"""
    n = min(len(film), len(studio))
    rows = [(i + 1, klass(film[i]), film[i]["gap"], klass(studio[i]), studio[i]["gap"]) for i in range(n)]
    checks = []
    checks.append(("bites", None if n < want else True, "%d compared (the plan asks for %d)" % (n, want)))
    a, b = statistics.median(x["paws"] for x in film[:n]), statistics.median(x["paws"] for x in studio[:n])
    checks.append(("paws", abs(a - b) <= paws + 1e-9, "film %.2f, Studio %.2f over the floor (allowed %.2f apart)" % (a, b, paws)))
    same = sum(1 for r in rows if r[1] == r[3])
    checks.append(("class", same >= share * n - 1e-9, "%d of %d bites in the same class (needs %d)" % (same, n, -(-int(share * n * 1000) // 1000))))
    ft, st = ([x["t"] - x["hit"] for x in xs[:n] if "t" in x and "hit" in x] for xs in (film, studio))
    if ft and st:
        frame = 1.0 / min(statistics.median(x["fps"] for x in film[:n]), max(1.0, statistics.median(x["fps"] for x in studio[:n])))
        d = abs(statistics.median(ft) - statistics.median(st))
        checks.append(("run time", d <= frame + 1e-3, "Hit to bite: film %.3f s, Studio %.3f s (one frame = %.3f)" % (statistics.median(ft), statistics.median(st), frame)))
    else:
        checks.append(("run time", None, "not measured: no t= / hit= in %s" % ("the Studio log" if ft else "the film's bites")))
    bad = sum(1 for x in studio[:n] if not x["mesh"])
    checks.append(("mesh pets", bad == 0, "%d of %d Studio bites on part-built pets" % (bad, n)))
    return rows, checks


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("film")
    ap.add_argument("studio")
    ap.add_argument("--unit", type=int, help="my pet's unit number in the film (default: the first biter)")
    ap.add_argument("--studio-unit", type=int, help="my pet's unit number in Studio (default: the first biter)")
    ap.add_argument("--skip", type=int, default=0)
    ap.add_argument("--paws", type=float, default=0.2)
    ap.add_argument("--share", type=float, default=0.8)
    ap.add_argument("--bites", type=int, default=20)
    a = ap.parse_args(argv)
    f, s = bites(a.film), bites(a.studio)
    if not f or not s:
        print("film_compare: no [melee] bite lines in %s" % (a.film if not f else a.studio))
        return 2
    fu, su = a.unit or f[0]["unit"], a.studio_unit or s[0]["unit"]
    f, s = [b for b in f if b["unit"] == fu], [b for b in s if b["unit"] == su][a.skip:]
    if not f or not s:
        print("film_compare: no bites left of film unit %s / Studio unit %s" % (fu, su))
        return 2
    rows, checks = compare(f, s, a.paws, a.share, a.bites)
    print("bite  film                Studio")
    for i, fc, fg, sc, sg in rows:
        print("%4d  %-9s %+5.1f     %-9s %+5.1f  %s" % (i, fc, fg, sc, sg, "" if fc == sc else "<- differs"))
    for name, ok, words in checks:
        print("%-5s %-10s %s" % ({True: "ok", False: "FAIL", None: "open"}[ok], name, words))
    states = [c[1] for c in checks]
    verdict = 1 if False in states else (3 if None in states else 0)
    print({0: "PASS: the film tool tells the truth here", 1: "NOT TRUE: fix the mock or the tool first, no pitch on these films", 3: "OPEN: nothing disagrees, but not everything was measured"}[verdict])
    return verdict


if __name__ == "__main__":
    sys.exit(main())
