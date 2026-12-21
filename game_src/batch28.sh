#!/usr/bin/env bash
# Batch 28 (2026-12-21): lived-in houses for the Undead lands' towns (the bone hut and the ruined
# cottage looked abandoned in a town; they stand in the wild now).
cd "$(dirname "$0")/raw"
mkdir -p undead
N3="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, base, pedestal, platform, cropped, ruined, broken, collapsed, holes"
S3="three-quarter view, game asset, soft studio light"
mdl(){ gen3d model "$2" --negative "$N3" --seed $3 --faces $4 --texture 1024 -o $1.glb -q > $1.json 2>&1 && echo "ok $1" || echo "FAIL $1"; }
H="3D render of a single"
mdl undead/stonehouse "$H sturdy house of grey stone and dark timber with an intact steep slate roof, a solid wooden door, warm lit windows with shutters, herbs drying by the door, walls standing straight on the ground, $S3" 2301 12000
mdl undead/timberhouse "$H narrow half-timbered house with dark beams and pale grey-green plaster walls, a steep dark shingle roof in good repair, warm yellow lit windows and a lantern over the door, walls standing straight on the ground, $S3" 2302 12000
mdl undead/cottage "$H small gloomy stone cottage with a well kept dark thatched roof, a stout chimney, a sturdy wooden door with iron bands, warm candle-lit windows, walls standing straight on the ground, $S3" 2303 12000
mdl undead/apothecary "$H apothecary's house of dark timber and grey stone with an intact roof, green glass bottles in the warm lit window, a wooden door, walls standing straight on the ground, $S3" 2304 12000
# Used: apothecary, cottage (as plaguecottage) and timberhouse recoloured from yellow to grey-green
# (as plaguetimber): blender -b --python tools/pipeline/recolor.py -- raw/undead/timberhouse.glb
#   raw/undead/plaguetimber.glb 0.5,0.54,0.42 0.35. stonehouse rejected (a hole in its front wall).
