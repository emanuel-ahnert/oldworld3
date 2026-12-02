#!/usr/bin/env bash
# One screenshot -> the blurred picture of the outside for a dungeon's way out (small: only the
# colours and the horizon are left). Used by tools/dungeon_outside.sh.
#   tools/blur_outside.sh shot.png out.png
set -euo pipefail
magick "${1:?shot}" -resize 256x144! -blur 0x5 -modulate 105,110 "${2:?out}"
