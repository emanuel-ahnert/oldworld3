#!/usr/bin/env bash
# Batch 15: the Unholy lands' Mausoleum dungeon (design/dungeons.md): ghoul, zombie and vampire
# lord outfits (baked onto the base body by tools/pipeline/outfit.py), the mausoleum building.
cd "$(dirname "$0")/raw"
N3="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, base, pedestal, cropped"
S3="three-quarter view, game asset, soft studio light"
D=../../spike/control/depth.png
SC="front view, stylized fantasy game character, hand-painted texture style"
mdl(){ gen3d model "$2" --negative "$N3" --seed $3 --faces $4 --texture 1024 -o $1.glb -q > $1.json 2>&1 && echo "ok $1" || echo "FAIL $1"; }
out(){ name=$1; seed=$2; prompt=$3
  gen3d image "$prompt, $SC" --object --control $D --control-scale 0.6 --control-end 0.75 --seed $seed -o ${name}.png -q >/dev/null 2>&1 \
  && gen3d model --image ${name}.png -o ${name}.glb --seed 7 --faces 60000 --texture 2048 -q > ${name}.json 2>&1 && echo "ok $name" || echo "FAIL $name"; }
out unholy/ghoul 1501 "full body ghoul, a gaunt emaciated undead with grey-green skin, long clawed fingers, a tattered dark loincloth and rags, bald head, sunken yellow eyes, no weapon"
out unholy/zombie 1502 "full body rotting zombie peasant in a torn dirty linen shirt and ragged brown trousers, grey-green decaying skin, messy dark hair, bare feet, no weapon"
out unholy/vampirelord 1503 "full body vampire lord in ornate black armor with crimson trim and a long cape with a high red-lined collar, pale skin, long white hair, no weapon"
mdl unholy/mausoleum "3D render of a large gothic stone mausoleum with columns, a steep pointed slate roof and heavy dark iron double doors, $S3" 1511 14000
# The mausoleum again (its doorway was torn in the first model): an image first, with closed
# iron doors (an open, dark doorway doesn't survive image-to-3D), picked from seeds 1521-1524.
gen3d image "3D render of a gothic stone mausoleum, symmetrical front view, a tall pointed stone archway in the centre of the front wall with large closed black iron double doors, two thick stone pillars flanking the doorway, three stone steps up to the doors, steep gabled slate roof, solid weathered grey stone block walls, no windows, game asset, soft studio light" \
  --negative "flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, landscape, trees, grass, people, cropped, ruined, broken, open doorway, windows" \
  --object --seed 1521 -o unholy/mausoleum2.image.png -q >/dev/null 2>&1 \
  && gen3d model --image unholy/mausoleum2.image.png -o unholy/mausoleum2.glb --seed 7 --faces 16000 --texture 2048 -q > unholy/mausoleum2.json 2>&1 && echo "ok mausoleum2" || echo "FAIL mausoleum2"
echo BATCH15 DONE
