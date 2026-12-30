#!/usr/bin/env python3
"""hc_run.py: the held-calls slot wrapper (.superpowers/held-calls/PLAN.md 2.4, wave 0b).

Every heavy run of the held-calls build goes through it, so the PC never runs more heavy processes than its memory
holds. Plain Python 3.12, standard library only (the memory reading is ctypes GlobalMemoryStatusEx on Windows).

    py -3.12 tools/hc_run.py --lane <lane> [--wait MIN] [--log FILE | --log-name NAME] -- <command ...>
    py -3.12 tools/hc_run.py --suite [--wait MIN] [--log FILE | --log-name NAME] -- <command ...>  (integrator only)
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

if os.name == "nt":
    import msvcrt
else:
    import fcntl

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
GATE_WAIT_S = 60.0         # the check-and-take mutex (an OS file lock, freed when its holder dies): wait this long
                           # for it, then count this poll as "busy" and poll again (never break it)
OWNER_TRIES = 40           # owner.json read / write tries (25 ms apart) while another process has it open
RELEASE_WAIT_S = 5.0       # freeing a lock retries this long while another process has its owner.json open
OWNERLESS_STALE_S = 120.0  # a lock folder with no owner.json for 2 min is a crash between mkdir and write
HEARTBEAT_POLLS = 15       # repeat an unchanged wait reason every 15 polls (5 min at 20 s)

KNOWN_LANES = ("integrator", "hc-hud", "hc-pets", "hc-signs", "hc-fight", "hc-windows", "hc-arena", "hc-hatch",
               "hc-cards", "hc-trove", "hc-gate", "hc-saves", "hc-clock", "hc-luck", "hc-obby", "hc-tasks",
               "hc-dock-o1", "hc-dock-o2", "hc-index",  # wave 0c (PLAN.md 2.2 step 2b): the micro-lanes
               "hc-dare", "hc-indexrail", "hc-fold",  # pitch4 (PLAN_pitch4.md): the three follow-up lanes
               "hc-pins",  # PLAN_hc-pins.md: the left minors' pins and the known reds (test-only)
               "hc-small",  # PLAN_hc-small.md: five small held calls (G2, R3, Index rail #1 / #6, hc-fold #8)
               "hc-small2",  # PLAN_hc-small2.md: hc-fold #8 limited to 844x390, sim_tycoon's obby input
               "hc-cards-srv",  # hc-cards' I2 server stage, built on a sister branch (its own slot beside hc-cards' I6)
               "hc-chest",  # the chest money lane (PLAN_hc-chest.md: F15 + the server-only chest secret)
               "hc-obbypay",  # the obby money lane (WAVE_hc-obbypay.md: solo Play again takes the party's note, Token pay measured)
               "hc-obbypay2",  # WAVE_hc-obbypay2.md: owner decisions 53 (a smaller win bonus on Play again wins) and 54 (the 0.7 s guard)
               "hc-lagpad",  # WAVE_hc-lagpad.md: owner decision 59 (an obby pad crossed during a short stall still counts)
               "hc-fountain",  # WAVE_hc-fountain.md: owner decisions 73 and 76 (the home fountain's light and stone, softer)
               "hc-homepads",  # WAVE_hc-homepads.md: owner decisions 74 and 75 (no buy plates on the plots; the Home window builds and upgrades)
               "hc-battle1",  # WAVE_hc-battle1.md: owner decision 66 (the raid is closed after a win until its clock is 0)
               "hc-merge-cards",  # the integrator's merge of hc-cards + hc-chest into held-calls (WAVE_merge_cards.md)
               "hc-pets1",  # WAVE_hc-pets1.md: owner words 68 and 69 (pets keep a small distance, smaller drawn pets in the Dungeon)
               "hc-playbugs1",  # WAVE_hc-playbugs1.md: the owner's playtest bugs of 2026-12-26 (blank signs, the trove sign, the PLAZA sign)
               "hc-build2",  # the one build of owner decision 65 (signs, raid gate, pets)
               "hc-build3",  # WAVE_hc-build3.md: the next build (hc-fountain, hc-homepads, hc-melee-swoop; then hc-pets1)
               "hc-b3review", "hc-b3lists",  # ... its reviewer and its joint lists, in worktrees of their own
               "hc-melee-film",  # PLAN_melee1.md 4.1: the offline melee film tool (tools only, nothing in src)
               "hc-melee-fix",  # WAVE_hc-melee-fix.md: owner decision 70 (the melee attack's plain bugs, PLAN_melee1.md section 2)
               "hc-melee-proto",  # PLAN_melee1.md 3.2 to 3.6 and 4.3: three looks of the melee attack as prototypes, filmed
               "hc-melee-swoop",  # WAVE_hc-melee-swoop.md: owner decision 79 (Swoop is the one melee look)
               "hc-platesnote",  # WAVE_hc-platesnote.md: owner decision 82 (one message, one time: the plates are gone)
               "hc-small3",  # WAVE_hc-small3.md: the small-fixes lane (row-end reserve, READY line, chest check gaps, end stamp)
               "hc-hud2",  # WAVE_hc-hud2.md: owner decisions 84 and 85 (the boss line, the smaller foot card at the very bottom)
               "hc-hud3",  # WAVE_hc-hud3.md: owner decisions 88 to 90 (no plank, the lighter walking screen, the ring of keys, health over the head)
               "hc-pc", "hc-pcfight", "hc-pcmenu")  # WAVE_hc-pc.md: owner decisions 91 and 92 (the round keys on a PC: the shared key tag; the fight part; the walking menu part)
SUITE = "suite"
GB = 1024.0 ** 3

# Windows NTSTATUS codes (as unsigned exit codes) that mean the process ran out of memory; plus text a Python /
# Lua process prints when it does. A run with one of these is "killed", not "failed": run it again, alone (2.4.7).
OOM_EXIT_CODES = (0xC0000017, 0xC000012D)  # STATUS_NO_MEMORY, STATUS_COMMITMENT_LIMIT
OOM_TEXT = (b"MemoryError", b"not enough memory", b"out of memory", b"Out of memory")
# (hc-small3) a FAIL line as the tools print one (smoke / save_roundtrip / battle_hud "  FAIL  ", look_pins "    FAIL  ",
# "FAIL x", "FAILED: x"), or smoke's summary with failures. A command that exits 0 after printing one ends
# "status=fail_lines" (a list run through a watchdog or a shell loop exits 0 with failures inside), never "status=ok"
FAIL_LINE_RE = re.compile(rb"^[ \t]*FAIL(?:ED)?(?:[ \t:\r]|$)")
FAIL_SUM_RE = re.compile(rb"^[ \t]*smoke test: \d+ passed, ([1-9]\d*) failed")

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
               running. A whole-suite command (smoke.py without --only, with or without --mesh; run_checks.sh
               without --only / --static) is refused under --lane: it runs only through --suite. The lane form of a
               mesh run is smoke.py --quick --mesh --only <names>.
  --suite      the integrator only. Makes suite.lock at once (from then on no slot starts), waits until no lane
               lock is left and 3.9 GB is available (3.4 + 0.5; while short it prints the five largest processes),
               and keeps the lock until the command ends. It never closes Studio or any other app: if memory stays
               short, the integrator asks the owner (sleep mode: "Questions for the morning").

  locks        .superpowers/held-calls/slots/<lane>.lock/owner.json in the main checkout (found through git, or
               the worktree's .git file without git, so every worktree shares one set; if neither finds the main
               checkout it refuses with exit 2): lane, PIDs and their start times, command, start, memory at start.
               The lock is held until the command has ended, whatever happens to the wrapper's own stdout (a reader
               that leaves early, e.g. "| head", only stops the echo; the log keeps everything).
  stale locks  a lock whose wrapper and command PIDs are both gone (or reused: the start time differs), or a lock
               folder with no owner.json for 2 min, is removed at the next poll (or --status) and noted in
               slots/stale.log. An owner.json that cannot be read this poll counts as a live lock. The wrapper
               never kills a process.

the logs:
  --log FILE       relative to the current folder (in a lane worktree that is the worktree, NOT the main
                   checkout's evidence folder the integrator reads).
  --log-name NAME  a plain file name: <main checkout>/.superpowers/held-calls/evidence/<lane>/NAME (suite runs:
                   evidence/suite/NAME). Use this for gate evidence. Either way the file must not exist yet.
  The command's stderr is merged into its stdout (one stream in the log). The wrapper sets PYTHONUNBUFFERED=1 and
  PYTHONIOENCODING=utf-8 for it (unless already set), so a Python command keeps its out / err order. The wrapper
  itself needs no PYTHONIOENCODING: it prints UTF-8, and a character its stdout cannot encode becomes a backslash
  escape, never an error (the main checkout's path holds a Hebrew folder name).

the stamps (a gate log without both is not evidence):
  first line   HC_RUN lane=<lane> avail=<x.xx>GB start=<iso time> id=<12 hex> slot=<lock> pid=<n> cmd=<command>
  last line    HC_RUN_END lane=<lane> exit=<code> status=ok|failed|killed|interrupted|fail_lines end=<iso> secs=<n>
               id=<hex>
  Each run is also written to slots/runs.log (start and end, JSON lines). --check-log FILE checks that both stamps
  are there, agree with each other and match the ledger entry of that id (exit 0 = valid stamps, 1 = not
  evidence); it prints the command's exit code. status=killed means the run died for memory: run it again, alone.
  status=fail_lines: the command exited 0 but printed FAIL lines (a line starting "FAIL" / "FAILED", after spaces, or
  smoke's "smoke test: N passed, M failed" with M > 0): the exit code is still the command's own; read the FAIL lines.

exit codes: the command's own exit code (Windows crash codes such as 0xC0000005 too); 75 = waited --wait minutes
and did not run; 2 = usage (unknown lane, no command, a whole-suite command under --lane, the log file already
exists, a bad --log-name, no main checkout found, a second lane inside a slot, a parent slot that does not hold the
claimed id); 130 = interrupted while waiting. The end stamp is the source of truth for the command's exit code.

a command started by hc_run that calls hc_run again for the same slot (or anything inside --suite) runs inside the
parent's slot (stamp nested=<parent id>), at any depth; the parent's lock must exist and carry that id.
Asking for a different lane inside a lane's slot is refused.

examples:
  py -3.12 tools/hc_run.py --lane hc-fight -- py -3.12 tools/smoke.py --quick --only hc_pay_same
  py -3.12 tools/hc_run.py --lane hc-fight --log-name gate1.log -- py -3.12 tools/smoke.py --quick --only a,b,c
      (writes <main checkout>/.superpowers/held-calls/evidence/hc-fight/gate1.log)
  py -3.12 tools/hc_run.py --lane hc-pets -- py -3.12 tools/smoke.py --quick --mesh --only pet_a,pet_b
  py -3.12 tools/hc_run.py --lane integrator -- py -3.12 tools/look_pins.py
  py -3.12 tools/hc_run.py --suite --log-name W1_smoke.log -- py -3.12 tools/smoke.py --quick
  py -3.12 tools/hc_run.py --status
  py -3.12 tools/hc_run.py --check-log "<main checkout>/.superpowers/held-calls/evidence/hc-fight/gate1.log"
"""


