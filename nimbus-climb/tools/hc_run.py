#!/usr/bin/env python3
"""hc_run.py: the held-calls slot wrapper (.superpowers/held-calls/PLAN.md 2.4, wave 0b).

Every heavy run of the held-calls build goes through it, so the PC never runs more heavy processes than its memory
holds. Plain Python 3.12, standard library only (the memory reading is ctypes GlobalMemoryStatusEx on Windows).

    py -3.12 tools/hc_run.py --lane <lane> [--wait MIN] [--log FILE] -- <command ...>
    py -3.12 tools/hc_run.py --suite [--wait MIN] [--log FILE] -- <command ...>     (the integrator only)
    py -3.12 tools/hc_run.py --status [--json]
    py -3.12 tools/hc_run.py --check-log FILE
    py -3.12 tools/hc_run.py --self-test                                            (= tools/test_hc_run.py)

See --help (the rules, the stamps, exit codes) and tools/README.md "Slot wrapper".
"""
import argparse
import csv
import datetime
import io
import json
import os
import re
import secrets
import shlex
import shutil
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)  # nimbus-climb/

# ---- the rule's numbers (PLAN.md 2.4); tests may change only poll / settle / memory, and only in a test folder ----
MAX_LANES = 3              # lane locks at once (the ceiling; memory usually allows fewer)
LANE_FLOOR_GB = 2.0        # 1.5 GB for the run + 0.5 GB kept free
SUITE_FLOOR_GB = 3.9       # 3.4 GB for the whole suite + 0.5 GB kept free
SETTLE_S = 60.0            # no slot starts within 60 s of another (its memory does not show yet)
POLL_S = 20.0              # a poll every 20 s while waiting
DEFAULT_WAIT_MIN = 60.0    # then exit 75 without running
EXIT_GAVE_UP = 75          # EX_TEMPFAIL: waited --wait minutes, did not run
EXIT_USAGE = 2
GATE_STALE_S = 30.0        # the short check-and-take mutex (_gate.lock) is stale after 30 s
OWNERLESS_STALE_S = 120.0  # a lock folder with no owner.json for 2 min is a crash between mkdir and write
HEARTBEAT_POLLS = 15       # repeat an unchanged wait reason every 15 polls (5 min at 20 s)

KNOWN_LANES = ("integrator", "hc-hud", "hc-pets", "hc-signs", "hc-fight", "hc-windows", "hc-arena", "hc-hatch",
               "hc-cards", "hc-trove", "hc-gate", "hc-saves", "hc-clock", "hc-luck", "hc-obby", "hc-tasks")
SUITE = "suite"
GB = 1024.0 ** 3

# Windows NTSTATUS codes (as unsigned exit codes) that mean the process ran out of memory; plus text a Python /
# Lua process prints when it does. A run with one of these is "killed", not "failed": run it again, alone (2.4.7).
OOM_EXIT_CODES = (0xC0000017, 0xC000012D)  # STATUS_NO_MEMORY, STATUS_COMMITMENT_LIMIT
OOM_TEXT = (b"MemoryError", b"not enough memory", b"out of memory", b"Out of memory")

