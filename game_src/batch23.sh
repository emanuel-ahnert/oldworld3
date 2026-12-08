#!/usr/bin/env bash
# Batch 23 (2026-12-08): the Undead lands: tall mushroom trees (batch 22's had a stubby stalk,
# its cluster failed), a crow to sit in the dead trees, half-eaten cadavers, dead grass again
# (batch 22's was orange straw).
cd "$(dirname "$0")/raw"
T="seen from directly above, top down, flat even lighting, no shadows, stylized game texture, seamless tileable"
N3="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, base, pedestal, platform, cropped"
S3="three-quarter view, game asset, soft studio light"
img(){ gen3d image "$2" --negative "${3:-}" --seed $4 -o $1.png -q >/dev/null 2>&1 && echo "ok $1" || echo "FAIL $1"; }
mdl(){ gen3d model "$2" --negative "$N3" --seed $3 --faces $4 --texture 1024 -o $1.glb -q > $1.json 2>&1 && echo "ok $1" || echo "FAIL $1"; }
H="3D render of a single"
mdl undead/shroomtall "$H very tall thin diseased mushroom like a tree, a long slender slightly bent pale grey stalk with a ring, a small drooping sickly olive-brown cap with dark rot spots, $S3" 2301 8000
mdl undead/shroomtree2 "$H small group of two tall diseased mushrooms grown together, long bent pale stalks, sickly yellow-grey caps with purple rot blotches, small, centered, $S3" 2302 9000
mdl undead/crow "$H black crow perched, wings folded, side view, $S3" 2303 3000
mdl undead/cadaver "$H half eaten rotting human corpse lying on its back on the ground, torn grey rags, exposed ribs, pale grey skin, $S3" 2304 8000
mdl undead/cadaver2 "$H half eaten carcass of a dead horse lying on its side, exposed ribs, rotting grey hide, $S3" 2305 8000
img undead/deadgrass2 "close-up texture of short dense dead withered grass, dull grey-brown and dark olive-brown, rotten and matted, small patches of dark mud, $T" "green, lush, orange, golden, straw, stones, objects, text, flowers" 2306
echo BATCH23 DONE
