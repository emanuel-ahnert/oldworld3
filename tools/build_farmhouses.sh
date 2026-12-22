#!/usr/bin/env bash
# Builds the farmhouses (tools/pipeline/farmhouse.py) into game/assets/buildings/farmhouse/.
# Usage: tools/build_farmhouses.sh [kind ...]
cd "$(dirname "$0")/.." || exit 1
[ $# -gt 0 ] || set -- grassland north mediterranean unholy undead
for k in "$@"; do
  blender -b -P tools/pipeline/farmhouse.py -- "game/assets/buildings/farmhouse/$k.glb" "$k" 2>&1 | grep -E "^FARMHOUSE|Error|Traceback|line " &
done
wait
