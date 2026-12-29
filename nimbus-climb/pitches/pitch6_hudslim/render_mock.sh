#!/usr/bin/env bash
# pitch6_hudslim: draw the designer's sketches (build_mock.py's edited dumps) with render_gui.py. Run through the slot
# wrapper from the hc-hudslim worktree's nimbus-climb:
#   PYTHONIOENCODING=utf-8 py -3.12 tools/hc_run.py --lane hc-hudslim --log "<pitch6>/logs/<name>.log" -- bash "<pitch6>/render_mock.sh" [glob]
set -u
P6="$(cd "$(dirname "$0")" && pwd)"
PAT="${1:-*}"
ok=0; bad=0
for f in "$P6"/mock/$PAT.json; do
  [ -f "$f" ] || continue
  out="${f%.json}.png"
  if py -3.12 tools/render_gui.py "$f" -o "$out" > "${f%.json}.txt" 2>&1; then ok=$((ok+1)); else echo "FAILED $(basename "$f")"; tail -3 "${f%.json}.txt"; bad=$((bad+1)); fi
done
echo "mock renders ok: $ok, failed: $bad"
[ "$bad" -eq 0 ]
