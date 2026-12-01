#!/usr/bin/env bash
# Batch 16: farms (design/world.md): a pig (rigged like the boar: tools/build_creatures.sh), a
# barn, the crops of the fields (wheat for the grasslands, pumpkins for the Unholy lands; the
# Mediterranean's fields are the lavender already there).
cd "$(dirname "$0")/raw"
mkdir -p farm
N3="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, base, pedestal, cropped"
S3="three-quarter view, game asset, soft studio light"
mdl(){ gen3d model "$2" --negative "$N3${4:+, $4}" --seed $3 --faces ${5:-8000} --texture 1024 -o $1.glb -q > $1.json 2>&1 && echo "ok $1" || echo "FAIL $1"; }
mdl farm/pig "3D render of a plump pink farm pig with a curly tail standing on all four legs, side three-quarter view, full body, stylized fantasy game creature, $S3" 1601 "lying, boar, tusks"
mdl farm/barn "3D render of a medieval wooden farm barn with dark weathered planks, a steep thatched roof and big double doors, $S3" 1602 "" 10000
mdl farm/wheat "3D render of a single upright bundle of ripe golden wheat stalks with heavy ears, $S3" 1603 "sheaf tied, basket" 3000
mdl farm/pumpkin "3D render of a single large orange pumpkin with a curled stem and a few dark green leaves, $S3" 1604 "carved, face, jack-o-lantern" 3000
echo BATCH16 DONE
