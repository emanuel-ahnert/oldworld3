#!/bin/bash
# The cyclops (EnemyData "cyclops", the Mediterranean's champions), from its generated model:
# 1. gen3d image ... --object --seed 7 -> source.png (SDXL would not draw one eye: two, every seed)
# 2. source_one_eye.png: source.png with the two eyes painted over and one drawn in the middle (ImageMagick)
# 3. gen3d model --image source_one_eye.png -o cyc7.glb --faces 60000 (TRELLIS made the eye a pair of goggles)
# 4. this script: 5 m tall, the goggles painted over and one eyeball (0.066 m: at 0.11 it looked goggle-eyed) set in, rigged.
set -e
cd "$(dirname "$0")/../.."
IN=${1:?usage: build.sh <trellis cyc7.glb>}
T=$(mktemp -d)
blender -b --python tools/pipeline/biped_prep.py -- "$IN" "$T/prep.glb" 5.0 faces=30000
blender -b --python tools/pipeline/one_eye.py -- "$T/prep.glb" game/assets/creatures/cyclops.glb eye_r=0.066 up=-0.05
tools/build_creatures.sh cyclops
rm -rf -- "${T:?}"
