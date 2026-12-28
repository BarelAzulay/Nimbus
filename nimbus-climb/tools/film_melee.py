#!/usr/bin/env python3
"""film_melee.py: honest films of the melee attack, made offline from the real client code (PLAN_melee1.md 4.1).

    py -3.12 tools/hc_run.py --lane hc-melee-film --log LOG -- py -3.12 tools/film_melee.py SCENE [--out DIR]
        [--src NIMBUS_CLIMB_DIR] [--set Battle.Feel.Melee.Style=Pounce] [--tag pounce] [--no-gif]
    py -3.12 tools/film_melee.py --list

One scene per run (tools/film_scenes.py). Two stages, each its own process so the memory of the first is free again:
  dump    boots tools/robloxmock.lua, plays the fight on the real BattleController / AttackFx / PetPoses / PetBuilder /
          BattleSim of --src (default: this checkout) and writes every part, effect, number and bar of every frame
          (tools/film_dump.lua) to DIR/dump/<scene>[_<tag>].txt.gz, and the bites to DIR/logs/<...>.bites.txt in the same words as the
          Studio probe prints them (tools/film_compare.py reads both)
  draw    draws the dump (tools/film_draw.py, tools/film_raster.lua): the shipped mesh triangles, the game camera, the
          particles by Roblox's rules, a side view, the caption; writes DIR/<scene>[_<tag>].mp4 (once at full speed, once at half),
          .gif, .json (the numbers) and sheets/<...>.png (pictures out of the finished film)

--set changes a Config value before the game code loads (the prototypes' Style knob). See tools/README.md "Melee films".
"""
import argparse
import gzip
import json
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import film_scenes  # noqa: E402

LANE = "hc-melee-film"

# the film's three hooks into the mock, put into a scratch copy (tools/robloxmock.lua itself is not changed): Roblox turns
# a model's bounding box with its PrimaryPart, and Emit / Clear are written down
PATCHES = [
    ("local function boundingBox(model)\n",
     "local function boundingBox(model)\n\tif Mock.FilmBox then\n\t\tlocal c_, s_ = Mock.FilmBox(model)\n\t\tif c_ then\n\t\t\treturn c_, s_\n\t\tend\n\tend\n"),
    ("\t\t\tMock.Stats_.particlesEmitted = Mock.Stats_.particlesEmitted + (count or 1)\n",
     "\t\t\tMock.Stats_.particlesEmitted = Mock.Stats_.particlesEmitted + (count or 1)\n\t\t\tif Mock.FilmEmit then\n\t\t\t\tMock.FilmEmit(self, count)\n\t\t\tend\n"),
    ("\t\tClear = function() end,\n",
     "\t\tClear = function(self)\n\t\t\tif Mock.FilmClear then\n\t\t\t\tMock.FilmClear(self)\n\t\t\tend\n\t\tend,\n"),
    ("\tmethods = { Clear = function() end },\n})\ndefclass(\"Beam\"",
     "\tmethods = { Clear = function(self)\n\t\tif Mock.FilmClear then\n\t\t\tMock.FilmClear(self)\n\t\tend\n\tend },\n})\ndefclass(\"Beam\""),
]


