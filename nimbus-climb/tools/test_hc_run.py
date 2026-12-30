#!/usr/bin/env python3
"""Offline self-test of tools/hc_run.py, the held-calls slot wrapper (PLAN.md 2.4). Exit code 0 = all passed.

    py -3.12 tools/test_hc_run.py          (or: py -3.12 tools/hc_run.py --self-test)

Every test runs the real wrapper as a subprocess against a temporary slots folder (HC_RUN_SLOTS), with the memory
reading faked (HC_RUN_FAKE_AVAIL_GB), a short poll and no settle window. The wrapper honours those overrides only
for a folder that is not the real `.superpowers/held-calls/slots` (test_overrides_ignored_for_real_slots), so the
test can never loosen the rule for real runs. Covered: a lock taken and freed, two lanes at once, a lane's lock
held, the 3-lane ceiling, the 60 s settle window, the memory floor faked low, stale locks (dead PID, reused PID,
an owner-less folder), the suite alone (waits for lanes, blocks new slots, its own floor, the five largest
processes), the whole suite refused under --lane, the stamps and --check-log, --status, nested runs.
Review round 1 added: a stdout reader that leaves early (the slot and the real exit code are kept), another process
reading owner.json, 16 wrappers at once on one lane and on six lanes, Windows crash codes, a multi-line argument,
--log-name, finding the main checkout without git and refusing without one, an unreadable owner.json, the out / err
order, a forged parent id, three nested levels, and no printing while the mutex is held.
Review round 2 added: no PYTHONIOENCODING with the slots, the log and an argument under non-ASCII names (the echo,
--status and --check-log all work), and emit() not mistaking a UnicodeEncodeError for a reader that left. The crowd
tests send each wrapper's output to its own file, so no wrapper blocks on a full pipe while holding a lock.
Wave 0c added: the three micro-lane names (hc-dock-o1, hc-dock-o2, hc-index) are in KNOWN_LANES and each runs.
hc-small3 added: a command that exits 0 but printed FAIL lines (smoke / look_pins / battle_hud / save_roundtrip form, or
smoke's "N failed" summary) ends "exit=0 status=fail_lines", never "status=ok", also with the line cut across two reads;
a FAIL inside a line or "0 failed" keeps ok; a non-zero exit keeps "failed"; --check-log takes the new stamp.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
SCRIPT = os.path.join(HERE, "hc_run.py")
PY = sys.executable

WAIT_FOR_FILE = "import os,sys,time\nwhile not os.path.exists(sys.argv[1]): time.sleep(0.05)\n"
TOUCH = "import sys\nopen(sys.argv[1], 'w').write('ran')\n"


def read(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


def write(path, text):
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(text)


def load_module():
    import hc_run  # noqa: E402  (imported late so a missing tool is a red test, not an import crash)
    return hc_run


class HcRunTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="hc_run_test_")
        self.slots = os.path.join(self.tmp, "slots")
        self.holders = []

    def tearDown(self):
        for proc, release in self.holders:
            if proc.poll() is None:
                open(release, "w").close()
                try:
                    proc.communicate(timeout=20)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.communicate()
            if proc.stdout and not proc.stdout.closed:
                proc.stdout.close()
        shutil.rmtree(self.tmp, ignore_errors=True)

    # ---- helpers -------------------------------------------------------------------------------------------
    def env(self, **extra):
        env = dict(os.environ)
        for key in list(env):
            if key.startswith("HC_RUN_") or key == "PYTHONUNBUFFERED":
                del env[key]
        env.update({"HC_RUN_SLOTS": self.slots, "HC_RUN_FAKE_AVAIL_GB": "8", "HC_RUN_POLL_S": "0.1",
                    "HC_RUN_SETTLE_S": "0", "PYTHONIOENCODING": "utf-8"})
        env.update({k: str(v) for k, v in extra.items()})
        return env

    def run_hc(self, args, timeout=60, **env):
        res = subprocess.run([PY, SCRIPT] + args, env=self.env(**env), capture_output=True, timeout=timeout)
        res.out = res.stdout.decode("utf-8", "replace") + res.stderr.decode("utf-8", "replace")
        return res

    def path(self, name):
        return os.path.join(self.tmp, name)

    def hold(self, slot_args, tag, **env):
        """Start a wrapper that holds its slot until the test releases it; return when the command runs."""
        release = self.path("release_" + tag)
        started = self.path("started_" + tag)
        code = "import os,sys,time\nopen(sys.argv[2],'w').close()\n" \
               "while not os.path.exists(sys.argv[1]): time.sleep(0.05)\n"
        proc = subprocess.Popen([PY, SCRIPT] + slot_args + ["--wait", "0.5", "--", PY, "-c", code, release, started],
                                env=self.env(**env), stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        self.holders.append((proc, release))
        deadline = time.time() + 30
        while not os.path.exists(started):
            if proc.poll() is not None:
                self.fail("holder %s exited early: %s" % (tag, proc.stdout.read().decode("utf-8", "replace")))
            if time.time() > deadline:
                self.fail("holder %s never started its command" % tag)
            time.sleep(0.05)
        return proc, release

    def release(self, holder):
        proc, release = holder
        open(release, "w").close()
        out = proc.communicate(timeout=30)[0].decode("utf-8", "replace")
        return proc.returncode, out

    def lock_dir(self, name):
        return os.path.join(self.slots, name + ".lock")

    def write_lock(self, name, owner):
        os.makedirs(self.lock_dir(name), exist_ok=True)
        with open(os.path.join(self.lock_dir(name), "owner.json"), "w", encoding="utf-8") as fh:
            json.dump(owner, fh)

    def dead_pid(self):
        p = subprocess.Popen([PY, "-c", "pass"])
        p.wait()
        return p.pid

    # ---- a lock taken and freed ----------------------------------------------------------------------------
    def test_lane_run_takes_and_frees_lock_with_stamps(self):
        log = self.path("run.log")
        res = self.run_hc(["--lane", "hc-pets", "--log", log, "--", PY, "-c", "print('hello from the command')"])
        self.assertEqual(res.returncode, 0, res.out)
        self.assertIn("hello from the command", res.out)
        self.assertFalse(os.path.exists(self.lock_dir("hc-pets")), "the lock must be freed after the run")
        lines = [l for l in read(log).splitlines() if l.strip()]
        self.assertTrue(lines[0].startswith("HC_RUN lane=hc-pets avail=8.00GB start="), lines[0])
        self.assertIn(" cmd=", lines[0])
        self.assertIn("hello from the command", lines[1])
        self.assertTrue(lines[-1].startswith("HC_RUN_END lane=hc-pets exit=0 status=ok"), lines[-1])
        chk = self.run_hc(["--check-log", log])
        self.assertEqual(chk.returncode, 0, chk.out)
        self.assertIn("exit=0", chk.out)

    # ---- hc-small3: a list with FAIL lines never ends "status=ok" ----------------------------------------------
    def test_fail_lines_with_exit_0_are_not_ok(self):
        log = self.path("faillines.log")
        code = ("print('  ok    a scenario line')\nprint('  FAIL  another line  -- 1 differences')\n"
                "print('smoke test: 1 passed, 1 failed, 0 warnings  (0.1s)')\n")
        res = self.run_hc(["--lane", "hc-pets", "--log", log, "--", PY, "-c", code])
        self.assertEqual(res.returncode, 0, "the command's own exit code is kept: " + res.out)
        last = read(log).splitlines()[-1]
        self.assertTrue(last.startswith("HC_RUN_END lane=hc-pets exit=0 status=fail_lines "), last)
        self.assertNotIn("status=ok", last)
        self.assertIn("fail_lines", res.out)
        chk = self.run_hc(["--check-log", log])
        self.assertEqual(chk.returncode, 0, "the stamps are valid evidence: " + chk.out)
        self.assertIn("exit=0 status=fail_lines", chk.out)
        ends = [json.loads(l) for l in read(os.path.join(self.slots, "runs.log")).splitlines() if '"end"' in l]
        self.assertEqual(ends[-1].get("status"), "fail_lines", ends[-1])
        self.assertEqual(ends[-1].get("fail_lines"), 1, ends[-1])

    def test_fail_line_forms_and_a_cut_line(self):
        cases = [
            ("look_pins", "print('    FAIL  F8 896x414 the level-up')", "fail_lines"),
            ("upload", "print('  FAILED: a thing')", "fail_lines"),
            ("plain", "print('FAIL x')", "fail_lines"),
            ("summary", "print('smoke test: 4719 passed, 45 failed, 8 warnings  (438.8s)')", "fail_lines"),
            ("cut", "import sys,time\nsys.stdout.write('  ok    x\\n  FA'); sys.stdout.flush(); time.sleep(0.4)\n"
                    "sys.stdout.write('IL  y\\n'); sys.stdout.flush()", "fail_lines"),
            ("last_no_newline", "import sys\nsys.stdout.write('  ok    x\\n  FAIL  z')", "fail_lines"),
            ("inside", "print('  ok    no FAIL here, 0 FAIL lines')\nprint('smoke test: 12 passed, 0 failed')", "ok"),
            ("word", "print('FAILSAFE armed')\nprint('  ..    FAIL lines: none')", "ok"),
        ]
        for tag, code, want in cases:
            log = self.path("form_%s.log" % tag)
            res = self.run_hc(["--lane", "hc-pets", "--log", log, "--", PY, "-c", code])
            self.assertEqual(res.returncode, 0, tag + ": " + res.out)
            last = read(log).splitlines()[-1]
            self.assertTrue(last.startswith("HC_RUN_END lane=hc-pets exit=0 status=%s " % want), "%s: %s" % (tag, last))
            self.assertEqual(self.run_hc(["--check-log", log]).returncode, 0, tag)

    def test_fail_lines_with_a_failing_exit_stay_failed(self):
        log = self.path("failexit.log")
        res = self.run_hc(["--lane", "hc-pets", "--log", log, "--", PY, "-c",
                           "import sys\nprint('  FAIL  a line')\nsys.exit(1)"])
        self.assertEqual(res.returncode, 1, res.out)
        last = read(log).splitlines()[-1]
        self.assertTrue(last.startswith("HC_RUN_END lane=hc-pets exit=1 status=failed "), last)

    def test_exit_code_passes_through(self):
        log = self.path("fail.log")
        res = self.run_hc(["--lane", "hc-signs", "--log", log, "--", PY, "-c", "import sys; sys.exit(3)"])
        self.assertEqual(res.returncode, 3, res.out)
        last = read(log).splitlines()[-1]
        self.assertTrue(last.startswith("HC_RUN_END lane=hc-signs exit=3 status=failed"), last)
        chk = self.run_hc(["--check-log", log])
        self.assertEqual(chk.returncode, 0, "the stamps are valid even when the command failed: " + chk.out)
        self.assertIn("exit=3", chk.out)

    def test_default_log_under_slots_logs(self):
        res = self.run_hc(["--lane", "integrator", "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 0, res.out)
        logs = os.listdir(os.path.join(self.slots, "logs"))
        self.assertEqual(len(logs), 1, logs)
        self.assertTrue(logs[0].startswith("integrator_"), logs)

    def test_existing_log_is_not_overwritten(self):
        log = self.path("old.log")
        write(log, "old evidence\n")
        res = self.run_hc(["--lane", "hc-pets", "--log", log, "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 2, res.out)
        self.assertEqual(read(log), "old evidence\n")

    # ---- two lanes, a lane's lock held, the ceiling, the settle window -------------------------------------
    def test_two_lanes_at_once(self):
        holder = self.hold(["--lane", "hc-pets"], "pets")
        res = self.run_hc(["--lane", "hc-signs", "--wait", "0.05", "--", PY, "-c", "print('second lane ran')"])
        self.assertEqual(res.returncode, 0, res.out)
        self.assertIn("second lane ran", res.out)
        rc, out = self.release(holder)
        self.assertEqual(rc, 0, out)

    def test_same_lane_waits_then_gives_up_75(self):
        holder = self.hold(["--lane", "hc-pets"], "pets")
        marker = self.path("marker")
        res = self.run_hc(["--lane", "hc-pets", "--wait", "0.01", "--", PY, "-c", TOUCH, marker])
        self.assertEqual(res.returncode, 75, res.out)
        self.assertFalse(os.path.exists(marker), "the command must not run while the lane's lock is held")
        self.assertIn("hc-pets.lock is held", res.out)
        self.release(holder)
        res = self.run_hc(["--lane", "hc-pets", "--wait", "0.05", "--", PY, "-c", TOUCH, marker])
        self.assertEqual(res.returncode, 0, res.out)
        self.assertTrue(os.path.exists(marker))

    def test_waiter_starts_when_the_lock_frees(self):
        holder = self.hold(["--lane", "hc-pets"], "pets")
        marker = self.path("marker")
        waiter = subprocess.Popen([PY, SCRIPT, "--lane", "hc-pets", "--wait", "0.5", "--", PY, "-c", TOUCH, marker],
                                  env=self.env(), stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        time.sleep(1.0)
        self.assertFalse(os.path.exists(marker))
        self.release(holder)
        out = waiter.communicate(timeout=30)[0].decode("utf-8", "replace")
        self.assertEqual(waiter.returncode, 0, out)
        self.assertTrue(os.path.exists(marker))

    def test_three_lane_ceiling(self):
        for lane in ("hc-pets", "hc-signs", "hc-hud"):
            self.hold(["--lane", lane], lane)
        res = self.run_hc(["--lane", "hc-fight", "--wait", "0.01", "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 75, res.out)
        self.assertIn("3 lane locks", res.out)

    def test_settle_window_after_a_slot_starts(self):
        self.hold(["--lane", "hc-pets"], "pets")
        res = self.run_hc(["--lane", "hc-signs", "--wait", "0.01", "--", PY, "-c", "print(1)"], HC_RUN_SETTLE_S=60)
        self.assertEqual(res.returncode, 75, res.out)
        self.assertIn("started", res.out)
        self.assertIn("60 s", res.out)

    # ---- the memory floor faked low ------------------------------------------------------------------------
    def test_memory_floor_faked_low(self):
        marker = self.path("marker")
        res = self.run_hc(["--lane", "hc-pets", "--wait", "0.01", "--", PY, "-c", TOUCH, marker],
                          HC_RUN_FAKE_AVAIL_GB="1.99")
        self.assertEqual(res.returncode, 75, res.out)
        self.assertFalse(os.path.exists(marker))
        self.assertIn("1.99 GB available", res.out)
        self.assertIn("2.00 GB", res.out)
        self.assertFalse(os.path.exists(self.lock_dir("hc-pets")))
        res = self.run_hc(["--lane", "hc-pets", "--wait", "0.01", "--", PY, "-c", TOUCH, marker],
                          HC_RUN_FAKE_AVAIL_GB="2.0")
        self.assertEqual(res.returncode, 0, res.out)
        self.assertTrue(os.path.exists(marker))

    def test_overrides_ignored_for_real_slots(self):
        hc = load_module()
        real = hc.real_slots_dir()
        cfg = hc.load_config({"HC_RUN_SLOTS": real, "HC_RUN_FAKE_AVAIL_GB": "99", "HC_RUN_POLL_S": "0.1",
                              "HC_RUN_SETTLE_S": "0"})
        self.assertFalse(cfg.test_mode)
        self.assertIsNone(cfg.fake_avail_gb)
        self.assertEqual((cfg.poll_s, cfg.settle_s), (20.0, 60.0))
        cfg = hc.load_config({"HC_RUN_FAKE_AVAIL_GB": "99"})
        self.assertIsNone(cfg.fake_avail_gb, "no fake memory without a test slots folder")
        cfg = hc.load_config({"HC_RUN_SLOTS": self.slots, "HC_RUN_FAKE_AVAIL_GB": "1.5"})
        self.assertTrue(cfg.test_mode)
        self.assertEqual(cfg.fake_avail_gb, 1.5)

    def test_real_memory_reading(self):
        hc = load_module()
        gb = hc.real_avail_gb()
        self.assertGreater(gb, 0.05)
        self.assertLess(gb, 4096)

    # ---- stale locks -------------------------------------------------------------------------------------
    def test_stale_lock_dead_pid_is_cleared(self):
        self.write_lock("hc-pets", {"lane": "hc-pets", "slot": "hc-pets", "id": "deadbeef0000",
                                    "pid": self.dead_pid(), "pid_ct": 1, "start_epoch": time.time() - 999})
        res = self.run_hc(["--lane", "hc-pets", "--wait", "0.05", "--", PY, "-c", "print('after stale')"])
        self.assertEqual(res.returncode, 0, res.out)
        self.assertIn("after stale", res.out)
        stale = read(os.path.join(self.slots, "stale.log"))
        self.assertIn("hc-pets", stale)
        self.assertIn("deadbeef0000", stale)

    def test_stale_lock_reused_pid_is_cleared(self):
        # an alive PID whose start time does not match the one recorded = the PID was reused
        self.write_lock("hc-signs", {"lane": "hc-signs", "slot": "hc-signs", "id": "reused000000",
                                     "pid": os.getpid(), "pid_ct": 12345, "start_epoch": time.time() - 999})
        res = self.run_hc(["--lane", "hc-signs", "--wait", "0.05", "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 0, res.out)
        self.assertIn("reused000000", read(os.path.join(self.slots, "stale.log")))

    def test_live_lock_is_not_stale(self):
        hc = load_module()
        self.write_lock("hc-signs", {"lane": "hc-signs", "slot": "hc-signs", "id": "alive0000000",
                                     "pid": os.getpid(), "pid_ct": hc.proc_create_time(os.getpid()),
                                     "start_epoch": time.time() - 999})
        res = self.run_hc(["--lane", "hc-signs", "--wait", "0.01", "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 75, res.out)
        self.assertTrue(os.path.isdir(self.lock_dir("hc-signs")))

    def test_child_alive_keeps_the_lock(self):
        # the wrapper's PID is gone but its command still runs: the memory is still in use, so not stale
        hc = load_module()
        self.write_lock("hc-hud", {"lane": "hc-hud", "slot": "hc-hud", "id": "orphan000000",
                                   "pid": self.dead_pid(), "pid_ct": 1, "child_pid": os.getpid(),
                                   "child_ct": hc.proc_create_time(os.getpid()), "start_epoch": time.time() - 999})
        res = self.run_hc(["--lane", "hc-hud", "--wait", "0.01", "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 75, res.out)

    def test_ownerless_lock_folder(self):
        os.makedirs(self.lock_dir("hc-fight"))
        res = self.run_hc(["--lane", "hc-fight", "--wait", "0.01", "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 75, "a young folder without owner.json is a lock being written: " + res.out)
        old = time.time() - 600
        os.utime(self.lock_dir("hc-fight"), (old, old))
        res = self.run_hc(["--lane", "hc-fight", "--wait", "0.05", "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 0, res.out)
        self.assertIn("no owner.json", read(os.path.join(self.slots, "stale.log")))

    # ---- the suite alone ---------------------------------------------------------------------------------
    def test_suite_waits_for_lane_locks(self):
        self.hold(["--lane", "hc-pets"], "pets")
        marker = self.path("marker")
        res = self.run_hc(["--suite", "--wait", "0.01", "--", PY, "-c", TOUCH, marker])
        self.assertEqual(res.returncode, 75, res.out)
        self.assertIn("hc-pets", res.out)
        self.assertFalse(os.path.exists(marker))
        self.assertFalse(os.path.exists(self.lock_dir("suite")), "a suite that gave up frees suite.lock")

    def test_suite_lock_blocks_new_slots(self):
        suite = self.hold(["--suite"], "suite")
        res = self.run_hc(["--lane", "hc-pets", "--wait", "0.01", "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 75, res.out)
        self.assertIn("suite.lock", res.out)
        res = self.run_hc(["--suite", "--wait", "0.01", "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 75, "one suite at a time: " + res.out)
        rc, out = self.release(suite)
        self.assertEqual(rc, 0, out)
        self.assertFalse(os.path.exists(self.lock_dir("suite")))
        res = self.run_hc(["--lane", "hc-pets", "--wait", "0.05", "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 0, res.out)

    def test_waiting_suite_blocks_new_slots(self):
        # a suite waiting for lanes already holds suite.lock, so no new lane slips in ahead of it
        holder = self.hold(["--lane", "hc-pets"], "pets")
        suite = subprocess.Popen([PY, SCRIPT, "--suite", "--wait", "0.5", "--", PY, "-c", "print('suite ran')"],
                                 env=self.env(), stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        deadline = time.time() + 20
        while not os.path.exists(os.path.join(self.lock_dir("suite"), "owner.json")):
            self.assertLess(time.time(), deadline, "the suite never made suite.lock")
            time.sleep(0.05)
        res = self.run_hc(["--lane", "hc-signs", "--wait", "0.01", "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 75, res.out)
        self.release(holder)
        out = suite.communicate(timeout=30)[0].decode("utf-8", "replace")
        self.assertEqual(suite.returncode, 0, out)
        self.assertIn("suite ran", out)

    def test_suite_memory_floor(self):
        res = self.run_hc(["--suite", "--wait", "0.01", "--", PY, "-c", "print(1)"], HC_RUN_FAKE_AVAIL_GB="3.8")
        self.assertEqual(res.returncode, 75, res.out)
        self.assertIn("3.90 GB", res.out)
        self.assertIn("largest processes", res.out)
        log = self.path("suite.log")
        res = self.run_hc(["--suite", "--wait", "0.01", "--log", log, "--", PY, "-c", "print(1)"],
                          HC_RUN_FAKE_AVAIL_GB="3.9")
        self.assertEqual(res.returncode, 0, res.out)
        first = read(log).split("\n")[0]
        self.assertTrue(first.startswith("HC_RUN lane=suite avail=3.90GB"), first)

    def test_whole_suite_refused_under_lane(self):
        hc = load_module()
        whole = [["py", "-3.12", "tools/smoke.py", "--quick"], ["python3", "tools/smoke.py"],
                 ["bash", "tools/run_checks.sh"], ["bash", "tools/run_checks.sh", "--smoke"]]
        part = [["py", "-3.12", "tools/smoke.py", "--quick", "--only", "boot"],
                ["py", "-3.12", "tools/smoke.py", "--quick", "--only=boot,x"], ["py", "tools/smoke.py", "--list-json"],
                ["bash", "tools/run_checks.sh", "--static"], ["bash", "tools/run_checks.sh", "--smoke", "--only", "a"],
                ["py", "-3.12", "tools/render_gui.py", "lobby", "--size", "844x390", "-o", "x.png"],
                ["py", "-3.12", "tools/smoke.py", "--quick", "--mesh", "--only", "pet_a,pet_b"]]
        # --mesh is a whole-suite point (PLAN.md 2.5): without --only it runs only through --suite
        whole.append(["py", "-3.12", "tools/smoke.py", "--quick", "--mesh"])
        for cmd in whole:
            self.assertTrue(hc.is_whole_suite(cmd), cmd)
        for cmd in part:
            self.assertFalse(hc.is_whole_suite(cmd), cmd)
        res = self.run_hc(["--lane", "hc-pets", "--", "py", "-3.12", "tools/smoke.py", "--quick"])
        self.assertEqual(res.returncode, 2, res.out)
        self.assertIn("--suite", res.out)
        res = self.run_hc(["--lane", "hc-pets", "--wait", "0", "--", "py", "-3.12", "tools/smoke.py", "--quick",
                           "--mesh"])
        self.assertEqual(res.returncode, 2, res.out)
        self.assertIn("--mesh", res.out, "the refusal names the lane form --mesh --only")

    # ---- usage, status, check-log, nesting ---------------------------------------------------------------
    def test_unknown_lane_and_missing_command(self):
        res = self.run_hc(["--lane", "hc_pets", "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 2, res.out)
        self.assertIn("hc-pets", res.out, "the error lists the known lanes")
        res = self.run_hc(["--lane", "hc-pets"])
        self.assertEqual(res.returncode, 2, res.out)

    def test_wave0c_lane_names_are_known(self):
        # wave 0c (PLAN.md 2.2 step 2b): the three micro-lanes' names stay known; a dropped one would refuse its lane
        hc = load_module()
        names = ("hc-dock-o1", "hc-dock-o2", "hc-index")
        self.assertTrue(set(names) <= set(hc.KNOWN_LANES), "KNOWN_LANES=%s" % (hc.KNOWN_LANES,))
        for lane in names:
            res = self.run_hc(["--lane", lane, "--wait", "0.5", "--", PY, "-c", "print('ran under ' + '%s')" % lane])
            self.assertEqual(res.returncode, 0, res.out)
            self.assertIn("ran under " + lane, res.out)

    def test_hc_pc_lane_names_are_known(self):
        # WAVE_hc-pc.md (owner decisions 91, 92): the designer's lane and the two builders' lanes stay known
        hc = load_module()
        names = ("hc-pc", "hc-pcfight", "hc-pcmenu")
        self.assertTrue(set(names) <= set(hc.KNOWN_LANES), "KNOWN_LANES=%s" % (hc.KNOWN_LANES,))

    def test_status_lists_holders(self):
        holder = self.hold(["--lane", "hc-pets"], "pets")
        res = self.run_hc(["--status"])
        self.assertEqual(res.returncode, 0, res.out)
        self.assertIn("hc-pets", res.out)
        self.assertIn("pid %d" % holder[0].pid, res.out)
        self.assertIn("1 of 3", res.out)
        res = self.run_hc(["--status", "--json"])
        data = json.loads(res.stdout.decode("utf-8"))
        self.assertEqual([l["lane"] for l in data["locks"]], ["hc-pets"])
        self.assertIsNone(data["suite"])
        self.assertEqual(data["avail_gb"], 8.0)

    def test_check_log_rejects_bad_logs(self):
        log = self.path("good.log")
        self.assertEqual(self.run_hc(["--lane", "hc-pets", "--log", log, "--", PY, "-c", "print(1)"]).returncode, 0)
        text = read(log)
        no_end = self.path("no_end.log")
        write(no_end, "\n".join(text.splitlines()[:-1]) + "\n")
        self.assertEqual(self.run_hc(["--check-log", no_end]).returncode, 1)
        forged = self.path("forged.log")
        write(forged, text.replace("id=", "id=f"))
        res = self.run_hc(["--check-log", forged])
        self.assertEqual(res.returncode, 1, res.out)
        changed = self.path("changed_exit.log")
        write(changed, text.replace(" exit=0 ", " exit=1 "))
        self.assertEqual(self.run_hc(["--check-log", changed]).returncode, 1)
        plain = self.path("plain.log")
        write(plain, "12 passed\n")
        self.assertEqual(self.run_hc(["--check-log", plain]).returncode, 1)

    def test_nested_run_shares_the_parent_slot(self):
        inner_log = self.path("inner.log")
        log = self.path("outer.log")
        res = self.run_hc(["--lane", "hc-pets", "--log", log, "--", PY, SCRIPT, "--lane", "hc-pets", "--log",
                           inner_log, "--wait", "0", "--", PY, "-c", "print('inner ran')"])
        self.assertEqual(res.returncode, 0, res.out)
        self.assertIn("inner ran", res.out)
        self.assertIn("nested=", read(inner_log).split("\n")[0])
        res = self.run_hc(["--lane", "hc-pets", "--", PY, SCRIPT, "--lane", "hc-signs", "--wait", "0", "--",
                           PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 2, "a run inside one lane's slot may not take a second lane: " + res.out)
        # three levels: the innermost run still finds the lock that holds the slot
        res = self.run_hc(["--lane", "hc-pets", "--", PY, SCRIPT, "--lane", "hc-pets", "--wait", "0", "--",
                           PY, SCRIPT, "--lane", "hc-pets", "--wait", "0", "--", PY, "-c", "print('innermost ran')"])
        self.assertEqual(res.returncode, 0, res.out)
        self.assertIn("innermost ran", res.out)

    def test_nested_claim_needs_the_parent_lock(self):
        # HC_RUN_ID / HC_RUN_SLOT from the environment alone do not open a slot: the parent's lock must carry the id
        marker = self.path("marker")
        for slot in ("hc-pets", "suite"):
            res = self.run_hc(["--lane", "hc-pets", "--wait", "0", "--", PY, "-c", TOUCH, marker],
                              HC_RUN_ID="abcdef012345", HC_RUN_SLOT=slot)
            self.assertEqual(res.returncode, 2, res.out)
            self.assertFalse(os.path.exists(marker), "a forged parent id must not run the command: " + res.out)

    def test_help_names_the_rules(self):
        res = self.run_hc(["--help"])
        self.assertEqual(res.returncode, 0, res.out)
        for word in ("--lane", "--suite", "--status", "--check-log", "--self-test", "2.0", "3.9", "75",
                     "stale", "HC_RUN", "--mesh", "--log-name", "stderr"):
            self.assertIn(word, res.out)

    # ---- round 1 fixes: the wrapper keeps the slot and the real exit code whatever its own stdout does ------
    def test_closed_stdout_keeps_the_slot_and_the_real_exit(self):
        # `hc_run ... | head -n 4`: the reader of the wrapper's stdout goes away while the command still works
        log = self.path("closed.log")
        go, phase2, done = self.path("go"), self.path("phase2"), self.path("done")
        code = ("import os,sys,time\n"
                "print('first line', flush=True)\n"
                "while not os.path.exists(sys.argv[1]): time.sleep(0.05)\n"
                "for i in range(2000): print('after the reader left %d' % i)\n"
                "sys.stdout.flush()\n"
                "open(sys.argv[2], 'w').close()\n"
                "while not os.path.exists(sys.argv[3]): time.sleep(0.05)\n"
                "sys.exit(5)\n")
        proc = subprocess.Popen([PY, SCRIPT, "--lane", "hc-pets", "--log", log, "--", PY, "-c", code, go, phase2,
                                 done], env=self.env(), stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        try:
            deadline = time.time() + 30
            while b"first line" not in proc.stdout.readline():
                self.assertLess(time.time(), deadline, "the command never printed its first line")
            proc.stdout.close()  # the reader leaves
            open(go, "w").close()
            deadline = time.time() + 30
            while not os.path.exists(phase2):
                self.assertLess(time.time(), deadline, "the command never got past its output (its pipe broke)")
                time.sleep(0.05)
            time.sleep(0.5)
            self.assertTrue(os.path.isdir(self.lock_dir("hc-pets")),
                            "the lock must be held while the command still runs")
            self.assertIsNone(proc.poll(), "the wrapper must not leave while its command runs")
            open(done, "w").close()
            rc = proc.wait(timeout=30)
        finally:
            open(done, "w").close()
            if proc.poll() is None:
                proc.kill()
                proc.wait()
        self.assertEqual(rc, 5, "the wrapper returns the command's own exit code")
        text = read(log)
        self.assertIn("after the reader left 1999", text, "the log keeps all the output")
        last = text.splitlines()[-1]
        self.assertTrue(last.startswith("HC_RUN_END lane=hc-pets exit=5 status=failed"), last)
        chk = self.run_hc(["--check-log", log])
        self.assertEqual(chk.returncode, 0, chk.out)
        self.assertIn("exit=5", chk.out)
        self.assertFalse(os.path.exists(self.lock_dir("hc-pets")))

    def test_owner_json_reader_does_not_break_runs(self):
        # another wrapper's sweep (or --status) reading owner.json at the moment this one rewrites or removes it
        os.makedirs(self.slots, exist_ok=True)
        owner = os.path.join(self.lock_dir("hc-pets"), "owner.json")
        stop = self.path("stop_reader")
        reader_code = ("import os,sys,time\n"
                       "while not os.path.exists(sys.argv[2]):\n"
                       "    try:\n"
                       "        fh = open(sys.argv[1], 'rb'); fh.read(); time.sleep(0.005); fh.close()\n"
                       "    except OSError:\n"
                       "        pass\n"
                       "    time.sleep(0.005)\n")
        reader = subprocess.Popen([PY, "-c", reader_code, owner, stop])
        try:
            for i in range(8):
                log = self.path("reader_%d.log" % i)
                res = self.run_hc(["--lane", "hc-pets", "--wait", "0.2", "--log", log, "--", PY, "-c",
                                   "import time; time.sleep(0.2); print('run %d')" % i])
                self.assertEqual(res.returncode, 0, res.out)
                self.assertNotIn("Traceback", res.out)
                self.assertEqual(self.run_hc(["--check-log", log]).returncode, 0, read(log))
        finally:
            open(stop, "w").close()
            reader.wait(timeout=30)
        self.assertFalse(os.path.exists(self.lock_dir("hc-pets")), "every run freed its lock")

    def _crowd(self, lanes, n=16):
        """Start n wrappers at once (dense poll); return [(lane, start, end)] of the commands and the outputs."""
        code = ("import sys,time\nt = time.time(); time.sleep(0.3)\n"
                "open(sys.argv[1], 'w').write('%r %r' % (t, time.time()))\n")
        # Each wrapper writes to its own file, never to a pipe: a Windows pipe holds about 4 KB, so a waiter whose pipe
        # nobody reads yet blocks in its own print after taking the lock and starves the waiter being read (review r2).
        procs = []
        for i in range(n):
            lane = lanes[i % len(lanes)]
            mark = self.path("crowd_%d" % i)
            out_path = self.path("crowd_out_%d.txt" % i)
            fh = open(out_path, "wb")
            try:
                p = subprocess.Popen([PY, SCRIPT, "--lane", lane, "--wait", "3", "--", PY, "-c", code, mark],
                                     env=self.env(HC_RUN_POLL_S="0.05"), stdout=fh, stderr=subprocess.STDOUT)
            finally:
                fh.close()  # the child has its own handle
            procs.append((lane, mark, out_path, p))
        spans, outs = [], []
        for lane, mark, out_path, p in procs:
            p.wait(timeout=240)
            with open(out_path, "rb") as fh:
                out = fh.read().decode("utf-8", "replace")
            outs.append(out)
            self.assertEqual(p.returncode, 0, out)
            self.assertNotIn("Traceback", out)
            start, end = (float(x) for x in read(mark).split())
            spans.append((lane, start, end))
        return spans, outs

    @staticmethod
    def _max_overlap(spans):
        events = sorted([(s, 1) for _, s, _ in spans] + [(e, -1) for _, _, e in spans], key=lambda x: (x[0], x[1]))
        cur = best = 0
        for _, d in events:
            cur += d
            best = max(best, cur)
        return best

    def test_crowd_on_one_lane(self):
        spans, _ = self._crowd(["hc-gate"])
        self.assertEqual(len(spans), 16)
        self.assertEqual(self._max_overlap(spans), 1, "one heavy process per lane")

    def test_crowd_on_six_lanes(self):
        lanes = ["hc-pets", "hc-signs", "hc-hud", "hc-fight", "hc-gate", "hc-obby"]
        spans, _ = self._crowd(lanes)
        self.assertLessEqual(self._max_overlap(spans), 3, "three lanes at once is the ceiling")
        for lane in lanes:
            self.assertEqual(self._max_overlap([s for s in spans if s[0] == lane]), 1, lane)

    @unittest.skipUnless(os.name == "nt", "Windows exit codes")
    def test_windows_crash_code_passes_through(self):
        log = self.path("crash.log")
        res = self.run_hc(["--lane", "hc-pets", "--log", log, "--", PY, "-c", "import os; os._exit(-1073741801)"])
        self.assertEqual(res.returncode, 0xC0000017, res.out)
        last = read(log).splitlines()[-1]
        self.assertTrue(last.startswith("HC_RUN_END lane=hc-pets exit=3221225495 status=killed"), last)

    def test_multiline_argument_keeps_the_stamp_on_one_line(self):
        log = self.path("multi.log")
        res = self.run_hc(["--lane", "hc-pets", "--log", log, "--", PY, "-c",
                           "import sys\nfor i in range(3):\n    print('line', i)\n"])
        self.assertEqual(res.returncode, 0, res.out)
        first = read(log).split("\n")[0]
        self.assertTrue(first.startswith("HC_RUN lane=hc-pets "), first)
        self.assertIn("\\n", first)
        chk = self.run_hc(["--check-log", log])
        self.assertEqual(chk.returncode, 0, chk.out)

    def test_log_name_writes_to_the_evidence_folder(self):
        res = self.run_hc(["--lane", "hc-pets", "--log-name", "gate1.log", "--", PY, "-c", "print('to evidence')"])
        self.assertEqual(res.returncode, 0, res.out)
        log = os.path.join(self.tmp, "evidence", "hc-pets", "gate1.log")
        self.assertIn("to evidence", read(log))
        self.assertEqual(self.run_hc(["--check-log", log]).returncode, 0)
        res = self.run_hc(["--lane", "hc-pets", "--log-name", "gate1.log", "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 2, "an existing evidence log is never overwritten: " + res.out)
        for bad in ("../x.log", "sub/x.log", "sub\\x.log", ".."):
            res = self.run_hc(["--lane", "hc-pets", "--log-name", bad, "--", PY, "-c", "print(1)"])
            self.assertEqual(res.returncode, 2, bad + ": " + res.out)
        res = self.run_hc(["--lane", "hc-pets", "--log", self.path("a.log"), "--log-name", "b.log", "--",
                           PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 2, res.out)

    def test_slots_found_without_git(self):
        hc = load_module()
        self.assertEqual(hc.real_slots_dir(git="no-such-git-hc-run"), hc.real_slots_dir(),
                         "the worktree's .git file leads to the same main checkout")

    def test_no_main_checkout_fails_closed(self):
        # outside any checkout (a broken .git link), with no HC_RUN_SLOTS: refuse, never a private lock set
        fake = os.path.join(self.tmp, "fake")
        os.makedirs(os.path.join(fake, "nimbus-climb", "tools"))
        shutil.copy(SCRIPT, os.path.join(fake, "nimbus-climb", "tools", "hc_run.py"))
        write(os.path.join(fake, ".git"), "gitdir: %s\n" % os.path.join(self.tmp, "nowhere"))
        env = self.env()
        del env["HC_RUN_SLOTS"]
        marker = self.path("marker")
        res = subprocess.run([PY, os.path.join(fake, "nimbus-climb", "tools", "hc_run.py"), "--lane", "hc-pets",
                              "--wait", "0", "--", PY, "-c", TOUCH, marker], env=env, cwd=fake,
                             capture_output=True, timeout=60)
        out = res.stdout.decode("utf-8", "replace") + res.stderr.decode("utf-8", "replace")
        self.assertEqual(res.returncode, 2, out)
        self.assertFalse(os.path.exists(marker), out)
        self.assertFalse(os.path.exists(os.path.join(fake, ".superpowers")), "no private lock set was made")

    def test_unreadable_owner_is_not_removed(self):
        # an owner.json that cannot be read this poll is a live lock, not an owner-less one
        os.makedirs(os.path.join(self.lock_dir("hc-fight"), "owner.json"))  # a folder: open() fails, not missing
        old = time.time() - 600
        os.utime(self.lock_dir("hc-fight"), (old, old))
        res = self.run_hc(["--lane", "hc-fight", "--wait", "0.01", "--", PY, "-c", "print(1)"])
        self.assertEqual(res.returncode, 75, res.out)
        self.assertTrue(os.path.isdir(self.lock_dir("hc-fight")))

    def test_stdout_and_stderr_keep_their_order(self):
        log = self.path("order.log")
        code = "import sys\nfor i in range(3):\n    sys.stdout.write('out %d\\n' % i)\n    sys.stderr.write('err %d\\n' % i)\n"
        res = self.run_hc(["--lane", "hc-pets", "--log", log, "--", PY, "-c", code])
        self.assertEqual(res.returncode, 0, res.out)
        body = [l for l in read(log).splitlines() if l.startswith(("out ", "err "))]
        self.assertEqual(body, ["out 0", "err 0", "out 1", "err 1", "out 2", "err 2"])

    def test_gate_is_not_held_while_printing(self):
        # a wrapper whose stdout nobody reads must not hold the check-and-take mutex while it prints
        for i in range(60):
            self.write_lock("zz%02d" % i, {"lane": "zz", "id": "stale%07d" % i, "pid": self.dead_pid(), "pid_ct": 1,
                                           "cmd": "x" * 400, "start_epoch": time.time() - 999})
        stuck = subprocess.Popen([PY, SCRIPT, "--status"], env=self.env(), stdout=subprocess.PIPE,
                                 stderr=subprocess.STDOUT)
        try:
            time.sleep(4)
            t0 = time.time()
            res = self.run_hc(["--lane", "hc-pets", "--wait", "0.5", "--", PY, "-c", "print('not blocked')"],
                              timeout=120)
            took = time.time() - t0
        finally:
            stuck.communicate(timeout=60)
        self.assertEqual(res.returncode, 0, res.out)
        self.assertLess(took, 15, "the second wrapper waited %.1f s for the mutex" % took)

    # ---- review round 2: no PYTHONIOENCODING, non-ASCII paths (the main checkout sits under a Hebrew folder) ----
    def _plain_env(self, slots, **extra):
        """The agents' default shell: PYTHONIOENCODING (and PYTHONUTF8) unset, so a piped stdout is the ANSI code page."""
        env = self.env(HC_RUN_SLOTS=slots, **extra)
        for key in ("PYTHONIOENCODING", "PYTHONUTF8"):
            env.pop(key, None)
        env.update({k: str(v) for k, v in extra.items()})
        return env

    def _run_plain(self, args, slots, **extra):
        res = subprocess.run([PY, SCRIPT] + args, env=self._plain_env(slots, **extra), capture_output=True, timeout=60)
        res.out = res.stdout.decode("utf-8", "replace") + res.stderr.decode("utf-8", "replace")
        return res

    def _non_ascii_home(self):
        home = os.path.join(self.tmp, "שולחן café")  # Hebrew + Latin-1
        os.makedirs(home, exist_ok=True)
        return home, os.path.join(home, "slots")

    def test_no_ioencoding_non_ascii_paths_keep_the_echo(self):
        home, slots = self._non_ascii_home()
        # unset = the reported case; "ascii" makes the same failure certain on a PC whose code page is UTF-8
        for variant in ({}, {"PYTHONIOENCODING": "ascii"}):
            with self.subTest(variant=variant):
                log = os.path.join(home, "plain_%d.log" % len(variant))
                res = self._run_plain(["--lane", "hc-pets", "--log", log, "--", PY, "-c",
                                       "print('the command spoke'); print('second line')"], slots, **variant)
                self.assertEqual(res.returncode, 0, res.out)
                self.assertNotIn("Traceback", res.out)
                self.assertIn("the command spoke", res.out, "the command's output is echoed")
                self.assertIn("second line", res.out)
                self.assertIn("[hc_run] log: ", res.out, "the agent is told where the log is")
                self.assertIn("[hc_run] done: exit 0", res.out)
                self.assertIn("second line", read(log))
                # --status and --check-log on the same non-ASCII folder print and exit 0
                st = self._run_plain(["--status"], slots, **variant)
                self.assertEqual(st.returncode, 0, st.out)
                self.assertNotIn("Traceback", st.out)
                self.assertIn("a new lane slot now", st.out)
                st = self._run_plain(["--status", "--json"], slots, **variant)
                self.assertEqual(st.returncode, 0, st.out)
                self.assertEqual(json.loads(st.stdout.decode("utf-8"))["locks"], [])
                chk = self._run_plain(["--check-log", os.path.abspath(log)], slots, **variant)
                self.assertEqual(chk.returncode, 0, chk.out)
                self.assertIn("exit=0 status=ok", chk.out)
                bad = os.path.join(home, "missing_%d.log" % len(variant))
                chk = self._run_plain(["--check-log", bad], slots, **variant)
                self.assertEqual(chk.returncode, 1, "a missing log is 'not evidence', never a crash: " + chk.out)
                self.assertIn("NOT EVIDENCE", chk.out)
                self.assertNotIn("Traceback", chk.out)

    def test_no_ioencoding_non_ascii_command_line(self):
        home, slots = self._non_ascii_home()
        log = os.path.join(home, "cmdline.log")
        marker = self.path("marker")
        res = self._run_plain(["--lane", "hc-signs", "--log", log, "--", PY, "-c",
                               "import sys; open(sys.argv[1], 'w').close(); print('ran with', len(sys.argv) - 1)",
                               marker, "café ✓ ש"], slots)
        self.assertEqual(res.returncode, 0, res.out)
        self.assertTrue(os.path.exists(marker))
        self.assertNotIn("Traceback", res.out)
        self.assertIn("[hc_run] running in slot hc-signs", res.out)
        self.assertIn("ran with 2", res.out)
        self.assertIn("[hc_run] done: exit 0", res.out)
        self.assertIn("café ✓ ש", read(log).split("\n")[0], "the stamp keeps the real argument")
        self.assertEqual(self._run_plain(["--check-log", log], slots).returncode, 0)

    def test_emit_keeps_echoing_after_an_unencodable_line(self):
        # a UnicodeEncodeError is not a reader that left: the next lines still reach stdout
        hc = load_module()
        import io
        buf = io.BytesIO()
        stream = io.TextIOWrapper(buf, encoding="ascii", errors="strict", write_through=True)
        saved_out, saved_ok = sys.stdout, dict(hc._STDOUT)
        sys.stdout = stream
        try:
            hc.emit("path ש here\n")
            hc.emit("next line\n")
            ok = hc._STDOUT["ok"]
        finally:
            sys.stdout = saved_out
            hc._STDOUT.clear()
            hc._STDOUT.update(saved_ok)
        text = buf.getvalue().decode("ascii")
        self.assertTrue(ok, "stdout must not be marked gone")
        self.assertIn("path ", text)
        self.assertIn("here", text)
        self.assertIn("next line", text)


if __name__ == "__main__":
    unittest.main(verbosity=2)
