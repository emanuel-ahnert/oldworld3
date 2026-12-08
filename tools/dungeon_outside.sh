#!/usr/bin/env bash
# The pictures of the outside in the dungeons' way out (shaders/daylight.gdshader): for each zone
# a screenshot from just in front of its dungeon's entrance looking away from it (no hero, no
# monsters, no HUD), made small and blurred, so only the colours and the horizon are left.
#   tools/dungeon_outside.sh [zone ...]      (default: every zone)
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
out=$root/game/assets/dungeon
mkdir -p "$out"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
zones=("$@")
[ ${#zones[@]} -eq 0 ] && zones=(grassland north desert ancient mediterranean unholy undead)
for z in "${zones[@]}"; do
  dist=5
  [ "$z" = ancient ] && dist=30      # (the pyramid's position is its middle: out past its face)
  "$root/tools/shot.sh" "$tmp/$z.png" 90 --start "$z" --at-lair --lair-dist $dist --no-enemies --nohud --no-hero \
    --cam-yaw 180 --cam-pitch -4 --zoom 2 | grep -E "SCRIPT|rror" || true
  "$root/tools/blur_outside.sh" "$tmp/$z.png" "$out/outside_$z.png"
  echo "outside: $z"
done