# ---- where the slots live --------------------------------------------------------------------------------------
def _read_text(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


def _main_checkout_from_dotgit(start):
    """The main checkout found by reading .git without git: a .git folder is the main checkout itself; a .git file
    ("gitdir: <main>/.git/worktrees/<name>") leads through that folder's commondir file to <main>/.git. None when
    the first .git found up the tree does not lead to an existing git folder."""
    d = os.path.abspath(start)
    while True:
        dotgit = os.path.join(d, ".git")
        if os.path.isdir(dotgit):
            return d
        if os.path.isfile(dotgit):
            try:
                m = re.search(r"^\s*gitdir:\s*(.+?)\s*$", _read_text(dotgit), re.M)
                if not m:
                    return None
                gitdir = m.group(1)
                gitdir = gitdir if os.path.isabs(gitdir) else os.path.join(d, gitdir)
                if not os.path.isdir(gitdir):
                    return None
                common = gitdir
                cfile = os.path.join(gitdir, "commondir")
                if os.path.isfile(cfile):
                    c = _read_text(cfile).strip()
                    common = c if os.path.isabs(c) else os.path.join(gitdir, c)
                common = os.path.normpath(common)
                return os.path.dirname(common) if os.path.isdir(common) else None
            except (OSError, ValueError):
                return None
        parent = os.path.dirname(d)
        if parent == d:
            return None
        d = parent


def real_slots_dir(start=HERE, git="git"):
    """The main checkout's .superpowers/held-calls/slots (git's common dir, so every worktree finds the same; the
    .git file when git cannot answer). None when neither finds the main checkout: the caller refuses (fail closed),
    it never falls back to a private lock set in this worktree."""
    top = None
    try:
        res = subprocess.run([git, "-C", start, "rev-parse", "--path-format=absolute", "--git-common-dir"],
                             capture_output=True, timeout=30)
        if res.returncode == 0:
            common = res.stdout.decode("utf-8").strip()
            if common:
                top = os.path.dirname(os.path.normpath(common))
    except (OSError, subprocess.SubprocessError, UnicodeDecodeError):
        top = None
    if not top:
        top = _main_checkout_from_dotgit(start)
    if not top:
        return None
    return os.path.normcase(os.path.abspath(os.path.join(top, ".superpowers", "held-calls", "slots")))


class NoMainCheckout(Exception):
    pass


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
    if not slots and real is None:
        raise NoMainCheckout("refused: cannot find the main checkout (git gave no common dir and no .git file leads "
                             "to one), so the shared slots folder is unknown. Run from a Nimbus checkout or worktree; "
                             "a private lock set would not enforce the rule")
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


UNREADABLE = "unreadable"  # read_owner: owner.json is there but could not be read (open elsewhere, or bad JSON)


def read_owner(lockdir, tries=1):
    """The owner dict; None only when owner.json does not exist; UNREADABLE when it exists but cannot be read now
    (another process has it open, or it is not valid JSON). Never mistake an unreadable owner for a missing one: a
    missing owner on an old folder makes it stale, an unreadable one is a live lock."""
    for i in range(max(1, tries)):
        try:
            with open(os.path.join(lockdir, "owner.json"), encoding="utf-8") as fh:
                data = json.load(fh)
            if isinstance(data, dict):
                return data
        except FileNotFoundError:
            return None
        except (OSError, ValueError):
            pass
        if i + 1 < tries:
            time.sleep(0.025)
    return UNREADABLE


def write_owner(lockdir, owner, tries=OWNER_TRIES):
    """Write owner.json atomically (temp file + replace). On Windows the replace fails while another process has
    owner.json open (a sweep or --status reading it), so it retries; returns False when it could not."""
    tmp = os.path.join(lockdir, "owner.json.tmp")
    for i in range(max(1, tries)):
        try:
            with open(tmp, "w", encoding="utf-8") as fh:
                json.dump(owner, fh, indent=1)
            os.replace(tmp, os.path.join(lockdir, "owner.json"))
            return True
        except PermissionError:
            time.sleep(0.025)
        except OSError:
            return False
    return False


def _discard(path, tag):
    """Remove a lock folder: first rename it away (atomic, so its name is free at once and no later retry can hit a
    new lock of the same name), then delete the renamed folder. Returns True when the name is free."""
    trash = "%s.%s-%s" % (path, tag, secrets.token_hex(4))
    try:
        os.rename(path, trash)
    except FileNotFoundError:
        return True
    except OSError:
        return not os.path.exists(path)
    shutil.rmtree(trash, ignore_errors=True)
    return True


def note_stale(cfg, name, reason, owner, notes):
    line = "%s removed stale %s.lock (%s) owner=%s\n" % (now_iso(), name, reason, json.dumps(owner, sort_keys=True))
    with open(os.path.join(cfg.slots, "stale.log"), "a", encoding="utf-8") as fh:
        fh.write(line)
    notes.append("removed stale %s.lock (%s); noted in %s" % (name, reason, os.path.join(cfg.slots, "stale.log")))


def stale_reason(lockdir, owner):
    if owner is UNREADABLE:
        return None  # cannot read it this poll: treat it as live, look again at the next poll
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


def sweep(cfg, notes=None):
    """Remove stale locks (noted in stale.log) and return {name: owner} of the live ones (an owner may be None for
    a young folder whose owner.json is being written). It prints nothing: the messages go to `notes`, which the
    caller prints after leaving the mutex (a blocked stdout must never hold the mutex)."""
    notes = [] if notes is None else notes
    live = {}
    try:
        names = os.listdir(cfg.slots)
    except OSError:
        return live
    for entry in sorted(names):
        if ".lock.rel-" in entry or ".lock.stale-" in entry:
            shutil.rmtree(os.path.join(cfg.slots, entry), ignore_errors=True)  # leftovers of a removal
            continue
        if not entry.endswith(".lock") or entry.startswith("_"):
            continue
        name = entry[:-5]
        lockdir = os.path.join(cfg.slots, entry)
        if not os.path.isdir(lockdir):
            continue
        owner = read_owner(lockdir)
        reason = stale_reason(lockdir, owner)
        if reason:
            if _discard(lockdir, "stale"):
                note_stale(cfg, name, reason, owner, notes)
                continue
        if owner is UNREADABLE:
            owner = {"lane": name, "unreadable": True}
        live[name] = owner
    return live


class GateBusy(Exception):
    pass


def _lock_file(fh):
    fh.seek(0)
    if os.name == "nt":
        msvcrt.locking(fh.fileno(), msvcrt.LK_NBLCK, 1)
    else:
        fcntl.flock(fh.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)


def _unlock_file(fh):
    fh.seek(0)
    if os.name == "nt":
        msvcrt.locking(fh.fileno(), msvcrt.LK_UNLCK, 1)
    else:
        fcntl.flock(fh.fileno(), fcntl.LOCK_UN)


class Gate(object):
    """The short mutex around check-and-take, so two wrappers cannot both pass the ceiling or the settle window.
    It is an OS lock on one byte of slots/_gate.lck (msvcrt.locking / flock): the system frees it when its holder
    dies, so it never goes stale and is never broken by another wrapper; nothing is created or deleted, so there is
    no delete-pending folder to trip over on Windows. Held only for the check-and-take (no printing inside)."""

    def __init__(self, cfg, wait_s=GATE_WAIT_S):
        self.path = os.path.join(cfg.slots, "_gate.lck")
        self.wait_s = wait_s
        self.fh = None

    def __enter__(self):
        deadline = time.time() + self.wait_s
        while True:
            fh = None
            try:
                fh = open(self.path, "a+b")
                _lock_file(fh)
                self.fh = fh
                return self
            except OSError:
                if fh is not None:
                    fh.close()
            if time.time() > deadline:
                raise GateBusy("the check-and-take mutex %s stayed busy for %d s" % (self.path, self.wait_s))
            time.sleep(0.02)

    def __exit__(self, *exc):
        fh, self.fh = self.fh, None
        if fh is not None:
            try:
                _unlock_file(fh)
            except OSError:
                pass
            fh.close()


def take(cfg, name, owner):
    """Atomic mkdir; returns False when the lock exists (or its name is still being freed: Windows gives
    PermissionError for a folder whose removal is pending), or when its owner.json could not be written."""
    lockdir = lock_path(cfg, name)
    try:
        os.mkdir(lockdir)
    except (FileExistsError, PermissionError):
        return False
    if write_owner(lockdir, owner):
        return True
    _discard(lockdir, "rel")
    return False


def release(cfg, name, run_id):
    """Free our own lock (only when its owner.json carries our id). Retries while another process has the owner
    open; renaming it away first means a retry can never remove a newer lock of the same name."""
    lockdir = lock_path(cfg, name)
    deadline = time.time() + RELEASE_WAIT_S
    owner = read_owner(lockdir, tries=OWNER_TRIES)
    if not (isinstance(owner, dict) and owner.get("id") == run_id):
        return
    while True:
        try:
            os.rename(lockdir, "%s.rel-%s" % (lockdir, run_id))
            shutil.rmtree("%s.rel-%s" % (lockdir, run_id), ignore_errors=True)
            return
        except FileNotFoundError:
            return
        except OSError:
            if time.time() > deadline:
                say("could not free %s (another process keeps its owner.json open); it is stale once this wrapper "
                    "has ended and the next poll clears it" % lockdir)
                return
            time.sleep(0.02)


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
_STDOUT = {"ok": True}


def _stdout_gone():
    """The reader of our stdout has left (e.g. `| head`): stop echoing, keep running and keep writing the log."""
    _STDOUT["ok"] = False
    try:
        sys.stdout = open(os.devnull, "w", encoding="utf-8")
    except OSError:
        pass


def safe_streams():
    """Make our own stdout / stderr able to print any text (the main checkout sits under a Hebrew folder name, and a
    piped stdout without PYTHONIOENCODING is the ANSI code page): UTF-8 unless PYTHONIOENCODING names an encoding,
    and never an error for a character the encoding lacks (backslash escapes instead)."""
    for stream in (sys.stdout, sys.stderr):
        try:
            if os.environ.get("PYTHONIOENCODING", "").split(":")[0].strip():
                stream.reconfigure(errors="backslashreplace")
            else:
                stream.reconfigure(encoding="utf-8", errors="backslashreplace")
        except (AttributeError, OSError, ValueError, LookupError):
            pass


def emit(text):
    if not _STDOUT["ok"]:
        return
    try:
        try:
            sys.stdout.write(text)
        except UnicodeEncodeError:
            # a character this stdout cannot encode is not a reader that left: write it again, escaped
            enc = getattr(sys.stdout, "encoding", None) or "ascii"
            sys.stdout.write(text.encode(enc, "backslashreplace").decode(enc, "replace"))
        sys.stdout.flush()
    except (OSError, ValueError):
        _stdout_gone()


def echo_bytes(chunk):
    if not _STDOUT["ok"]:
        return
    try:
        buf = sys.stdout.buffer
        buf.write(chunk)
        buf.flush()
    except (OSError, ValueError, AttributeError):
        _stdout_gone()


def say(msg):
    emit("[hc_run] " + msg + "\n")


def join_cmd(cmd):
    return subprocess.list2cmdline(cmd) if os.name == "nt" else " ".join(shlex.quote(c) for c in cmd)


def one_line(text):
    """The command as the stamp shows it: CR and LF escaped, so a multi-line argument keeps the stamp one line."""
    return (text or "").replace("\r", "\\r").replace("\n", "\\n")


def shown_cmd(cmd):
    return one_line(join_cmd(cmd))


def ledger(cfg, entry):
    line = json.dumps(entry, sort_keys=True) + "\n"
    for i in range(OWNER_TRIES):
        try:
            with open(os.path.join(cfg.slots, "runs.log"), "a", encoding="utf-8") as fh:
                fh.write(line)
            return True
        except PermissionError:
            time.sleep(0.025)
    say("could not write %s; --check-log will not accept this run's log" % os.path.join(cfg.slots, "runs.log"))
    return False


def wait_for_slot(cfg, name, lane, owner, wait_min, suite):
    """Take the slot or give up. Returns the memory available when taken, None when it gave up. Nothing is
    printed while the mutex is held: messages are collected and printed after it is left."""
    deadline = time.time() + max(0.0, wait_min) * 60.0
    last, polls = None, 0
    phase_suite_lock = False
    while True:
        msgs, taken = [], None
        try:
            with Gate(cfg):
                live = sweep(cfg, msgs)
                avail = avail_gb(cfg)
                if suite:
                    if not phase_suite_lock:
                        if SUITE in live:
                            why = "suite.lock is held by another suite run (pid %s)" % (live[SUITE] or {}).get("pid")
                        else:
                            owner["phase"] = "waiting"
                            if take(cfg, SUITE, owner):
                                phase_suite_lock = True
                                msgs.append("took suite.lock: no new slot starts from now on")
                                live[SUITE] = owner
                                why = suite_blocker(live, avail)
                            else:
                                why = "suite.lock could not be made a moment ago"
                    else:
                        why = suite_blocker(live, avail)
                    if phase_suite_lock and why is None:
                        owner["phase"] = "running"
                        owner["avail_gb"] = round(avail, 2)
                        owner["start"], owner["start_epoch"] = now_iso(), time.time()
                        write_owner(lock_path(cfg, SUITE), owner)  # best effort: the lock is ours either way
                        taken = avail
                else:
                    why = lane_blocker(cfg, lane, live, avail)
                    if why is None:
                        owner["avail_gb"] = round(avail, 2)
                        owner["start"], owner["start_epoch"] = now_iso(), time.time()
                        if take(cfg, name, owner):
                            taken = avail
                        else:
                            why = "%s.lock was taken (or was still being freed) a moment ago" % name
        except GateBusy as e:
            why = str(e)
        for m in msgs:
            say(m)
        if taken is not None:
            return taken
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
        emit("           %6.2f GB  %s (pid %s)\n" % (gb, proc, pid))


def default_log(cfg, lane, run_id):
    folder = os.path.join(cfg.slots, "logs")
    os.makedirs(folder, exist_ok=True)
    return os.path.join(folder, "%s_%s_%s.log" % (lane, datetime.datetime.now().strftime("%Y%m%d-%H%M%S"), run_id[:6]))


def evidence_dir(cfg):
    """<main checkout>/.superpowers/held-calls/evidence (the slots folder's sibling; in a test, the test folder's)."""
    return os.path.join(os.path.dirname(cfg.slots), "evidence")


def bad_log_name(name):
    if not name or name in (".", "..") or name != os.path.basename(name):
        return True
    return any(c in name for c in "/\\:") or name != name.strip()


def classify(code, interrupted, tail, fail_lines=0):
    if interrupted:
        return "interrupted"
    if code == 0:
        return "fail_lines" if fail_lines > 0 else "ok"
    if (code & 0xFFFFFFFF) in OOM_EXIT_CODES or code in (-9,) or any(t in tail for t in OOM_TEXT):
        return "killed"
    return "failed"


def wait_proc(proc):
    """proc.wait() that a Ctrl+C cannot cut short (the command gets the Ctrl+C itself). Returns (code, interrupted)."""
    interrupted = False
    while True:
        try:
            return proc.wait(), interrupted
        except KeyboardInterrupt:
            interrupted = True


def record_child(cfg, slot, run_id, proc):
    """Add the command's PID to owner.json (so a lock whose wrapper died while its command runs stays live). Best
    effort: if owner.json stays busy, the lock still holds through the wrapper's own PID."""
    lockdir = lock_path(cfg, slot)
    owner = read_owner(lockdir, tries=OWNER_TRIES)
    if isinstance(owner, dict) and owner.get("id") == run_id:
        owner["child_pid"], owner["child_ct"] = proc.pid, proc_create_time(proc.pid)
        if not write_owner(lockdir, owner):
            say("note: owner.json stayed busy, the command's pid is not in it (the lock still holds)")


def run_command(cfg, slot, lane, cmd, log_path, avail, run_id, nested_parent, env_slot, env_id):
    """Run cmd, tee its output to the log between the two stamps; return the command's exit code. Whatever the
    wrapper's own stdout does, it returns only after the command has ended, and the end stamp carries the
    command's real exit code (the slot is freed by the caller after this returns)."""
    t0 = time.time()
    shown = shown_cmd(cmd)
    stamp = "HC_RUN lane=%s avail=%.2fGB start=%s id=%s slot=%s pid=%d" % (lane, avail, now_iso(), run_id, slot,
                                                                          os.getpid())
    if nested_parent:
        stamp += " nested=%s" % nested_parent
    if cfg.test_mode:
        stamp += " test=1"
    stamp += " cmd=%s" % shown
    try:
        log = open(log_path, "xb")  # exclusive: a log is evidence and is never overwritten
    except OSError as e:
        say("refused: could not make the log %s (%s); logs are evidence and are never overwritten" % (log_path, e))
        return EXIT_USAGE
    ledger(cfg, {"event": "start", "id": run_id, "lane": lane, "slot": slot, "avail_gb": round(avail, 2),
                 "cmd": shown, "cwd": os.getcwd(), "log": os.path.abspath(log_path), "start": now_iso(),
                 "nested": nested_parent or ""})
    env = dict(os.environ)
    env.setdefault("PYTHONIOENCODING", "utf-8")
    env.setdefault("PYTHONUNBUFFERED", "1")  # stderr is merged into stdout: keep a Python command's order
    env["HC_RUN_ID"], env["HC_RUN_SLOT"], env["HC_RUN_LANE"] = env_id, env_slot, lane
    st = {"tail": b"", "last": b"\n", "log_ok": True, "part": b"", "fails": 0, "sum_fails": 0}

    def count_fails(chunk, final=False):
        """(hc-small3) count the command's FAIL lines across reads (a line can be cut between two chunks); smoke's
        "N failed" summary counts only where no FAIL line was printed (st["fails"] then reads it)."""
        lines = (st["part"] + chunk).split(b"\n")
        st["part"] = b"" if final else lines.pop()
        for l in lines:
            if FAIL_LINE_RE.match(l):
                st["lines"] = st.get("lines", 0) + 1
            m = FAIL_SUM_RE.match(l)
            if m:
                st["sum_fails"] = max(st["sum_fails"], int(m.group(1)))
        st["fails"] = st.get("lines", 0) or st["sum_fails"]

    def keep(chunk, echo):
        if st["log_ok"]:
            try:
                log.write(chunk)
            except (OSError, ValueError) as e:
                st["log_ok"] = False
                say("could not write the log (%s): this run is not evidence; the command runs on" % e)
        if echo:
            echo_bytes(chunk)
        st["tail"] = (st["tail"] + chunk)[-4096:]
        st["last"] = chunk[-1:]

    keep((stamp + "\n").encode("utf-8"), False)
    st["last"] = b"\n"
    try:
        log.flush()
    except OSError:
        pass
    say("running in slot %s (%.2f GB available): %s" % (slot, avail, shown))
    say("log: %s" % os.path.abspath(log_path))
    status, code, proc, interrupted, waited = "failed", 1, None, False, False
    try:
        try:
            proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env)
        except (OSError, ValueError) as e:
            keep(("[hc_run] could not start the command: %s\n" % e).encode("utf-8"), True)
            code, status = 127, "failed"
        if proc is not None:
            if slot != "nested":
                record_child(cfg, slot, run_id, proc)
            while True:
                try:
                    chunk = proc.stdout.read1(65536)
                except KeyboardInterrupt:
                    interrupted = True
                    continue
                if not chunk:
                    break
                keep(chunk, True)
                count_fails(chunk)
            code, intr = wait_proc(proc)
            waited = True
            count_fails(b"", final=True)
            status = classify(code, interrupted or intr, st["tail"], st["fails"])
    except KeyboardInterrupt:
        interrupted = True
    except Exception as e:  # a fault of the wrapper itself: the command still holds the slot, see below
        say("wrapper error while the command runs (%s: %s); it keeps the slot until the command ends"
            % (type(e).__name__, e))
    finally:
        if proc is not None and not waited:
            # left the loop early: drain the command into the log and wait for its real end before the end stamp
            while True:
                try:
                    chunk = proc.stdout.read1(65536)
                except KeyboardInterrupt:
                    interrupted = True
                    continue
                except (OSError, ValueError):
                    break
                if not chunk:
                    break
                keep(chunk, False)
                count_fails(chunk)
            code, intr = wait_proc(proc)
            count_fails(b"", final=True)
            status = classify(code, interrupted or intr, st["tail"], st["fails"])
        secs = time.time() - t0
        end = "HC_RUN_END lane=%s exit=%d status=%s end=%s secs=%.1f id=%s" % (lane, code, status, now_iso(), secs,
                                                                              run_id)
        keep(((b"" if st["last"] == b"\n" else b"\n") + end.encode("utf-8") + b"\n"), False)
        try:
            log.close()
        except OSError:
            pass
        ledger(cfg, {"event": "end", "id": run_id, "lane": lane, "exit": code, "status": status, "end": now_iso(),
                     "secs": round(secs, 1), "fail_lines": st["fails"]})
    if status == "killed":
        say("status killed: the run died for memory; it is not a failure: run it again, alone")
    if status == "fail_lines":
        say("status fail_lines: the command exited 0 but printed %d FAIL line(s): read them in the log" % st["fails"])
    say("done: exit %d (%s) after %.1f s; log %s" % (code, status, secs, os.path.abspath(log_path)))
    return code


