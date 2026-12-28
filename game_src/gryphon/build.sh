#!/bin/bash
# The gryphon (EnemyData "gryphon", the grassland's rare champions), from its generated model:
# 1. gen3d image "<PROMPT below>" --object --seed 11 -o source.png
# 2. gen3d model --image source.png -o trellis.glb --faces 60000
# 3. this script: 4.5 m long head to tail, rigged with moving wings (style=gryphon, tools/pipeline/winged.py).
# PROMPT: 3d render of a gryphon standing on all four legs, side view, full body, eagle head with a
#   hooked yellow beak and white feathers, tawny lion body, eagle forelegs with talons, lion hind
#   legs, tufted lion tail, large wings folded tight along its back, plain white background
set -e
cd "$(dirname "$0")/../.."
IN=${1:?usage: build.sh <trellis.glb>}
blender -b --python tools/pipeline/creature.py -- "$IN" game/assets/creatures/gryphon.glb 4.5 flip game_src/gryphon/preview.png keep=0.05 yaw=-43.5   # (flip: the raised wing tips made the tail end look like the head; keep: a second tail in the picture, behind the wing, floated loose over its rump; yaw: the wings fooled the alignment, it stood askew, measured by its mirror plane)
tools/build_creatures.sh gryphon
