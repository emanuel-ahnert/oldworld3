#!/usr/bin/env bash
# The goblins, the ice troll, the yeti, the walking dead and the abomination (tools/pipeline/mh_kinds.py, mh_body.py, mh_creature_gear.py):
# bodies and what they wear into game/assets/characters/mh/{goblin,troll,yeti,corpse,brute}. Needs MPFB.
#   tools/build_creatures_mh.sh [goblin troll yeti corpse brute]      GEAR_ONLY=1: only the gear, on the bodies kept in $CREATURE_WORK
cd "$(dirname "$0")/.." || exit 1
work=${CREATURE_WORK:-$(mktemp -d)}
make() {
  local k=$1 out=$work/$1 dst=game/assets/characters/mh/$1
  mkdir -p "$out" "$dst"
  [ -n "${GEAR_ONLY:-}" ] || blender -b --python tools/pipeline/mh_body.py -- "$out" "$k" > "$out/log" 2>&1
  blender -b --python tools/pipeline/mh_creature_gear.py -- "$out" "$k" > "$out/gear.log" 2>&1
  grep -hE "Error|Traceback|^CREATURE" "$out/log" "$out/gear.log" | grep -v '^ERROR MeshOpt'
  cp "$out"/*.glb "$dst/"
}
for k in ${*:-goblin troll yeti corpse brute}; do make "$k" & done
wait
[ -n "${CREATURE_WORK:-}" ] || rm -rf "${work:?}"
