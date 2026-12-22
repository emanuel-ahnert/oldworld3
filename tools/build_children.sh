#!/usr/bin/env bash
# The towns' children (tools/pipeline/mh_body.py boy|girl): bodies, clothes and hair into
# game/assets/characters/mh/{boy,girl}. Needs MPFB (as mh_body.py does).
cd "$(dirname "$0")/.." || exit 1
work=$(mktemp -d)
make() {
  local k=$1 sex=$2 hair=$3 out=$work/$1 dst=game/assets/characters/mh/$1
  mkdir -p "$out" "$dst/gear"
  MH_GEAR_ONLY=cloth_robe,cloth_head,belt blender -b --python tools/pipeline/mh_body.py -- "$out" "$k" > "$out/log" 2>&1
  blender -b --python tools/pipeline/mh_hair.py -- "$out/body.glb" "$out" "$sex" "$hair" >> "$out/log" 2>&1
  grep -E "Error|Traceback|^HEAD|^HAIR|^STEALTH" "$out/log"
  cp "$out"/{body,shirt,trousers,shoes}.glb "$out"/hair*.glb "$dst/" && cp "$out"/gear/{cloth_robe,cloth_head,belt}.glb "$dst/gear/"
}
make boy male hair,hair_messy,hair_neat &
make girl female "${GIRL_HAIR:-}" &
wait
rm -rf "${work:?}"
