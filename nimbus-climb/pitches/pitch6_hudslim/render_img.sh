#!/usr/bin/env bash
# pitch6_hudslim, the builder's pictures: the REAL client code with one switch (workspace.HudSlim) on. Through the slot wrapper:
#   cd <worktree>/nimbus-climb ; PYTHONIOENCODING=utf-8 py -3.12 tools/hc_run.py --lane hc-hudslim --log L -- bash <this> <list file>
# List line: <picture name without size> <options or -> <scenario> <WxH> <scene or ->
set -u
P6="$(cd "$(dirname "$0")" && pwd)"; OUT="C:/Users/elmoz/AppData/Local/Temp/pitch6_img"; mkdir -p "$OUT" "$P6/img" "$P6/img/dump"
ok=0; bad=0
while read -r name opts scen size scene; do
  [ -z "${name:-}" ] && continue; case "$name" in \#*) continue;; esac
  b="$OUT/${name}_${size}"; args=(--size "$size")
  case "$size" in 1280x720|1920x1080) args+=(--no-touch);; *) args+=(--touch);; esac
  [ "$opts" != "-" ] && args+=(--hudslim "$opts")
  case "$scene" in -) ;; home) args+=(--bg-image "$P6/scene/home.png");; *) args+=(--bg-image "$P6/scene/${scene}_${size}.png");; esac
  if py -3.12 tools/render_gui.py "$scen" "${args[@]}" --json "$b.json" -o "$b.png" -v > "$b.txt" 2>&1; then
    ok=$((ok+1)); cp -f "$b.png" "$P6/img/"; cp -f "$b.json" "$b.txt" "$P6/img/dump/"
    grep -h "HudSlimMock\]\|UNDER\|under the" "$b.txt" | head -3 | sed "s/^/$name $size: /"
  else bad=$((bad+1)); echo "FAILED $name $size"; tail -8 "$b.txt"; fi
done < "$1"
echo "renders ok $ok failed $bad"; [ $bad -eq 0 ]
