#!/usr/bin/env bash
# Batch 26: the Necropolis as the Undead King's residence (design/dungeons.md 10b). Outside a
# palace-tomb, not a shrunken crypt; inside new pieces for its halls: the king's statue, skull
# columns, standing braziers, banners, heaps of his treasure, a funeral urn.
# Images first (seeds per piece), picked, then modelled.
cd "$(dirname "$0")/raw"
mkdir -p undead
N="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, landscape, trees, grass, people, cropped"
img(){ gen3d image "$2" --negative "$N, $3" --object --seed $4 -o undead/$1_$4.image.png -q >/dev/null 2>&1 && echo "ok $1 $4" || echo "FAIL $1 $4"; }
for s in 2601 2602 2603 2604; do
img necro_palace "3D render of a huge monumental palace-tomb of an undead king, a wide massive building of black basalt with a tall central gatehouse and two heavy square towers at the sides, a tall dark rectangular portal in the middle of the front facade standing directly on the ground, two giant statues of crowned skeletal kings with swords flanking the portal, a row of carved skulls along the cornice, green glowing runes, weathered dark stone, front three-quarter view, game asset, soft studio light" "stairs, staircase, steps, gothic, spires, cross, church, white marble, sandstone, egyptian, pyramid, open roof, ruins" $s
done
for s in 2611 2612 2613; do
img king_statue "3D render of a single tall statue of a skeletal king carved from black stone, standing upright on a square pedestal, wearing a tall crown with long spikes and a long cloak, both bony hands resting on the pommel of a great sword held point-down in front of him, weathered with yellow-green lichen, full figure, front three-quarter view, game asset, soft studio light" "gold, colorful, flesh, living, wings, multiple, broken" $s
done
for s in 2621 2622 2623; do
img skull_column "3D render of a single tall round column of black basalt, its capital carved as a ring of skulls under a square slab, a square stepped base, the shaft fluted, weathered dark stone with yellow-green lichen, full column, game asset, soft studio light" "broken, ruin, gold, marble, white, greek temple, multiple, arch" $s
done
for s in 2631 2632 2633; do
img brazier "3D render of a single tall standing brazier of dark tarnished bronze, a wide shallow bowl held up by three long curved clawed legs, the bowl's rim decorated with small skulls, no fire, empty bowl, full object, game asset, soft studio light" "fire, flames, smoke, gold, shiny, table, multiple" $s
done
for s in 2641 2642 2643; do
img banner "3D render of a single long hanging banner of tattered dark purple cloth with a golden crowned skull emblem, hanging straight down from a black iron rod with skull finials, frayed bottom edge, front view, game asset, soft studio light" "pole, flag waving, wind, wall, multiple, people" $s
done
for s in 2651 2652 2653; do
img treasure "3D render of a single heap of ancient gold treasure, a pile of gold coins with golden goblets, a jewelled crown, gold plates, a small chest overflowing with coins and a few skulls among the gold, full object, game asset, soft studio light" "table, room, floor, multiple heaps, cartoon" $s
done
for s in 2661 2662 2663; do
img urn "3D render of a single tall ancient funeral urn of black stone with a lid, round and wide-bellied, two handles shaped as bones, a band of carved skulls round its belly, tarnished bronze rim, standing on a small foot, game asset, soft studio light" "flowers, vase, colorful, painted, greek, multiple" $s
done
echo IMAGES DONE
# The Undead King's crown, its spikes 2.8 times as long (only the ring, not the skull's dome):
#   blender -b --python tools/pipeline/crown_spikes.py -- assets/characters/skeleton/king_skull.glb out.glb 0.14 2.8 0.74
# Picked: king_statue 2611 (cloaked, a staff, on a pedestal), skull_column 2621 (square, skulls on
# the capital), brazier 2631 (skull handles, clawed legs), banner 2641 (purple, a gold skull, a
# gold rod), treasure 2651 (a chest with a gold skull, coins spilling). (The palace and the urn:
# batch26b.sh.)
mdl(){ gen3d model --image undead/$1.image.png -o undead/$2.glb --seed 7 --faces $3 --texture 1024 -q > undead/$2.json 2>&1 && echo "ok $2" || echo "FAIL $2"; }
mdl king_statue_2611 king_statue 8000
mdl skull_column_2621 skull_column 3000
mdl brazier_2631 brazier 5000
mdl banner_2641 banner 3000
mdl treasure_2651 treasure 8000
echo MODELS DONE
