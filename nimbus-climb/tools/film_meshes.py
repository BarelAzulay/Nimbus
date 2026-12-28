#!/usr/bin/env python3
"""film_meshes.py: the real triangles of the game's Blender meshes for the melee films (tools/film_melee.py).

    py -3.12 tools/film_meshes.py KEY [KEY ...]        build what is missing in blender/out (git-ignored), check all
    py -3.12 tools/film_meshes.py --check KEY ...      only check

The kit (blender/build_all.py) makes each mesh from the committed catalog with plain Python: no Blender is started.
This wrapper runs its --no-export build with the generated Lua and the index sent to a scratch folder, so nothing
that is committed changes. A key passes only when its contentHash (every corner to 1e-4 stud, every vertex colour,
every part name) equals the ContentHash in src/shared/MeshManifests/<key>.lua: the shape the game ships.
"""
import contextlib
import io
import json
import os
import re
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "blender", "out")
LUA = os.path.join(ROOT, "src", "shared", "MeshManifests")


def shipped_hash(key):
    try:
        with open(os.path.join(LUA, key + ".lua"), encoding="utf-8") as fh:
            m = re.search(r'ContentHash = "([0-9a-f]+)"', fh.read())
            return m and m.group(1)
    except OSError:
        return None


def built_hash(key):
    try:
        with open(os.path.join(OUT, key + ".manifest.json"), encoding="utf-8") as fh:
            h = json.load(fh).get("contentHash")
        return h if os.path.isfile(os.path.join(OUT, key + ".tris.json.gz")) else None
    except (OSError, ValueError):
        return None


def ok(key):
    h = shipped_hash(key)
    return h is not None and h == built_hash(key)


def build(keys):
    """builds the keys that are missing or stale; returns {key: problem} (empty = all equal to what the game ships)"""
    todo = [k for k in keys if not ok(k)]
    bad = {}
    if todo:
        sys.dont_write_bytecode = True
        sys.path.insert(0, os.path.join(ROOT, "blender"))
        import build_all as B
        scratch = tempfile.mkdtemp(prefix="film_meshes_")
        B.LUA_DIR = os.path.join(scratch, "lua")
        B.INDEX = os.path.join(scratch, "meshes.json")
        entries = {}
        for cls, cat in B.load_catalogs().items():
            for e in cat.get("keys") or cat.get("entries") or []:
                e = dict(e, _class=cls)
                entries[e["key"]] = (cat, e)
        b = B.Builder(export=False, verbose=False)
        for k in todo:
            if k not in entries:
                bad[k] = "no catalog entry"
                continue
            cat, e = entries[k]
            try:
                with contextlib.redirect_stdout(io.StringIO()):  # (its "no FBX" warning is the point here)
                    b.run(e, B.resolve_budget(cat, e))
            except Exception as exc:  # one bad key never hides the others
                bad[k] = "build failed: %s" % str(exc).splitlines()[0][:200]
    for k in keys:
        if k not in bad and not ok(k):
            bad[k] = "contentHash %s, the game ships %s" % (built_hash(k), shipped_hash(k))
    return bad


if __name__ == "__main__":
    args = []
    for a in sys.argv[1:]:
        if a.startswith("@"):  # (a file with the keys)
            with open(a[1:]) as fh_:
                args += fh_.read().split()
        elif not a.startswith("--"):
            args.append(a)
    if not args:
        sys.exit(__doc__)
    problems = {k: "not built" for k in args if not ok(k)} if "--check" in sys.argv else build(args)
    for k in args:
        if k in problems or "--quiet" not in sys.argv:
            print("%-6s %s %s" % ("BAD" if k in problems else "same", k, problems.get(k, "")))
    print("%d of %d meshes are the ones the game ships (contentHash)" % (len(args) - len(problems), len(args)), flush=True)
    sys.exit(1 if problems else 0)
