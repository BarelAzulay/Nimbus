#!/usr/bin/env bash
# the raid scenes behind the HUD: film_meshes first (the shipped triangles), then the moments
P6="$(cd "$(dirname "$0")" && pwd)"; D="$P6/../evidence/meleefix/film/dump"
for s in "$@"; do IFS=, read -r f t n <<< "$s"
  py -3.12 tools/film_meshes.py --quiet "@$D/$f.txt.gz.keys" || exit 1
  py -3.12 "$P6/scene_backdrop.py" "$D/$f.txt.gz" "$t" "$n" || exit 1
done