HELP_EPILOG = """\
the slot rule (PLAN.md 2.4):
  heavy runs (smoke.py, smoke_parallel.py, render_gui.py, look_pins.py, battle_hud_no_overlap.py, stroke_walk.py,
  test_render_sheets.py, save_roundtrip.py, sim_battle.lua, sim_measure.py, run_checks.sh, the place rebuild) go
  through this wrapper; check.mjs, syntax.py, count_locals.py, sim_tycoon.py and git do not need a slot.

  --lane LANE  one lock per lane name: a lane's builder, reviewers and gate agents share it (one heavy process per
               lane). The integrator's own runs use the lane name "integrator" and count like any lane. The command
               starts only when ALL of this holds, checked under one short mutex:
                 no suite.lock; fewer than 3 lane locks; the lane's own lock is free;
                 at least 2.0 GB of physical memory available (1.5 for the run, 0.5 kept free);
                 no other slot started in the last 60 s (its memory does not show yet).
               Otherwise it waits (a poll every 20 s, printing why) up to --wait minutes, then exits 75 without
               running. A whole-suite command (smoke.py without --only, run_checks.sh without --only / --static) is
               refused under --lane: it runs only through --suite.
  --suite      the integrator only. Makes suite.lock at once (from then on no slot starts), waits until no lane
               lock is left and 3.9 GB is available (3.4 + 0.5; while short it prints the five largest processes),
               and keeps the lock until the command ends. It never closes Studio or any other app: if memory stays
               short, the integrator asks the owner (sleep mode: "Questions for the morning").

  locks        .superpowers/held-calls/slots/<lane>.lock/owner.json in the main checkout (found through git, so
               every worktree shares one set): lane, PIDs and their start times, command, start, memory at start.
  stale locks  a lock whose wrapper and command PIDs are both gone (or reused: the start time differs), or a lock
               folder with no owner.json for 2 min, is removed at the next poll (or --status) and noted in
               slots/stale.log. The wrapper never kills a process.

the stamps (a gate log without both is not evidence):
  first line   HC_RUN lane=<lane> avail=<x.xx>GB start=<iso time> id=<12 hex> slot=<lock> pid=<n> cmd=<command>
  last line    HC_RUN_END lane=<lane> exit=<code> status=ok|failed|killed|interrupted end=<iso> secs=<n> id=<hex>
  Each run is also written to slots/runs.log (start and end, JSON lines). --check-log FILE checks that both stamps
  are there, agree with each other and match the ledger entry of that id (exit 0 = valid stamps, 1 = not
  evidence); it prints the command's exit code. status=killed means the run died for memory: run it again, alone.

exit codes: the command's own exit code; 75 = waited --wait minutes and did not run; 2 = usage (unknown lane, no
command, a whole-suite command under --lane, the log file already exists, a second lane inside a slot);
130 = interrupted while waiting.

a command started by hc_run that calls hc_run again for the same slot (or anything inside --suite) runs inside the
parent's slot (stamp nested=<parent id>); asking for a different lane inside a lane's slot is refused.

examples:
  py -3.12 tools/hc_run.py --lane hc-fight -- py -3.12 tools/smoke.py --quick --only hc_pay_same
  py -3.12 tools/hc_run.py --lane hc-fight --log ../.superpowers/held-calls/evidence/hc-fight/gate1.log -- \\
      py -3.12 tools/smoke.py --quick --only a,b,c
  py -3.12 tools/hc_run.py --lane integrator -- py -3.12 tools/look_pins.py
  py -3.12 tools/hc_run.py --suite --log W1_smoke.log -- py -3.12 tools/smoke.py --quick
  py -3.12 tools/hc_run.py --status
  py -3.12 tools/hc_run.py --check-log ../.superpowers/held-calls/evidence/hc-fight/gate1.log
"""


# ---- where the slots live --------------------------------------------------------------------------------------
def real_slots_dir():
    """The main checkout's .superpowers/held-calls/slots (git's common dir, so every worktree finds the same)."""
    top = None
    try:
        res = subprocess.run(["git", "-C", HERE, "rev-parse", "--path-format=absolute", "--git-common-dir"],
                             capture_output=True, timeout=30)
        if res.returncode == 0:
            common = res.stdout.decode("utf-8").strip()
            if common:
                top = os.path.dirname(os.path.normpath(common))
    except (OSError, subprocess.SubprocessError):
        top = None
    if not top:
        top = os.path.dirname(ROOT)
    return os.path.normcase(os.path.abspath(os.path.join(top, ".superpowers", "held-calls", "slots")))


class Config(object):
    def __init__(self, slots, test_mode, fake_avail_gb, poll_s, settle_s):
        self.slots = slots
        self.test_mode = test_mode
        self.fake_avail_gb = fake_avail_gb
        self.poll_s = poll_s
        self.settle_s = settle_s


def _float_env(env, key):
    try:
        return float(env[key]) if env.get(key, "") != "" else None
    except ValueError:
        return None


def load_config(env=None):
    """HC_RUN_SLOTS points the wrapper at a test folder. HC_RUN_FAKE_AVAIL_GB, HC_RUN_POLL_S and HC_RUN_SETTLE_S
    are honoured ONLY with such a folder: against the real slots they are ignored, so nothing can loosen the rule."""
    env = os.environ if env is None else env
    real = real_slots_dir()
    slots = env.get("HC_RUN_SLOTS", "")
    slots = os.path.normcase(os.path.abspath(slots)) if slots else real
    test_mode = slots != real
    if not test_mode:
        return Config(real, False, None, POLL_S, SETTLE_S)
    fake = _float_env(env, "HC_RUN_FAKE_AVAIL_GB")
    poll = _float_env(env, "HC_RUN_POLL_S")
    settle = _float_env(env, "HC_RUN_SETTLE_S")
    return Config(slots, True, fake, POLL_S if poll is None else poll, SETTLE_S if settle is None else settle)


