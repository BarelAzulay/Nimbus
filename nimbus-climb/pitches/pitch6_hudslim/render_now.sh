#!/usr/bin/env bash
# pitch6_hudslim (owner words 84: too many, too big bars): "now" renders with the REAL client code of the worktree
# this is run from (hc-hudslim = held-calls 8fe44681 + the lane name). Run ONLY through the slot wrapper:
#   cd "<Nimbus>/.worktrees/hc-hudslim/nimbus-climb" && PYTHONIOENCODING=utf-8 py -3.12 tools/hc_run.py --lane hc-hudslim \
#      --log "<pitch6>/logs/<name>.log" -- bash "<pitch6>/render_now.sh" "<pitch6>/now_list.txt" [out-subfolder]
# List line: <scenario> <WxH> [render_gui flags]. Output: <sub>/<scenario ':'->'-'>_<WxH>.png + .json (the GUI dump).
# dump_gui.lua writes the --json with Lua's io.open, which cannot open the Desktop folder's Hebrew name: render into an
# ASCII temp folder first, then copy.
set -u
P6="$(cd "$(dirname "$0")" && pwd)"
LIST="${1:-$P6/now_list.txt}"
SUB="${2:-now}"
FINAL="$P6/$SUB"
OUT="${RENDER_TMP:-C:/Users/elmoz/AppData/Local/Temp/pitch6_hudslim_$SUB}"
mkdir -p "$OUT" "$FINAL"
trap 'cp -f "$OUT"/* "$FINAL"/ 2>/dev/null; echo "copied $(ls "$OUT" | wc -l) files to $SUB/"' EXIT
echo "### src = $(git rev-parse --short HEAD) ($(git rev-parse --abbrev-ref HEAD)), cwd $(pwd)"
ok=0; bad=0
while read -r scen size extra; do
  [ -z "${scen:-}" ] && continue
  case "$scen" in \#*) continue;; esac
  tag="${scen//:/-}"
  base="$OUT/${tag}_${size}"
  if py -3.12 tools/render_gui.py "$scen" --size "$size" ${extra:-} --json "$base.json" -o "$base.png" > "$base.txt" 2>&1; then
    echo "render $scen $size ${extra:-} ok"; ok=$((ok+1))
  else
    echo "render $scen $size ${extra:-} FAILED (see $(basename "$base").txt)"; tail -5 "$base.txt"; bad=$((bad+1))
  fi
done < "$LIST"
echo "renders ok: $ok, failed: $bad"
[ "$bad" -eq 0 ]