def patched_tools(src):
    """a scratch tools folder: this checkout's film_dump.lua, --src's own mock (with the three hooks) and fixtures"""
    d = tempfile.mkdtemp(prefix="film_tools_")
    for name in ("smoke_common.lua", "smoke_client.lua", "contract.json", "roblox-api.json"):
        shutil.copy(os.path.join(src, "tools", name), d)
    shutil.copy(os.path.join(HERE, "film_dump.lua"), d)
    with open(os.path.join(src, "tools", "robloxmock.lua"), encoding="utf-8") as fh:
        text = fh.read()
    for old, new in PATCHES:
        if text.count(old) != 1:
            sys.exit("film_melee: the mock changed, hook not found once: %r" % old[:60])
        text = text.replace(old, new)
    with open(os.path.join(d, "robloxmock.lua"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)
    return d


def build_id(src):
    def git(*a):
        return subprocess.run(["git", "-C", src] + list(a), capture_output=True, text=True).stdout.strip()
    # the last commit that touched the game code: the film tool's own commits do not change what is filmed
    head = git("log", "-1", "--format=%h", "--abbrev=8", "--", "src") or "?"
    return head + ("+changes" if git("status", "--porcelain", "--", "src") else "")


def parse_set(items):
    out = []
    for it in items or []:
        k, v = it.split("=", 1)
        out.append((k.strip(), {"true": True, "false": False}.get(v.lower(), v)))
        try:
            out[-1] = (k.strip(), float(v))
        except ValueError:
            pass
    return out


def dump(o, src, sets, dump_path, bites_path, probe):
    import smoke
    smoke.ROOT = src
    smoke.HERE = patched_tools(src)

    class A:
        strict_members = False
        echo = False
        no_watchdog = True
        fps = 60
        slice_limit = 600
        seeds = 5
        verbose = False
        quick = True

    name, eng = smoke.load_engine(None)
    load = lambda n: json.load(open(os.path.join(smoke.HERE, n), encoding="utf-8"))  # noqa: E731
    w = smoke.World(eng, name, "client", A(), load("roblox-api.json"), load("contract.json"), viewport=(1920, 1080))
    try:
        if sets:
            fn = w.rt.eval("function(path, v) local t = require(Mock.GetPath(ROOTS.shared .. '/Config')); local ks = {}; for k in path:gmatch('[^%.]+') do ks[#ks + 1] = k end; "
                           "for i = 1, #ks - 1 do t = assert(t[ks[i]], 'no Config.' .. path) end; t[ks[#ks]] = v end")
            for k, v in sets:
                fn(k, v)
        w.load_scenarios(["smoke_client.lua"])["client_load"]()
        P = w.load_scenarios(["film_dump.lua"])
        keys = set((P["fxKeys"]() or "").split(","))
        roster = [(o["my"], o.get("myEvo", 0), "High"), (o["my"], o.get("myEvo", 0), "Low"), (o.get("foe"), o.get("foeEvo", 0), "Low")]
        roster += [(k, e, "Low") for k, e in o.get("allies", [])]
        for k, e, d in roster:
            if k:
                keys |= set((P["keysFor"](k, e, d) or "").split(","))
        if o.get("boss"):
            keys |= set(P["bossKeys"](o["boss"]).split(","))
        keys = sorted(k for k in keys if k)
        ready, total, bad = P["install"](",".join(keys))
        print("meshes ready %s of %s %s" % (ready, total, bad), flush=True)
        if ready != total:
            sys.exit("film_melee: not every mesh is ready, the film would mix part-built pets in")
        fight = {k: v for k, v in o.items() if k not in ("title", "note_now")}
        bites = []
        with gzip.open(dump_path, "wt", encoding="utf-8", newline="\n", compresslevel=3) as fh:
            fh.write("O,%s\n" % json.dumps(dict(o, build=build_id(src), sets=sets)))
            fh.write("X,%s\n" % P["textures"]())

            kos = []
            told = {}  # unit -> [(t, land)] of its dashes: when the client was told of each hit

            def emit(s):
                fh.write(s + "\n")
                if s.startswith("V,bite,"):
                    f = s.split(",")
                    t = float(f[2])
                    hit = [a for a, land in told.get(float(f[3]), []) if a <= t]
                    bites.append(f + [hit[-1] if hit else -1])
                elif s.startswith("V,ko,"):
                    kos.append("unit %s at %s s" % (s.split(",")[3], s.split(",")[2]))
                elif s.startswith("V,dash,"):
                    f = s.split(",")
                    told.setdefault(float(f[3]), []).append((float(f[2]), float(f[6])))
            # always there, so a film and a longer log of the same scene are the same fight to the last frame
            with open(probe, encoding="utf-8") as ph:
                P["probe"](ph.read())
            err, foe = P["run"](smoke.to_lua(w.rt, fight), emit)
        if kos:
            print("NOTE: a pet falls in this film: %s" % ", ".join(kos), flush=True)
        if err:
            sys.exit("film_melee: the game code raised: %s" % err[:600])
        with open(bites_path, "w", encoding="utf-8", newline="\n") as fh:
            fh.write("# %s, build %s: the bites, in the words of studio_probe.client.lua (t = seconds in the film)\n" % (o["name"], build_id(src)))
            for b in bites:
                _, _, t, unit, to, gap, run, paws, through, mesh, _, _, land, pose, hit = b
                fh.write("[melee] unit %d %s: mouth %+.1f studs from the enemy (minus = inside it), run %.1f studs, paws %.2f over the floor, %.0f fps, mesh=%s%s | t=%.3f hit=%.3f land=%.3f to=%d\n" % (
                    float(unit), pose, float(gap), float(run), float(paws), o["fps"], mesh,
                    "  RAN RIGHT THROUGH IT" if through == "true" else "", float(t), hit, float(land), float(to)))
        with open(bites_path.replace(".bites.txt", ".probe.txt"), "w", encoding="utf-8", newline="\n") as fh:
            fh.write("# what tools/film_probe.client.lua printed in the same fight (the mock's print)\n" + P["probeLines"]())
        print("%d bites; dump %.1f MB" % (len(bites), os.path.getsize(dump_path) / 1e6), flush=True)
        return keys
    finally:
        shutil.rmtree(smoke.HERE, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("scene", nargs="?")
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--out", help="folder for the films (default: evidence/melee1/film in the main checkout, else ./film)")
    ap.add_argument("--src", default=ROOT, help="the nimbus-climb folder whose game code is filmed (default: this one)")
    ap.add_argument("--set", action="append", help="Config value before the code loads, e.g. Battle.Feel.Melee.Style=Pounce")
    ap.add_argument("--tag", default="now", help="the look's name in the file names and the caption (default: now)")
    ap.add_argument("--secs", type=float)
    ap.add_argument("--no-gif", action="store_true")
    ap.add_argument("--stills", help="comma list of film seconds: only draw these frames (PNG), no film")
    ap.add_argument("--probe", default=os.path.join(HERE, "film_probe.client.lua"),
                    help="the Studio probe script that runs in the fight too (default: tools/film_probe.client.lua); what it prints is kept in logs/*.probe.txt")
    ap.add_argument("--stage", choices=["dump", "draw"], help="only this stage")
    a = ap.parse_args()
    if a.list or not a.scene:
        for k, v in film_scenes.SCENES.items():
            print("%-22s %4.1f s  %s" % (k, v["secs"], v["title"]))
        return 0
    if a.scene not in film_scenes.SCENES:
        sys.exit("film_melee: no scene %r (see --list)" % a.scene)
    o = film_scenes.scene(a.scene)
    if a.secs:
        o["secs"] = a.secs
    o["anyPose"] = a.tag not in ("now", "long")
    src = os.path.abspath(a.src)
    out = a.out
    if not out:
        main_co = os.path.dirname(subprocess.run(["git", "-C", ROOT, "rev-parse", "--path-format=absolute", "--git-common-dir"], capture_output=True, text=True, encoding="utf-8").stdout.strip())
        out = os.path.join(main_co, ".superpowers", "held-calls", "evidence", "melee1", "film")
    for d in ("dump", "logs", "stills"):
        os.makedirs(os.path.join(out, d), exist_ok=True)
    base = "%s_%s" % (a.scene, a.tag)
    dump_path = os.path.join(out, "dump", base + ".txt.gz")
    bites_path = os.path.join(out, "logs", base + ".bites.txt")
    if a.stage != "draw":
        if a.stage is None:
            args = [sys.executable] + sys.argv + ["--stage", "dump"]
            if subprocess.call(args, env=dict(os.environ, PYTHONHASHSEED="0")):
                return 1
        else:
            keys = dump(o, src, parse_set(a.set), dump_path, bites_path, a.probe)
            with open(dump_path + ".keys", "w", newline="\n") as fh:
                fh.write("\n".join(keys))
            return 0
    # the meshes in their own process: the kit's memory is gone before the film is drawn
    if subprocess.call([sys.executable, os.path.join(HERE, "film_meshes.py"), "--quiet", "@" + dump_path + ".keys"], env=dict(os.environ, PYTHONHASHSEED="0")):
        return 1
    import film_draw
    return film_draw.draw(dump_path, os.path.join(out, base), src=src, tag=a.tag, gif=not a.no_gif,
                          stills=[float(x) for x in a.stills.split(",")] if a.stills else None, stills_dir=os.path.join(out, "stills"))


if __name__ == "__main__":
    sys.exit(main())
