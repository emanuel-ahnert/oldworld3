#!/usr/bin/env bash
# Batch 26b: the Undead King's palace-tomb again (batch26's came out towers, an open fortress
# and an inside view): one massive solid building, its door on the ground.
cd "$(dirname "$0")/raw"
N="flat, 2D, painting, illustration, drawing, sketch, multiple buildings, group, landscape, trees, grass, people, cropped, stairs, staircase, steps, courtyard, open roof, ruins, gothic spires, cross, church, sandstone, egyptian, interior"
img(){ gen3d image "$2" --negative "$N" --object --seed $3 -o undead/$1_$3.image.png -q >/dev/null 2>&1 && echo "ok $1 $3" || echo "FAIL $1 $3"; }
for s in 2605 2606 2607; do
img necro_palace "3D render of a massive mausoleum palace of an undead king, a huge solid cube-shaped building of black basalt with a stepped pyramidal roof crowned by a giant stone skull wearing a spiked crown, a deep portico of thick square pillars across its front, a tall dark doorway at ground level behind the pillars, statues of skeletal kings at the front corners, a carved frieze of skulls, green glowing runes, isolated on a plain light grey background, front three-quarter view, game asset, soft studio light" $s
done
for s in 2608 2609 2610; do
img necro_palace "3D render of an enormous dark temple-tomb, a broad solid block of black stone with sloping walls like a fortress, a huge recessed gateway in the middle of its front with a tall dark door at ground level flanked by two colossal statues of crowned skeleton kings, battlements of carved skulls along the top, a squat central tower with a spiked crown, isolated on a plain light grey background, front three-quarter view, game asset, soft studio light" $s
done
echo PALACE IMAGES DONE
