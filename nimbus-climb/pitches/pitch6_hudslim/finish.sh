#!/usr/bin/env bash
P6="$(cd "$(dirname "$0")" && pwd)"
[ -n "${1:-}" ] && { bash "$P6/render_img.sh" "$P6/$1" || exit 1; }
py -3.12 "$P6/draw2x.py" && py -3.12 "$P6/make_cards.py" "$(pwd)/tools/fixtures/fonts"
