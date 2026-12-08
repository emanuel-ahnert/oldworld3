#!/usr/bin/env bash
# Batch 23b (2026-12-08): the crow again, sitting (batch 23's flew, wings spread).
cd "$(dirname "$0")/raw"
N3="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, base, pedestal, platform, cropped, flying, spread wings, open wings, in flight"
S3="three-quarter view, game asset, soft studio light"
mdl(){ gen3d model "$2" --negative "$N3" --seed $3 --faces $4 --texture 1024 -o $1.glb -q > $1.json 2>&1 && echo "ok $1" || echo "FAIL $1"; }
mdl undead/crow2 "3D render of a single black crow sitting still, wings folded tightly against its body, compact round body, standing on two feet, beak forward, small bird, $S3" 2311 3000
mdl undead/crow3 "3D render of a single black raven perched and resting, wings closed, tail down, side view, $S3" 2312 3000
echo BATCH23B DONE