# ---- memory and processes ----------------------------------------------------------------------------------------
if os.name == "nt":
    import ctypes
    from ctypes import wintypes

    class _MEMORYSTATUSEX(ctypes.Structure):
        _fields_ = [("dwLength", wintypes.DWORD), ("dwMemoryLoad", wintypes.DWORD),
                    ("ullTotalPhys", ctypes.c_ulonglong), ("ullAvailPhys", ctypes.c_ulonglong),
                    ("ullTotalPageFile", ctypes.c_ulonglong), ("ullAvailPageFile", ctypes.c_ulonglong),
                    ("ullTotalVirtual", ctypes.c_ulonglong), ("ullAvailVirtual", ctypes.c_ulonglong),
                    ("ullAvailExtendedVirtual", ctypes.c_ulonglong)]

    _k32 = ctypes.WinDLL("kernel32", use_last_error=True)
    _k32.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
    _k32.OpenProcess.restype = wintypes.HANDLE
    _k32.GetExitCodeProcess.argtypes = [wintypes.HANDLE, ctypes.POINTER(wintypes.DWORD)]
    _k32.GetExitCodeProcess.restype = wintypes.BOOL
    _k32.GetProcessTimes.argtypes = [wintypes.HANDLE] + [ctypes.POINTER(wintypes.FILETIME)] * 4
    _k32.GetProcessTimes.restype = wintypes.BOOL
    _k32.CloseHandle.argtypes = [wintypes.HANDLE]
    _k32.GlobalMemoryStatusEx.argtypes = [ctypes.POINTER(_MEMORYSTATUSEX)]
    _k32.GlobalMemoryStatusEx.restype = wintypes.BOOL
    _PROCESS_QUERY_LIMITED_INFORMATION = 0x1000
    _STILL_ACTIVE = 259
    _ERROR_ACCESS_DENIED = 5

    def real_avail_gb():
        st = _MEMORYSTATUSEX()
        st.dwLength = ctypes.sizeof(_MEMORYSTATUSEX)
        if not _k32.GlobalMemoryStatusEx(ctypes.byref(st)):
            raise OSError("GlobalMemoryStatusEx failed (error %d)" % ctypes.get_last_error())
        return st.ullAvailPhys / GB

    def proc_create_time(pid):
        """The process's start time (FILETIME as an int), 0 if it runs but cannot be read, None if it is gone."""
        if not pid:
            return None
        h = _k32.OpenProcess(_PROCESS_QUERY_LIMITED_INFORMATION, False, int(pid))
        if not h:
            return 0 if ctypes.get_last_error() == _ERROR_ACCESS_DENIED else None
        try:
            code = wintypes.DWORD()
            if _k32.GetExitCodeProcess(h, ctypes.byref(code)) and code.value != _STILL_ACTIVE:
                return None
            times = [wintypes.FILETIME() for _ in range(4)]
            if not _k32.GetProcessTimes(h, *[ctypes.byref(t) for t in times]):
                return 0
            return (times[0].dwHighDateTime << 32) | times[0].dwLowDateTime
        finally:
            _k32.CloseHandle(h)

    def top_processes(n=5):
        try:
            out = subprocess.run(["tasklist", "/fo", "csv", "/nh"], capture_output=True, timeout=30).stdout
        except (OSError, subprocess.SubprocessError):
            return []
        rows = []
        for row in csv.reader(io.StringIO(out.decode("mbcs", "replace"))):
            if len(row) >= 5:
                digits = re.sub(r"[^0-9]", "", row[4])
                if digits:
                    rows.append((int(digits) / (1024.0 * 1024.0), row[0], row[1]))
        rows.sort(reverse=True)
        return rows[:n]
else:
    def real_avail_gb():
        with open("/proc/meminfo") as fh:
            for line in fh:
                if line.startswith("MemAvailable:"):
                    return int(line.split()[1]) * 1024 / GB
        raise OSError("no MemAvailable in /proc/meminfo")

    def proc_create_time(pid):
        if not pid:
            return None
        try:
            os.kill(int(pid), 0)
        except ProcessLookupError:
            return None
        except PermissionError:
            return 0
        try:
            with open("/proc/%d/stat" % int(pid)) as fh:
                return int(fh.read().rsplit(")", 1)[1].split()[19])
        except (OSError, IndexError, ValueError):
            return 0

    def top_processes(n=5):
        try:
            out = subprocess.run(["ps", "-eo", "rss=,pid=,comm="], capture_output=True, timeout=30).stdout
        except (OSError, subprocess.SubprocessError):
            return []
        rows = []
        for line in out.decode("utf-8", "replace").splitlines():
            parts = line.split(None, 2)
            if len(parts) == 3 and parts[0].isdigit():
                rows.append((int(parts[0]) / (1024.0 * 1024.0), parts[2], parts[1]))
        rows.sort(reverse=True)
        return rows[:n]


def avail_gb(cfg):
    return cfg.fake_avail_gb if cfg.fake_avail_gb is not None else real_avail_gb()


def pid_alive(pid, create_time):
    now = proc_create_time(pid)
    if now is None:
        return False
    if create_time and now and now != create_time:
        return False  # the PID was reused by another process
    return True


# ---- locks -----------------------------------------------------------------------------------------------------
def now_iso():
    return datetime.datetime.now().astimezone().replace(microsecond=0).isoformat()


