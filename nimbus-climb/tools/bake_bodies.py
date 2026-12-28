#!/usr/bin/env python3
"""bake_bodies.py: writes src/client/PetBodies.lua, the shape of every pet body mesh and boss (read by src/client/PetBody.lua).

    py -3.12 tools/hc_run.py --lane LANE -- py -3.12 tools/bake_bodies.py [--check]

Run it after a pet or boss sculpt (PetBuilder / BossBuilder and its Blender mesh) changed. It builds each voxel sculpt in the
mock (tools/robloxmock.lua) and measures it with the game's own PetBody.Measure (tools/bake_bodies.lua). --check writes
nothing and exits 1 when the file is not what a bake would write (the check hc_mf_bodies tests the same).
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import smoke  # noqa: E402

OUT = os.path.join(smoke.ROOT, "src", "client", "PetBodies.lua")


class A:
    strict_members = False
    echo = False
    no_watchdog = True
    fps = 30
    slice_limit = 600
    seeds = 5
    verbose = False
    quick = True


def main():
    name, eng = smoke.load_engine(None)
    load = lambda n: json.load(open(os.path.join(HERE, n), encoding="utf-8"))  # noqa: E731
    w = smoke.World(eng, name, "client", A(), load("roblox-api.json"), load("contract.json"), viewport=(1920, 1080))
    text, n = w.load_scenarios(["bake_bodies.lua"])["text"]()
    old = open(OUT, encoding="utf-8").read() if os.path.isfile(OUT) else None
    same = old == text
    print("%d bodies, %.1f KB, %s" % (n, len(text) / 1024, "unchanged" if same else "changed"))
    if "--check" in sys.argv:
        return 0 if same else 1
    if not same:
        with open(OUT, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
