#!/usr/bin/env bash
# pitch7_arc: the REAL client code with the switch workspace.HudArc (HudArcMock.lua) on. Through the slot wrapper:
#   cd <worktree>/nimbus-climb ; PYTHONIOENCODING=utf-8 py -3.12 tools/hc_run.py --lane hc-hudarc --log L -- bash <this> <list>
# List line: <picture name without size> <hudslim or -> <hudarc or -> <scenario> <WxH> <scene or ->
# (scene: a name in scene/; with PB in the options its "np" twin without plates and the pets' places; "sky" = the tool's bright sky)
set -u
P7="$(cygpath -m "$(cd "$(dirname "$0")" && pwd)")"; OUT="C:/Users/elmoz/AppData/Local/Temp/pitch7_img"; mkdir -p "$OUT" "$P7/img/dump"
ok=0; bad=0
while read -r name slim arc scen size scene; do
  [ -z "${name:-}" ] && continue; case "$name" in \#*) continue;; esac
  b="$OUT/${name}_${size}"; args=(--size "$size")
  case "$size" in 1280x720|1920x1080) args+=(--no-touch);; *) args+=(--touch);; esac
  [ "$slim" != "-" ] && args+=(--hudslim "$slim")
  [ "$arc" != "-" ] && args+=(--hudarc "$arc" --hudarc-faces "$P7/scene/head_aurora_fox.png,$P7/scene/head_maple_fox.png")
  case "$scene" in
    -) ;; sky) args+=(--bg sky);; home) args+=(--bg-image "$P7/scene/home.png");;
    *) case "$arc" in
         *PB*) args+=(--bg-image "$P7/scene/${scene}np_${size}.png" --hudarc-heads "$P7/scene/${scene}_${size}.json");;
         *) args+=(--bg-image "$P7/scene/${scene}_${size}.png");; esac;;
  esac
  if py -3.12 tools/render_gui.py "$scen" "${args[@]}" --json "$b.json" -o "$b.png" -v > "$b.txt" 2>&1; then
    ok=$((ok+1)); cp -f "$b.png" "$P7/img/"; cp -f "$b.json" "$b.txt" "$P7/img/dump/"
    grep -h "Mock\]\|UNDER\|under the" "$b.txt" | head -3 | sed "s/^/$name $size: /"
  else bad=$((bad+1)); echo "FAILED $name $size"; tail -8 "$b.txt"; fi
done < "$1"
[ "${NO2X:-}" ] || py -3.12 "$P7/draw2x.py" "$1"
echo "renders ok $ok failed $bad"; [ $bad -eq 0 ]