def lock_path(cfg, name):
    return os.path.join(cfg.slots, name + ".lock")


def read_owner(lockdir):
    try:
        with open(os.path.join(lockdir, "owner.json"), encoding="utf-8") as fh:
            return json.load(fh)
    except (OSError, ValueError):
        return None


def write_owner(lockdir, owner):
    tmp = os.path.join(lockdir, "owner.json.tmp")
    with open(tmp, "w", encoding="utf-8") as fh:
        json.dump(owner, fh, indent=1)
    os.replace(tmp, os.path.join(lockdir, "owner.json"))


def note_stale(cfg, name, reason, owner):
    line = "%s removed stale %s.lock (%s) owner=%s\n" % (now_iso(), name, reason, json.dumps(owner, sort_keys=True))
    with open(os.path.join(cfg.slots, "stale.log"), "a", encoding="utf-8") as fh:
        fh.write(line)
    print("[hc_run] removed stale %s.lock (%s); noted in %s" % (name, reason, os.path.join(cfg.slots, "stale.log")),
          flush=True)


def stale_reason(lockdir, owner):
    if owner is None:
        try:
            age = time.time() - os.path.getmtime(lockdir)
        except OSError:
            return None
        return "no owner.json for %d s" % age if age > OWNERLESS_STALE_S else None
    if pid_alive(owner.get("pid"), owner.get("pid_ct")):
        return None
    if owner.get("child_pid") and pid_alive(owner.get("child_pid"), owner.get("child_ct")):
        return None  # the wrapper died but its command still runs (and still holds memory)
    return "pid %s gone" % owner.get("pid")


def sweep(cfg):
    """Remove stale locks (noted in stale.log) and return {name: owner} of the live ones (an owner may be None for
    a young folder whose owner.json is being written)."""
    live = {}
    try:
        names = os.listdir(cfg.slots)
    except OSError:
        return live
    for entry in sorted(names):
        if not entry.endswith(".lock") or entry.startswith("_"):
            continue
        name = entry[:-5]
        lockdir = os.path.join(cfg.slots, entry)
        if not os.path.isdir(lockdir):
            continue
        owner = read_owner(lockdir)
        reason = stale_reason(lockdir, owner)
        if reason:
            shutil.rmtree(lockdir, ignore_errors=True)
            if not os.path.exists(lockdir):
                note_stale(cfg, name, reason, owner)
            continue
        live[name] = owner
    return live


class Gate(object):
    """The short mutex around check-and-take, so two wrappers cannot both pass the ceiling or the settle window."""

    def __init__(self, cfg):
        self.path = os.path.join(cfg.slots, "_gate.lock")

    def __enter__(self):
        deadline = time.time() + GATE_STALE_S * 2
        while True:
            try:
                os.mkdir(self.path)
                return self
            except FileExistsError:
                try:
                    if time.time() - os.path.getmtime(self.path) > GATE_STALE_S:
                        os.rmdir(self.path)
                        continue
                except OSError:
                    pass
                if time.time() > deadline:
                    raise RuntimeError("could not take %s" % self.path)
                time.sleep(0.05)

    def __exit__(self, *exc):
        try:
            os.rmdir(self.path)
        except OSError:
            pass


def take(cfg, name, owner):
    """Atomic mkdir; returns False when the lock exists."""
    lockdir = lock_path(cfg, name)
    try:
        os.mkdir(lockdir)
    except FileExistsError:
        return False
    write_owner(lockdir, owner)
    return True


def release(cfg, name, run_id):
    lockdir = lock_path(cfg, name)
    owner = read_owner(lockdir)
    if owner is not None and owner.get("id") == run_id:
        shutil.rmtree(lockdir, ignore_errors=True)


# ---- the rule ------------------------------------------------------------------------------------------------------
def lane_blocker(cfg, lane, live, avail):
    """Why a lane slot cannot start now, or None."""
    if SUITE in live:
        return "suite.lock is held (a whole-suite run: no slot starts until it ends)"
    if lane in live:
        o = live[lane] or {}
        return "%s.lock is held (pid %s since %s: %s)" % (lane, o.get("pid"), o.get("start", "?"), o.get("cmd", "?"))
    lanes = sorted(n for n in live if n != SUITE)
    if len(lanes) >= MAX_LANES:
        return "%d lane locks are held (%s); the ceiling is %d" % (len(lanes), ", ".join(lanes), MAX_LANES)
    if avail < LANE_FLOOR_GB:
        return "%.2f GB available, a lane slot needs %.2f GB (1.5 for the run + 0.5 kept free)" % (avail, LANE_FLOOR_GB)
    recent = []
    for n in lanes:
        o = live[n] or {}
        age = time.time() - float(o.get("start_epoch", time.time()))
        if age < cfg.settle_s:
            recent.append("%s started %d s ago" % (n, age))
    if recent:
        return "%s; no slot starts within %d s of another" % ("; ".join(recent), int(cfg.settle_s))
    return None


