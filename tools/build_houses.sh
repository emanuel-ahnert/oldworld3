#!/usr/bin/env bash
# Builds the towns' houses (tools/pipeline/<land>_houses.py) into game/assets/buildings/<land>/.
#   tools/build_houses.sh LAND [house ...]     LAND: med grass north desert ancient unholy undead (the towns), grave shrine barn smithy, or all
#   tools/build_houses.sh textures             their textures (game/assets/buildings/tex/)
# HOUSES_OUT overrides game/assets/buildings.
cd "$(dirname "$0")/.." || exit 1
out=${HOUSES_OUT:-game/assets/buildings}
if [ "$1" = textures ]; then mkdir -p "$out/tex"; exec python3 tools/pipeline/house_textures.py "$out/tex"; fi
lands=$1; shift
[ "$lands" = all ] && lands="med grass north desert ancient unholy undead grave shrine barn smithy"
for land in $lands; do
  mkdir -p "$out/$land"
  for k in ${*:-$(sed -n 's/^HOUSES = .*for f in (\(.*\))}.*/\1/p' "tools/pipeline/${land}_houses.py" | tr -d ,)}; do
    echo "$land $k"
  done
done | xargs -P 6 -L 1 bash -c 'blender -b -P "tools/pipeline/$1_houses.py" -- "$0/$1" "$2" 2>&1 | grep -E "^HOUSE|Error|line [0-9]" | grep -v INFO' "$out"
