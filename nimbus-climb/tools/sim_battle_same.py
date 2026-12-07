# tools/sim_battle_same.py: does tools/sim_battle.lua still print what it printed at a base ref? (byte for byte)
#
# Why: the C16 ladder (held-calls PLAN.md section 4, C16 step 1) is an OPT-IN mode of sim_battle.lua. The rule for
# such a mode is "off by default = identical output": the report, the balance matrix's `quick xpmult=2` row and the
# full run must print what they printed before the mode existed. This tool proves it.
#
# How: for each --args string it runs the base file (git show <ref>:<path>) and the working file, each in its own
# process, against the SAME working-tree src and mock, and compares the two outputs as bytes. The report prints wall
# times (the SUMMARY line, the perf section, `verbose`), so both runs get one and the same counting clock: the line
#     local clock = Mock.RealClock or os.clock
# (it must be there exactly once in each file) is read as a counter that adds 1 ms a call. Nothing else is changed.
#
# From the repo root (nimbus-climb). Heavy (it is sim_battle.lua, twice a row): run it through the slot wrapper:
#   py -3.12 tools/hc_run.py --lane <lane> -- py -3.12 tools/sim_battle_same.py --base <ref> --args "quick" --args "quick xpmult=2"
#   --args ""  is the full run (the default when no --args is given: "quick" and "quick xpmult=2").
# Exit 0 = every row identical; 1 = a row differs (the first differing line is printed); 2 = usage / setup.
import argparse
import hashlib
import os
import subprocess
import sys
import tempfile

CLOCK_LINE = "local clock = Mock.RealClock or os.clock"
COUNTING_CLOCK = "local clock = (function() local t = 0 return function() t = t + 0.001 return t end end)()"
SIM = "tools/sim_battle.lua"


def child(path, args):
    """Run one sim file with the counting clock; its prints go to this process's stdout."""
    import lupa.luajit21 as L

    src = open(path, encoding="utf-8").read()
    if src.count(CLOCK_LINE) != 1:
        sys.stderr.write("sim_battle_same: %s does not hold the clock line exactly once\n" % path)
        return 2
    src = src.replace(CLOCK_LINE, COUNTING_CLOCK)
    rt = L.LuaRuntime()
    rt.globals().SIM_BATTLE_ARGS = args  # the file reads SIM_BATTLE from the environment first (run_child sets it), then this
    rt.execute(src)
    return 0


def run_child(path, args):
    env = dict(os.environ)
    env["SIM_BATTLE"] = args  # the way the file is run by hand; an empty value may read as unset: SIM_BATTLE_ARGS covers it
    env["PYTHONIOENCODING"] = "utf-8"
    proc = subprocess.run([sys.executable, os.path.abspath(__file__), "--child", path, "--child-args", args], stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env)
    return proc.returncode, proc.stdout, proc.stderr