def suite_blocker(live, avail):
    lanes = sorted(n for n in live if n != SUITE)
    if lanes:
        return "waiting for the lane locks to end: %s" % ", ".join(lanes)
    if avail < SUITE_FLOOR_GB:
        return "%.2f GB available, the whole suite needs %.2f GB (3.4 + 0.5 kept free)" % (avail, SUITE_FLOOR_GB)
    return None


def _whole_suite_args(args):
    return not any(a in ("--only", "--list", "--list-json", "-h", "--help") or a.startswith("--only=") for a in args)


def is_whole_suite(cmd):
    """smoke.py without --only (and not a listing), or run_checks.sh without --only / --static."""
    for i, word in enumerate(cmd):
        base = os.path.basename(word.replace("\\", "/")).lower()
        rest = cmd[i + 1:]
        if base == "smoke.py":
            return _whole_suite_args(rest)
        if base == "run_checks.sh":
            return "--static" not in rest and _whole_suite_args(rest)
    return False


# ---- running ---------------------------------------------------------------------------------------------------
def say(msg):
    print("[hc_run] " + msg, flush=True)


def join_cmd(cmd):
    return subprocess.list2cmdline(cmd) if os.name == "nt" else " ".join(shlex.quote(c) for c in cmd)


def ledger(cfg, entry):
    with open(os.path.join(cfg.slots, "runs.log"), "a", encoding="utf-8") as fh:
        fh.write(json.dumps(entry, sort_keys=True) + "\n")


def wait_for_slot(cfg, name, lane, owner, wait_min, suite):
    """Take the slot or give up. Returns True when taken."""
    deadline = time.time() + max(0.0, wait_min) * 60.0
    last, polls = None, 0
    phase_suite_lock = False
    while True:
        with Gate(cfg):
            live = sweep(cfg)
            avail = avail_gb(cfg)
            if suite:
                if not phase_suite_lock:
                    if SUITE in live:
                        why = "suite.lock is held by another suite run (pid %s)" % (live[SUITE] or {}).get("pid")
                    else:
                        owner["phase"] = "waiting"
                        take(cfg, SUITE, owner)
                        phase_suite_lock = True
                        say("took suite.lock: no new slot starts from now on")
                        live[SUITE] = owner
                        why = suite_blocker(live, avail)
                else:
                    why = suite_blocker(live, avail)
                if phase_suite_lock and why is None:
                    owner["phase"] = "running"
                    owner["avail_gb"] = round(avail, 2)
                    owner["start"], owner["start_epoch"] = now_iso(), time.time()
                    write_owner(lock_path(cfg, SUITE), owner)
                    return avail
            else:
                why = lane_blocker(cfg, lane, live, avail)
                if why is None:
                    owner["avail_gb"] = round(avail, 2)
                    owner["start"], owner["start_epoch"] = now_iso(), time.time()
                    if take(cfg, name, owner):
                        return avail
                    why = "%s.lock was taken a moment ago" % name
        if why != last or polls % HEARTBEAT_POLLS == 0:
            give_up = datetime.datetime.fromtimestamp(deadline).strftime("%H:%M:%S")
            say("waiting (%s): %s; poll every %g s, gives up at %s" % (name, why, cfg.poll_s, give_up))
            if suite and why and "GB available" in why:
                print_top_processes()
            last = why
        polls += 1
        if time.time() >= deadline:
            if phase_suite_lock:
                release(cfg, SUITE, owner["id"])
            say("gave up after %g min, the command did NOT run (exit %d): %s" % (wait_min, EXIT_GAVE_UP, why))
            return None
        time.sleep(cfg.poll_s)


def print_top_processes():
    rows = top_processes(5)
    if not rows:
        say("the five largest processes: (could not read the process list)")
        return
    say("the five largest processes (it closes none of them; ask the owner):")
    for gb, proc, pid in rows:
        print("           %6.2f GB  %s (pid %s)" % (gb, proc, pid), flush=True)


def default_log(cfg, lane, run_id):
    folder = os.path.join(cfg.slots, "logs")
    os.makedirs(folder, exist_ok=True)
    return os.path.join(folder, "%s_%s_%s.log" % (lane, datetime.datetime.now().strftime("%Y%m%d-%H%M%S"), run_id[:6]))