def do_run(cfg, lane, suite, cmd, log_path, wait_min, log_name=None):
    slot = SUITE if suite else lane
    lane = SUITE if suite else lane
    if not cmd:
        say("no command: put it after --, e.g. hc_run.py --lane hc-fight -- py -3.12 tools/smoke.py --quick --only x")
        return EXIT_USAGE
    if not suite and is_whole_suite(cmd):
        say("refused: that is a whole-suite command (smoke.py without --only, with or without --mesh; or "
            "run_checks.sh without --only / --static). The whole suite runs only alone: hc_run.py --suite -- ... "
            "(the integrator only). The lane forms: smoke.py --quick --only <names>, "
            "smoke.py --quick --mesh --only <names>")
        return EXIT_USAGE
    if log_path and log_name:
        say("refused: --log and --log-name together; pick one")
        return EXIT_USAGE
    if log_name is not None:
        if bad_log_name(log_name):
            say("refused: --log-name takes a plain file name (no folder, no '..'): %r" % log_name)
            return EXIT_USAGE
        log_path = os.path.join(evidence_dir(cfg), lane, log_name)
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
            powner = read_owner(lock_path(cfg, parent_slot), tries=OWNER_TRIES)
            if not (isinstance(powner, dict) and powner.get("id") == parent_id):
                say("refused: HC_RUN_ID=%s and HC_RUN_SLOT=%s claim a parent slot, but %s carries no such id; "
                    "a nested run needs its parent's live lock" % (parent_id, parent_slot,
                                                                   lock_path(cfg, parent_slot)))
                return EXIT_USAGE
            say("inside the parent's slot %s (run %s): no new lock" % (parent_slot, parent_id))
            return run_command(cfg, "nested", lane, cmd, log_path, avail_gb(cfg), run_id, parent_id,
                               parent_slot, parent_id)
        say("refused: this runs inside lane %s's slot (run %s) and asks for %s; one heavy process per lane"
            % (parent_slot, parent_id, slot))
        return EXIT_USAGE

    owner = {"lane": lane, "slot": slot, "id": run_id, "pid": os.getpid(), "pid_ct": proc_create_time(os.getpid()),
             "cmd": shown_cmd(cmd), "cwd": os.getcwd(), "log": log_path, "start": now_iso(),
             "start_epoch": time.time()}
    try:
        avail = wait_for_slot(cfg, slot, lane, owner, wait_min, suite)
    except KeyboardInterrupt:
        release(cfg, slot, run_id)
        say("interrupted while waiting; the command did not run")
        return 130
    if avail is None:
        return EXIT_GAVE_UP
    try:
        return run_command(cfg, slot, lane, cmd, log_path, avail, run_id, "", slot, run_id)
    finally:
        release(cfg, slot, run_id)


