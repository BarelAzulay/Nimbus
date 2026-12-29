#!/usr/bin/env bash
# arc_scene.sh <film,second,name[,WxH]> ...   (film_meshes first: the shipped triangles)
P7="$(cd "$(dirname "$0")" && pwd)"; D="$P7/../evidence"
for s in "$@"; do IFS=';' read -r f t n z <<< "$s"
  py -3.12 tools/film_meshes.py --quiet "@$D/$f.txt.gz.keys" || exit 1
  py -3.12 "$P7/arc_scene.py" "$D/$f.txt.gz" "$t" "$n" $z || exit 1
done