def run_command(cfg, slot, lane, cmd, log_path, avail, run_id, nested_parent):
    """Run cmd, tee its output to the log between the two stamps; return the exit code."""
    t0 = time.time()
    stamp = "HC_RUN lane=%s avail=%.2fGB start=%s id=%s slot=%s pid=%d" % (lane, avail, now_iso(), run_id, slot,
                                                                          os.getpid())
    if nested_parent:
        stamp += " nested=%s" % nested_parent
    if cfg.test_mode:
        stamp += " test=1"
    stamp += " cmd=%s" % join_cmd(cmd)
    ledger(cfg, {"event": "start", "id": run_id, "lane": lane, "slot": slot, "avail_gb": round(avail, 2),
                 "cmd": join_cmd(cmd), "cwd": os.getcwd(), "log": os.path.abspath(log_path), "start": now_iso(),
                 "nested": nested_parent or ""})
    env = dict(os.environ)
    env.setdefault("PYTHONIOENCODING", "utf-8")
    env["HC_RUN_ID"], env["HC_RUN_SLOT"], env["HC_RUN_LANE"] = run_id, slot, lane
    log = open(log_path, "xb")  # exclusive: a log is evidence and is never overwritten
    out = getattr(sys.stdout, "buffer", None)
    log.write((stamp + "\n").encode("utf-8"))
    log.flush()
    say("running in slot %s (%.2f GB available): %s" % (slot, avail, join_cmd(cmd)))
    say("log: %s" % os.path.abspath(log_path))
    status, code, tail, last_byte = "failed", 1, b"", b"\n"
    try:
        try:
            proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env)
        except OSError as e:
            msg = ("[hc_run] could not start the command: %s\n" % e).encode("utf-8")
            log.write(msg)
            if out:
                out.write(msg)
                out.flush()
            code, status = 127, "failed"
            proc = None
        if proc is not None:
            if slot != "nested":
                lockdir = lock_path(cfg, slot)
                owner = read_owner(lockdir)
                if owner is not None and owner.get("id") == run_id:
                    owner["child_pid"], owner["child_ct"] = proc.pid, proc_create_time(proc.pid)
                    write_owner(lockdir, owner)
            interrupted = False
            while True:
                try:
                    chunk = proc.stdout.read1(65536)
                except KeyboardInterrupt:
                    interrupted = True
                    continue
                if not chunk:
                    break
                log.write(chunk)
                if out:
                    out.write(chunk)
                    out.flush()
                tail = (tail + chunk)[-4096:]
                last_byte = chunk[-1:]
            while True:
                try:
                    code = proc.wait()
                    break
                except KeyboardInterrupt:
                    interrupted = True
            unsigned = code & 0xFFFFFFFF
            if interrupted:
                status = "interrupted"
            elif code == 0:
                status = "ok"
            elif unsigned in OOM_EXIT_CODES or code in (-9,) or any(t in tail for t in OOM_TEXT):
                status = "killed"
            else:
                status = "failed"
    finally:
        secs = time.time() - t0
        end = "HC_RUN_END lane=%s exit=%d status=%s end=%s secs=%.1f id=%s" % (lane, code, status, now_iso(), secs,
                                                                              run_id)
        log.write(((b"" if last_byte == b"\n" else b"\n") + end.encode("utf-8") + b"\n"))
        log.close()
        ledger(cfg, {"event": "end", "id": run_id, "lane": lane, "exit": code, "status": status, "end": now_iso(),
                     "secs": round(secs, 1)})
    if status == "killed":
        say("status killed: the run died for memory; it is not a failure: run it again, alone")
    say("done: exit %d (%s) after %.1f s; log %s" % (code, status, secs, os.path.abspath(log_path)))
    return code


def do_run(cfg, lane, suite, cmd, log_path, wait_min):
    slot = SUITE if suite else lane
    lane = SUITE if suite else lane
    if not cmd:
        say("no command: put it after --, e.g. hc_run.py --lane hc-fight -- py -3.12 tools/smoke.py --quick --only x")
        return EXIT_USAGE
    if not suite and is_whole_suite(cmd):
        say("refused: that is a whole-suite command (smoke.py without --only, or run_checks.sh without --only / "
            "--static). The whole suite runs only alone: hc_run.py --suite -- ... (the integrator only)")
        return EXIT_USAGE
    os.makedirs(cfg.slots, exist_ok=True)
    run_id = secrets.token_hex(6)
    if log_path:
        log_path = os.path.abspath(log_path)
        if os.path.exists(log_path):
            say("refused: the log %s already exists (logs are evidence; pick a new name)" % log_path)
            return EXIT_USAGE
        parent = os.path.dirname(log_path)
        if parent:
            os.makedirs(parent, exist_ok=True)
    else:
        log_path = default_log(cfg, lane, run_id)

    parent_id, parent_slot = os.environ.get("HC_RUN_ID", ""), os.environ.get("HC_RUN_SLOT", "")
    if parent_id and parent_slot:
        if parent_slot == SUITE or parent_slot == slot:
            say("inside the parent's slot %s (run %s): no new lock" % (parent_slot, parent_id))
            return run_command(cfg, "nested", lane, cmd, log_path, avail_gb(cfg), run_id, parent_id)
        say("refused: this runs inside lane %s's slot (run %s) and asks for %s; one heavy process per lane"
            % (parent_slot, parent_id, slot))
        return EXIT_USAGE

    owner = {"lane": lane, "slot": slot, "id": run_id, "pid": os.getpid(), "pid_ct": proc_create_time(os.getpid()),
             "cmd": join_cmd(cmd), "cwd": os.getcwd(), "log": log_path, "start": now_iso(), "start_epoch": time.time()}
    try:
        avail = wait_for_slot(cfg, slot, lane, owner, wait_min, suite)
    except KeyboardInterrupt:
        release(cfg, slot, run_id)
        say("interrupted while waiting; the command did not run")
        return 130
    if avail is None:
        return EXIT_GAVE_UP
    try:
        return run_command(cfg, slot, lane, cmd, log_path, avail, run_id, "")
    finally:
        release(cfg, slot, run_id)


