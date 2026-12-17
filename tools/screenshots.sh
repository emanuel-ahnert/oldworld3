#!/usr/bin/env bash
# Retakes the README's screenshots (docs/screenshots/*.jpg): every playable class, every zone, most of
# them in a fight. Each shot is a scripted test run (tools/shot.sh: a hidden workspace, High
# quality at native resolution), saved as a 1280 px JPEG. Needs ImageMagick.
#   tools/screenshots.sh            all of them
#   tools/screenshots.sh NAME...    only these
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
out=$root/docs/screenshots
raw=${TMPDIR:-/tmp}/oldworld3-shots
mkdir -p "$out" "$raw"

# name | frame | game arguments (the caption lives in README.md)
SHOTS=$(cat <<'EOF'
warrior-whirlwind|222|--class warrior --level 12 --start mediterranean --beach --fight crab --near 2 --class-head --weapon greatsword --dye steel --plain --whirl --press-at 200 --whirl-move strafe_right --time 0.66 --cam-world-yaw 270 --zoom 7
mage-arcane-blizzard|300|--class mage --level 14 --start desert --fight scorpion --hold 14 --nobot --casts arcane_power@140,blizzard@200 --cam-yaw 320 --zoom 9
priest-shadowform|250|--class priest --level 8 --start undead --fight ghoul --hold 9 --nobot --casts shadowform@140,mind_flay@170 --cam-yaw 25 --zoom 5
priest-cyclops|250|--class priest --level 12 --start mediterranean --fight cyclops --near 12 --nobot --weapon dagger --casts shadowform@140,mind_flay@165 --cam-yaw 30 --zoom 7
coast-mediterranean|160|--class rogue --level 5 --start mediterranean --beach --no-enemies --time 0.4 --cam-yaw 300 --zoom 8
warlock-hellfire|204|--class warlock --level 8 --start mediterranean --fight crab --hold 14 --nobot --casts hellfire_rain@150 --cam-yaw 15 --zoom 7
mage-icetroll|172|--class mage --level 8 --start north --fight ice_troll --hold 10 --nobot --casts ice_bolt@150 --cam-yaw 30 --zoom 5 --time 0.45
rogue-corsairs|190|--class rogue --level 5 --start mediterranean --fight corsair --cam-yaw 40 --zoom 5
warrior-deathknight|190|--class warrior --level 6 --start undead --fight death_knight --cam-yaw 40 --zoom 5
mage-fireball|172|--class mage --level 10 --start ancient --fight tomb_guardian --hold 10 --nobot --casts fireball@150 --cam-yaw 25 --zoom 5
priest-ward|260|--class priest --level 8 --start mediterranean --fight hoplite --nobot --hold 9 --casts ward_of_light@140,smite@170 --cam-yaw 40 --zoom 5.5
warlock-vampire|240|--class warlock --level 8 --start unholy --fight vampire --hold 10 --nobot --casts drain_life@170 --cam-yaw 20 --zoom 5 --time 0.5
sandstorm-desert|200|--class warrior --level 8 --start desert --fight scorpion --storm 1 --cam-yaw 30 --zoom 6
rain-grassland|200|--class rogue --level 5 --start grassland --fight boar --storm 1 --cam-yaw 30 --zoom 6
snow-north|200|--class priest --level 8 --start north --fight snow_wolf --storm 1 --cam-yaw 30 --zoom 6
camp-grassland|200|--class warrior --level 4 --start grassland --camp --no-enemies --time 0.72 --cam-yaw 120 --zoom 4
graveyard-unholy|150|--class priest --level 6 --start unholy --at-graveyard --no-enemies --time 0.5 --cam-yaw 180 --zoom 7
world-map|150|--class mage --level 8 --start grassland --no-enemies --map
EOF
)

want=" $* "
while IFS='|' read -r name frame args; do
  [ -z "$name" ] && continue
  if [ $# -gt 0 ] && [[ "$want" != *" $name "* ]]; then continue; fi
  echo "== $name"
  # shellcheck disable=SC2086
  "$root/tools/shot.sh" "$raw/$name.png" "$frame" --mute --quality High --scale 1.0 --gear rare --nohelp $args \
    | grep -E '^(ok|STATE|FIGHT)|SCRIPT ERROR' || true
  [ -f "$raw/$name.png" ] && magick "$raw/$name.png" -resize 1280x -quality 85 "$out/$name.jpg" && echo "-> docs/screenshots/$name.jpg"
done <<< "$SHOTS"