def main():
    ap = argparse.ArgumentParser(description="tools/sim_battle.lua prints what it printed at a base ref, byte for byte (one counting clock for both)")
    ap.add_argument("--base", help="the git ref to compare against (e.g. the lane's cut commit)")
    ap.add_argument("--args", action="append", help='a SIM_BATTLE option string to compare; repeat it (default: "quick" and "quick xpmult=2"; "" = the full run)')
    ap.add_argument("--child", help=argparse.SUPPRESS)
    ap.add_argument("--child-args", default="", help=argparse.SUPPRESS)
    a = ap.parse_args()
    if a.child:
        return child(a.child, a.child_args)
    if not a.base:
        ap.error("--base REF is needed")
    if not os.path.isfile(SIM) or not os.path.isfile("tools/robloxmock.lua"):
        sys.stderr.write("sim_battle_same: run it from the repo root (nimbus-climb)\n")
        return 2
    rows = a.args if a.args is not None else ["quick", "quick xpmult=2"]
    for row in rows:
        if "ladder" in row.split():
            sys.stderr.write("sim_battle_same: a row with the word `ladder` is the opt-in mode itself; the base has no such mode\n")
            return 2
    full = subprocess.run(["git", "ls-files", "--full-name", SIM], stdout=subprocess.PIPE, text=True).stdout.strip()
    if not full:
        sys.stderr.write("sim_battle_same: %s is not a file of this repository\n" % SIM)
        return 2
    shown = subprocess.run(["git", "show", "%s:%s" % (a.base, full)], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if shown.returncode != 0:
        sys.stderr.write("sim_battle_same: git show %s:%s failed: %s\n" % (a.base, full, shown.stderr.decode("utf-8", "replace").strip()))
        return 2
    commit = subprocess.run(["git", "rev-parse", "--short=8", a.base], stdout=subprocess.PIPE, text=True).stdout.strip()
    work_bytes = open(SIM, "rb").read()
    print("sim_battle_same: %s at %s (%d bytes, sha256 %s) against the working file (%d bytes, sha256 %s)" % (SIM, commit, len(shown.stdout), hashlib.sha256(shown.stdout).hexdigest()[:16], len(work_bytes), hashlib.sha256(work_bytes).hexdigest()[:16]), flush=True)
    bad = 0
    with tempfile.TemporaryDirectory() as tmp:
        base_path = os.path.join(tmp, "sim_battle_base.lua")
        with open(base_path, "wb") as fh:
            fh.write(shown.stdout)
        for row in rows:
            name = 'SIM_BATTLE="%s"' % row
            code_b, out_b, err_b = run_child(base_path, row)
            code_w, out_w, err_w = run_child(SIM, row)
            if code_b != 0 or code_w != 0:
                bad += 1
                print("  ERROR      %s: exit %d (base) / %d (working file)\n%s\n%s" % (name, code_b, code_w, err_b.decode("utf-8", "replace")[-800:], err_w.decode("utf-8", "replace")[-800:]), flush=True)
                continue
            lines = out_w.count(b"\n")
            if out_b == out_w and lines > 0:
                print("  IDENTICAL  %s: %d bytes, %d lines, sha256 %s (base) = %s (working file)" % (name, len(out_w), lines, hashlib.sha256(out_b).hexdigest()[:16], hashlib.sha256(out_w).hexdigest()[:16]), flush=True)
                tail = out_w.decode("utf-8", "replace").rstrip().split("\n")
                summary = [ln for ln in tail if ln.startswith("SUMMARY:")]
                if summary:
                    # the report's own verdict at this base, printed so nobody has to guess what "identical" was identical
                    # to. These are the report's misses, not the counting clock's: on 2026-11-29 (held-calls dab6f662) the
                    # real-clock runs printed the same counts and the same MISS lines (quick xpmult=2: 60 of 69; full: 67
                    # of 69, the two raid targets "solo <= 15% a cell" and "3 teams 25-55%")
                    misses = [ln.strip() for ln in tail if ln.startswith("  MISS ")]
                    print("             its %s (the same on both sides; the seconds are the counting clock's)" % summary[-1].strip(), flush=True)
                    for ln in misses:
                        print("               %s" % ln[:150], flush=True)
                continue
            bad += 1
            lb, lw = out_b.split(b"\n"), out_w.split(b"\n")
            at = next((i for i in range(min(len(lb), len(lw))) if lb[i] != lw[i]), min(len(lb), len(lw)))
            print("  DIFFERENT  %s: %d bytes (base) against %d (working file); first difference at line %d" % (name, len(out_b), len(out_w), at + 1), flush=True)
            print("    base: %s" % (lb[at].decode("utf-8", "replace") if at < len(lb) else "<end>"), flush=True)
            print("    work: %s" % (lw[at].decode("utf-8", "replace") if at < len(lw) else "<end>"), flush=True)
    print("sim_battle_same: %d of %d rows identical" % (len(rows) - bad, len(rows)), flush=True)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