# ---- status and check-log --------------------------------------------------------------------------------------
def fmt_age(secs):
    secs = int(max(0, secs))
    h, m, s = secs // 3600, secs // 60 % 60, secs % 60
    return ("%dh %dm" % (h, m)) if h else ("%dm %ds" % (m, s))


def do_status(cfg, as_json):
    os.makedirs(cfg.slots, exist_ok=True)
    with Gate(cfg):
        live = sweep(cfg)
    try:
        avail = avail_gb(cfg)
    except OSError:
        avail = -1.0
    lanes = sorted(n for n in live if n != SUITE)
    locks = []
    for n in lanes:
        o = dict(live[n] or {})
        o.setdefault("lane", n)
        locks.append(o)
    suite = live.get(SUITE)
    why = lane_blocker(cfg, "\0", live, avail)
    if as_json:
        print(json.dumps({"slots": cfg.slots, "avail_gb": round(avail, 2), "lane_floor_gb": LANE_FLOOR_GB,
                          "suite_floor_gb": SUITE_FLOOR_GB, "max_lanes": MAX_LANES, "locks": locks, "suite": suite,
                          "new_lane_slot_now": why is None, "why_not": why}, indent=1, sort_keys=True))
        return 0
    print("hc_run status   slots: %s%s" % (cfg.slots, "   (TEST folder)" if cfg.test_mode else ""))
    print("memory available: %.2f GB   (a lane slot needs %.2f, the whole suite %.2f)" % (avail, LANE_FLOOR_GB,
                                                                                      SUITE_FLOOR_GB))
    if suite:
        print("suite.lock: HELD by pid %s, %s since %s (%s): %s" % (
            suite.get("pid"), suite.get("phase", "?"), suite.get("start", "?"),
            fmt_age(time.time() - float(suite.get("start_epoch", time.time()))), suite.get("cmd", "?")))
    else:
        print("suite.lock: none")
    print("lane locks: %d of %d" % (len(lanes), MAX_LANES))
    for o in locks:
        if not o.get("id"):
            print("  %-11s (being written: no owner.json yet)" % o["lane"])
            continue
        child = (", command pid %s" % o["child_pid"]) if o.get("child_pid") else ""
        print("  %-11s pid %s%s, since %s (%s), %.2f GB at start" % (
            o["lane"], o.get("pid"), child, o.get("start", "?"),
            fmt_age(time.time() - float(o.get("start_epoch", time.time()))), float(o.get("avail_gb", 0))))
        print("              cmd: %s" % o.get("cmd", "?"))
        print("              log: %s" % o.get("log", "?"))
    print("a new lane slot now: %s" % ("yes (if its own lock is free)" if why is None else "no: " + why))
    stale = os.path.join(cfg.slots, "stale.log")
    if os.path.exists(stale):
        with open(stale, encoding="utf-8") as fh:
            last = [l.rstrip("\n") for l in fh.readlines()[-3:]]
        print("last stale removals (%s):" % stale)
        for l in last:
            print("  " + (l if len(l) < 200 else l[:197] + "..."))
    return 0


STAMP_RE = re.compile(r"^HC_RUN lane=(?P<lane>\S+) avail=(?P<avail>[0-9.]+)GB start=(?P<start>\S+) id=(?P<id>[0-9a-f]+)"
                      r" slot=(?P<slot>\S+) pid=(?P<pid>\d+)(?P<flags>(?: \w+=\S+)*?) cmd=(?P<cmd>.*)$")
END_RE = re.compile(r"^HC_RUN_END lane=(?P<lane>\S+) exit=(?P<exit>-?\d+) status=(?P<status>\w+) end=(?P<end>\S+)"
                    r" secs=(?P<secs>[0-9.]+) id=(?P<id>[0-9a-f]+)$")


