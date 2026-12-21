#!/usr/bin/env bash
# Batch 30 (2026-12-21): the blacksmith's forge (Workshop), in place of the one built of boxes.
cd "$(dirname "$0")/raw"
mkdir -p props
N3="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, base, pedestal, platform, cropped, person, house"
S3="three-quarter view, game asset, soft studio light"
mdl(){ gen3d model "$2" --negative "$N3" --seed $3 --faces $4 --texture 2048 -o $1.glb -q > $1.json 2>&1 && echo "ok $1" || echo "FAIL $1"; }
H="3D render of a single"
mdl props/forge1 "$H medieval blacksmith's forge, a waist-high hearth of rough grey fieldstone with a bed of glowing orange coals on top, a sloping brick hood over it on two stone pillars and a short brick chimney, $S3" 3001 20000
mdl props/forge2 "$H medieval blacksmith's stone forge with glowing red-hot coals in its hearth, a big leather bellows on a wooden frame at its side, a soot-blackened stone hood and chimney, iron tongs hanging on it, $S3" 3002 20000
mdl props/forge3 "$H rustic open-air blacksmith forge of mortared stone blocks and red bricks, glowing orange embers in the fire pit, a stone chimney rising from the back, a few iron tools leaning on it, $S3" 3003 20000
