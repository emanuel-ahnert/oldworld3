#!/usr/bin/env bash
# Title screen paintings: one per start zone and class (7 x 9), comic style, SDXL on the GPU
# box (`gen3d image`), the hero placed on the left by an OpenPose figure (pose.png, 1344x768:
# the menu panels sit in the middle). Written to game/assets/ui/title/<zone>_<class>.jpg
# (1920x1080); title.gd falls back to the zone's screenshot where one is missing. Heroes without
# weapons (SDXL drew them misaligned). The land comes before the style: SDXL reads about 77
# tokens and cut it off after a longer hero text.
#   tools/title/make_titles.sh [zone] [class]       (default: all; existing ones are kept)
#   SEED_SHIFT=500 ...: other seeds (delete a picture first to make it again)
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
out=$root/game/assets/ui/title
raw=$root/spike/img/title
mkdir -p "$out" "$raw"

STYLE="comic book style fantasy illustration, bold ink outlines, vibrant cel shading, dramatic sky, epic wide landscape, a lone unarmed hero with empty hands standing on the left side of the picture, three-quarter view, full figure, detailed background, masterpiece"
NEG="text, letters, logo, watermark, signature, frame, border, multiple people, crowd, blurry, photo, 3d render, deformed hands, extra limbs, cropped head, feather headdress, animal head, wolf, two people, weapon, sword, shield, staff, bow, arrows, quiver, dagger, knife, hammer, axe, spear, mace, wand"