def do_check_log(cfg, path):
    problems = []
    try:
        with open(path, "rb") as fh:
            data = fh.read()
    except OSError as e:
        print("NOT EVIDENCE %s: %s" % (path, e))
        return 1
    lines = [l.rstrip("\r") for l in data.decode("utf-8", "replace").split("\n")]
    while lines and not lines[-1].strip():
        lines.pop()
    start = STAMP_RE.match(lines[0]) if lines else None
    end = END_RE.match(lines[-1]) if len(lines) > 1 else None
    if not start:
        problems.append("the first line is not an HC_RUN stamp")
    if not end:
        problems.append("the last line is not an HC_RUN_END stamp (the run did not finish, or the log was cut)")
    if start and end:
        if start.group("id") != end.group("id"):
            problems.append("the two stamps carry different ids")
        if start.group("lane") != end.group("lane"):
            problems.append("the two stamps name different lanes")
        entries = {}
        try:
            with open(os.path.join(cfg.slots, "runs.log"), encoding="utf-8") as fh:
                for line in fh:
                    try:
                        e = json.loads(line)
                    except ValueError:
                        continue
                    if e.get("id") == start.group("id"):
                        entries[e.get("event")] = e
        except OSError:
            pass
        s, e = entries.get("start"), entries.get("end")
        if not s or not e:
            problems.append("id %s has no start and end in %s" % (start.group("id"), os.path.join(cfg.slots,
                                                                                                   "runs.log")))
        else:
            if s.get("lane") != start.group("lane") or s.get("cmd") != start.group("cmd"):
                problems.append("the start stamp does not match the ledger (lane / command)")
            if "%.2f" % float(s.get("avail_gb", -1)) != start.group("avail"):
                problems.append("the start stamp's memory does not match the ledger")
            if str(e.get("exit")) != end.group("exit") or e.get("status") != end.group("status"):
                problems.append("the end stamp's exit / status does not match the ledger")
    if problems:
        print("NOT EVIDENCE %s:" % path)
        for p in problems:
            print("  - " + p)
        return 1
    print("ok %s: lane=%s exit=%s status=%s avail=%sGB start=%s secs=%s id=%s%s" % (
        path, start.group("lane"), end.group("exit"), end.group("status"), start.group("avail"), start.group("start"),
        end.group("secs"), start.group("id"), " (TEST)" if " test=1" in start.group("flags") else ""))
    print("   cmd=%s" % start.group("cmd"))
    return 0


# ---- main ------------------------------------------------------------------------------------------------------
def main(argv=None):
    argv = list(sys.argv[1:] if argv is None else argv)
    cmd = []
    if "--" in argv:
        i = argv.index("--")
        argv, cmd = argv[:i], argv[i + 1:]
    ap = argparse.ArgumentParser(prog="hc_run.py", formatter_class=argparse.RawDescriptionHelpFormatter,
                                 description="The held-calls slot wrapper (PLAN.md 2.4): runs a heavy command only "
                                             "when its lane's slot and the memory are free, and stamps its log.",
                                 epilog=HELP_EPILOG)
    mode = ap.add_mutually_exclusive_group(required=True)
    mode.add_argument("--lane", metavar="LANE", help="run in this lane's slot: " + ", ".join(KNOWN_LANES))
    mode.add_argument("--suite", action="store_true", help="the whole suite, alone (the integrator only)")
    mode.add_argument("--status", action="store_true", help="list who holds which slot, the memory, stale removals")
    mode.add_argument("--check-log", metavar="FILE", help="is this log evidence? (both stamps, matching the ledger)")
    mode.add_argument("--self-test", action="store_true", help="run tools/test_hc_run.py")
    ap.add_argument("--wait", type=float, default=DEFAULT_WAIT_MIN, metavar="MIN",
                    help="minutes to wait for the slot before exit 75 (default %g)" % DEFAULT_WAIT_MIN)
    ap.add_argument("--log", metavar="FILE", help="the log to tee into (default slots/logs/<lane>_<time>_<id>.log); "
                                                  "must not exist yet")
    ap.add_argument("--json", action="store_true", help="with --status: print JSON")
    args = ap.parse_args(argv)

    if args.self_test:
        return subprocess.call([sys.executable, os.path.join(HERE, "test_hc_run.py")])
    cfg = load_config()
    if args.status:
        return do_status(cfg, args.json)
    if args.check_log:
        return do_check_log(cfg, args.check_log)
    if args.lane is not None and args.lane not in KNOWN_LANES:
        say("unknown lane %r; the lanes are: %s" % (args.lane, ", ".join(KNOWN_LANES)))
        return EXIT_USAGE
    return do_run(cfg, args.lane, args.suite, cmd, args.log, args.wait)


if __name__ == "__main__":
    sys.exit(main())