# ---- status and check-log --------------------------------------------------------------------------------------
def fmt_age(secs):
    secs = int(max(0, secs))
    h, m, s = secs // 3600, secs // 60 % 60, secs % 60
    return ("%dh %dm" % (h, m)) if h else ("%dm %ds" % (m, s))


def do_status(cfg, as_json):
    os.makedirs(cfg.slots, exist_ok=True)
    notes = []
    try:
        with Gate(cfg):
            live = sweep(cfg, notes)
    except GateBusy as e:
        print("hc_run status: %s; try again" % e)
        return 1
    for m in notes:
        say(m)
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
        if o.get("unreadable"):
            print("  %-11s (owner.json could not be read this time: counted as live)" % o["lane"])
            continue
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
            if s.get("lane") != start.group("lane") or one_line(s.get("cmd")) != start.group("cmd"):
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
    safe_streams()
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
    ap.add_argument("--log", metavar="FILE", help="the log to tee into, relative to the current folder (default "
                                                  "slots/logs/<lane>_<time>_<id>.log); must not exist yet")
    ap.add_argument("--log-name", metavar="NAME", help="a plain file name: the log goes to <main checkout>/"
                                                       ".superpowers/held-calls/evidence/<lane>/NAME (gate evidence); "
                                                       "must not exist yet")
    ap.add_argument("--json", action="store_true", help="with --status: print JSON")
    args = ap.parse_args(argv)

    if args.self_test:
        return subprocess.call([sys.executable, os.path.join(HERE, "test_hc_run.py")])
    try:
        cfg = load_config()
    except NoMainCheckout as e:
        say(str(e))
        return EXIT_USAGE
    if args.status:
        return do_status(cfg, args.json)
    if args.check_log:
        return do_check_log(cfg, args.check_log)
    if args.lane is not None and args.lane not in KNOWN_LANES:
        say("unknown lane %r; the lanes are: %s" % (args.lane, ", ".join(KNOWN_LANES)))
        return EXIT_USAGE
    return do_run(cfg, args.lane, args.suite, cmd, args.log, args.wait, args.log_name)


def os_exit_code(code):
    """The process exit status for `code`. On Windows a code of 2^31 or more (a crash code such as 0xC0000005) is
    passed as its signed value, so the caller sees the same unsigned code (sys.exit would turn it into 0xFFFFFFFF)."""
    try:
        code = int(code)
    except (TypeError, ValueError):
        return 1
    if os.name == "nt":
        code &= 0xFFFFFFFF
        return code - 0x100000000 if code >= 0x80000000 else code
    if code < 0:
        return 128 + min(-code, 127)  # killed by a signal: the shell's convention
    return code if code <= 255 else 255


if __name__ == "__main__":
    _rc = main()
    for _s in (sys.stdout, sys.stderr):
        try:
            _s.flush()
        except (OSError, ValueError):
            pass
    os._exit(os_exit_code(_rc))  # no interpreter shutdown: a closed stdout cannot turn the exit code into 120
