#!/usr/bin/env bash
# Batch 22 (2026-12-08): the Undead lands again: tree-sized diseased mushrooms in place of the
# pale sick trees (a white mass, neither leaves nor wood), and dead brown grass.
cd "$(dirname "$0")/raw"
T="seen from directly above, top down, flat even lighting, no shadows, stylized game texture, seamless tileable"
N3="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, base, pedestal, platform, cropped"
S3="three-quarter view, game asset, soft studio light"
img(){ gen3d image "$2" --negative "${3:-}" --seed $4 -o $1.png -q >/dev/null 2>&1 && echo "ok $1" || echo "FAIL $1"; }
mdl(){ gen3d model "$2" --negative "$N3" --seed $3 --faces $4 --texture 1024 -o $1.glb -q > $1.json 2>&1 && echo "ok $1" || echo "FAIL $1"; }
H="3D render of a single"
mdl undead/shroomtree "$H giant tree-sized diseased mushroom with a tall thick pale grey stalk and a wide drooping sickly olive-brown cap covered in dark rotten spots and pustules, slimy, $S3" 2201 8000
mdl undead/shroomtree2 "$H giant tree-sized cluster of three tall diseased mushrooms with long bent stalks and sickly yellow-grey caps with purple rot blotches and dripping gills, $S3" 2202 9000
img undead/deadgrass "close-up texture of dead withered brown and grey-brown grass, dry and rotten, with a few sickly yellow-olive tufts and patches of dark bare mud, $T" "green, lush, stones, objects, text, flowers" 2203
echo BATCH22 DONE