declare -A ZONE=(
  [grassland]="green rolling meadows, a cozy village with red tiled roofs and half-timbered houses behind a wooden palisade, beech and linden trees, a dirt road, summer"
  [north]="snowy mountains, deep snow, snow-laden pine forest, nordic log houses with steep roofs behind a palisade, cold blue light, falling snow"
  [desert]="golden sand dunes, white domed mud houses, palm trees, a desert village, hot sun, heat haze, red rock cliffs far away"
  [ancient]="ancient sandstone ruins and great pyramids in the desert, obelisks, palm trees by an oasis, warm sunset"
  [mediterranean]="mediterranean coast, olive groves and tall cypress trees, terracotta roofed villas, a smoking volcano in the distance, turquoise sea, bright summer light"
  [unholy]="dark cursed forest, dead twisted trees and black pines, gothic ruined chapel, graveyard, thick sickly green mist, blood red moon"
  [undead]="diseased plague land, sickly yellow-green grass, pale rotting trees with mold, giant pale mushrooms, bone huts, a black necromancer tower with glowing green windows, yellow-green fog"
)
declare -A HERO=(
  [warrior]="a knight in steel plate armor, red cloak, pointed helmet with an open T-shaped eye slit, facing the viewer"
  [mage]="a mage in flowing blue and violet robes with a tall hat, magic frost and fire swirling around the open hands"
  [rogue]="a rogue in dark leather armor and a hood with a mask over the face, a dark cloak"
  [priest]="a priest in white and gold robes with a holy symbol, soft golden light around the hands"
  [paladin]="a paladin in golden plate armor with a white tabard and a cape, radiant holy aura"
  [warlock]="a warlock in black and purple robes with horned shoulder pads, green fel fire in the hand, a shadowy demon familiar"
  [hunter]="a hunter in green leather and fur with a hooded cloak, a small falcon perched on the shoulder"
  [druid]="a bearded human druid in a plain brown hooded robe with a wreath of leaves on the head, a small glowing seed of light in the open hand"
)
# The shaman is Native American and dressed for each zone after a people from similar country:
# Great Plains, Arctic, Southwest, Maya, California coast, Northeast Woodlands, Pacific
# Northwest. Own short texts with the style first (a longer one lost the style or the clothes),
# a larger and broader pose (pose_large.png: without a cloak he looked small next to the other
# heroes) and the seed each picture was picked from.
SHAMAN_STYLE="comic book illustration, bold ink outlines, vibrant cel shading, one large rugged middle-aged"
SHAMAN_NEG="woman, female, photo, two people, second figure, back view, weapon, staff, text, frame, deformed hands, beard"
declare -A SHAMAN=(
  [grassland]="Native American Plains man, square jaw, black braids, eagle feather headdress, fringed tan buckskin shirt with beadwork, buckskin leggings, moccasins"
  [north]="Native Alaskan Inuit man, brown skin, square jaw, long black hair, brown caribou fur parka with fur hood and white zigzag trim, fur trousers, fur mittens, sealskin boots, bone necklace"
  [desert]="Navajo man, square jaw, red cloth headband, long black hair, dark red velvet long-sleeved shirt, turquoise necklaces, silver concho belt, white trousers, moccasins"
  [ancient]="muscular Maya man, square jaw, green quetzal feather headdress, jade collar, short red woven cloak, white patterned kilt, sandals"
  [mediterranean]="muscular Native Californian man, square jaw, long black hair, white shell bead necklaces, brown otter fur cape on the shoulders, deerskin kilt, sandals"
  [unholy]="Native American Iroquois man, copper skin, square jaw, black braids, small feathered cap, fringed tan buckskin shirt, red blanket over one shoulder, beaded belt, leggings, moccasins"
  [undead]="Native American Tlingit man, copper skin, square jaw, long black braids, woven cedar bark headband, red and black totem pattern blanket cloak with fringe, bone necklace, trousers, leather boots"
)
declare -A SHAMAN_LAND=(
  [grassland]="green meadows, half-timbered houses with red roofs, beech trees, summer"
  [north]="snowy mountains, pine forest, old log houses, falling snow, blue sky"
  [desert]="golden sand dunes, white domed adobe huts, palm trees, blue sky"
  [ancient]="great pyramids, obelisks, sandstone temple ruins, oasis, sunset"
  [mediterranean]="turquoise sea, cypress trees, old stone houses with terracotta roofs, smoking volcano"
  [unholy]="dark haunted forest at night, black twisted trees, gothic chapel ruin, gravestones, thick green fog, full moon"
  [undead]="giant pale mushrooms, swamp, dark tower with green glowing windows, yellow-green fog"
)
declare -A SHAMAN_NOT=(
  [grassland]="bare chest, bare legs"
  [north]="modern jacket, zipper, buttons, pockets, open coat, blue clothes, animal"
  [desert]="hat, jeans, short sleeves, modern house, glass windows"
  [ancient]="dress, gown, long skirt"
  [mediterranean]="blue robe, feathers, dress, modern house"
  [unholy]="desert, orange sky, comic panels, pale skin, green skin, zombie, bare chest"
  [undead]="pale skin, european, hat, dress, bare feet, hidden face"
)
declare -A SHAMAN_SEED=([grassland]=33 [north]=65 [desert]=44 [ancient]=52 [mediterranean]=42 [unholy]=71 [undead]=52)
ZONES=(grassland north desert ancient mediterranean unholy undead)
CLASSES=(warrior mage rogue priest paladin warlock hunter shaman druid)
[ $# -ge 1 ] && ZONES=("$1")
[ $# -ge 2 ] && CLASSES=("$2")

i=0
for z in "${ZONES[@]}"; do
  for c in "${CLASSES[@]}"; do
    i=$((i + 1))
    dst=$out/${z}_${c}.jpg
    [ -f "$dst" ] && continue
    png=$raw/${z}_${c}.png
    style=$STYLE neg=$NEG
    # The warrior facing the viewer (three-quarter views turned his legs the wrong way round).
    # Seed 3102 for grassland, desert, ancient, unholy (picked from several); north and
    # mediterranean are the earlier three-quarter ones. Hunters (but unholy): seed 4043, with
    # NEG + "large bird, eagle, flying bird, spread wings" (the falcon was too big).
    if [ "$c" = warrior ]; then style=${STYLE/three-quarter view/front view}; neg="$NEG, back view, seen from behind, two knights, second figure"; fi
    seed=$((1000 + i + ${SEED_SHIFT:-0})) pose=pose.png text="${HERO[$c]:-}, ${ZONE[$z]}, $style"
    if [ "$c" = shaman ]; then
      seed=$((SHAMAN_SEED[$z] + ${SEED_SHIFT:-0})) pose=pose_large.png neg="${SHAMAN_NOT[$z]}, $SHAMAN_NEG"
      text="$SHAMAN_STYLE ${SHAMAN[$z]}, standing on the left, ${SHAMAN_LAND[$z]}, wide landscape"
    fi
    gen3d image -q -o "$png" --seed "$seed" --negative "$neg" \
      --control "$here/$pose" --control-type openpose --control-scale 0.75 --control-end 0.6 \
      "$text"
    magick "$png" -resize 1920x1080^ -gravity center -extent 1920x1080 -quality 88 "$dst"
    echo "made $dst"
  done
done
