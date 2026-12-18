#!/usr/bin/env bash
# Batch 24: the Undead lands' Necropolis dungeon (design/dungeons.md): its entrance, a great
# tomb-gate of dark stone, and the Undead King's crowned skull (worn over a skeleton's head).
cd "$(dirname "$0")/raw"
# The entrance: an image first with closed doors (an open dark doorway doesn't survive image-to-3D),
# as the Mausoleum's.
gen3d image "3D render of a massive ancient necropolis gate temple of dark grey stone, symmetrical front view, a wide flat-topped stone building with sloped walls, a tall rectangular doorway in the centre with heavy closed bronze doors green with age, carved stone skulls in a row along the lintel, two square stone towers flanking the doorway topped with skull carvings, broad stone steps up to the doors, solid weathered stone block walls, no windows, game asset, soft studio light" \
  --negative "flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, landscape, trees, grass, people, cropped, ruined, broken, open doorway, windows, gothic spires" \
  --object --seed 2401 -o undead/necropolis.image.png -q >/dev/null 2>&1 \
  && gen3d model --image undead/necropolis.image.png -o undead/necropolis.glb --seed 7 --faces 16000 --texture 2048 -q > undead/necropolis.json 2>&1 && echo "ok necropolis" || echo "FAIL necropolis"
gen3d model "3D render of a human skull with a lower jaw wearing a tall jagged crown of tarnished gold with sharp spikes, yellowed old bone, dark empty eye sockets with a faint green glow, only the crowned skull, side three-quarter view, game asset, soft studio light" \
  --negative "body, shoulders, torso, base, flat, 2D, multiple, pedestal, cushion" --seed 2402 --faces 6000 --texture 1024 -o undead/king_skull.glb -q > undead/king_skull.json 2>&1 && echo "ok king_skull" || echo "FAIL king_skull"
echo BATCH24 DONE
# The first necropolis came out an open sandstone archway: images again, a closed building of
# dark stone, picked from seeds 2403-2406.
for s in 2403 2404 2405 2406; do
gen3d image "3D render of a massive square tomb building of dark grey basalt blocks, symmetrical front view, a solid windowless block with thick sloping walls and a flat stepped roof, a deep doorway in the centre of the front wall closed by heavy green-tarnished bronze doors, a row of carved stone skulls along the lintel above the doors, two squat stone towers at the front corners each topped with a big stone skull, broad stone steps up to the doors, solid weathered stone, game asset, soft studio light" \
  --negative "flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, landscape, trees, grass, people, cropped, ruined, broken, open doorway, arch, archway, gate, columns, windows, sandstone, yellow, gothic spires" \
  --object --seed $s -o undead/necropolis_$s.image.png -q >/dev/null 2>&1 && echo "ok image $s" || echo "FAIL image $s"
done
# Picked: 2404 (a solid block, a doorway, skulls, broad steps).
gen3d model --image undead/necropolis_2404.image.png -o undead/necropolis2.glb --seed 7 --faces 16000 --texture 2048 -q > undead/necropolis2.json 2>&1 && echo "ok necropolis2" || echo "FAIL necropolis2"
# necropolis2's texture came out near black and blotchy: another model seed, and 2405. Picked
# necropolis3 (made matte: tools/pipeline/matte.py).
gen3d model --image undead/necropolis_2404.image.png -o undead/necropolis3.glb --seed 11 --faces 16000 --texture 2048 -q > undead/necropolis3.json 2>&1 && echo "ok necropolis3" || echo "FAIL necropolis3"
gen3d model --image undead/necropolis_2405.image.png -o undead/necropolis4.glb --seed 7 --faces 16000 --texture 2048 -q > undead/necropolis4.json 2>&1 && echo "ok necropolis4" || echo "FAIL necropolis4"
