#!/usr/bin/env bash
# Batch 29 (2026-12-21): lived-in houses for the Unholy lands' towns in place of the crypt (a tomb,
# not a home: it stands in the wild now).
cd "$(dirname "$0")/raw"
mkdir -p unholy
N3="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, base, pedestal, platform, cropped, ruined, broken, collapsed, holes, tomb, grave"
S3="three-quarter view, game asset, soft studio light"
mdl(){ gen3d model "$2" --negative "$N3" --seed $3 --faces $4 --texture 1024 -o $1.glb -q > $1.json 2>&1 && echo "ok $1" || echo "FAIL $1"; }
H="3D render of a single"
mdl unholy/darkhouse "$H gothic townhouse of dark grey stone with a steep black slate roof, pointed arched windows warmly lit, a heavy wooden front door, walls standing straight on the ground, $S3" 2901 12000
mdl unholy/blackcottage "$H small gothic cottage of black timber and dark stone with a steep pointed roof, a tall chimney, warm candle-lit windows and a lantern by the door, walls standing straight on the ground, $S3" 2902 12000
mdl unholy/gableshouse "$H narrow two storey gothic house with a dark timber frame, deep red-brown plaster, a steep black gabled roof and lit lattice windows, walls standing straight on the ground, $S3" 2903 12000
# Used: darkhouse, gableshouse. blackcottage rejected (a huge roof on squat walls).
