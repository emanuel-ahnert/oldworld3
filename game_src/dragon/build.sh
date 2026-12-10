#!/bin/bash
# The dragons (EnemyData DRAGONS, the grassland's very rare bosses): one generated red dragon,
# recoloured into the other four (tools/pipeline/recolor.py), each rigged alike (style=dragon:
# bite, a claw raked from the outside in either side, the breath clip).
# 1. gen3d image "<PROMPT below>" --object --negative "<NEGATIVE below>" --seed 34 -o source.png
# 2. gen3d model --image source.png -o trellis.glb --faces 80000
# 3. this script: 12 m long snout to tail (as a boss 1.45 times that in the game), widened a
#    little, scales baked into its skin (tools/pipeline/scales.py).
# PROMPT: 3d render of a red western dragon standing on all four legs, exact side view profile, full
#   body, four feet on the ground, long neck, horned head with the mouth closed, wings folded on its
#   back, long straight tail, plain white background
# NEGATIVE: raised leg, lifted paw, walking, flying, spread wings, open mouth, roaring, three-quarter
#   view, front view, curled tail, cropped
# (The first dragon, seed 5 of a longer prompt, source_v1.png / trellis_v1.glb: a front leg raised,
#  one hind foot grown onto the tail and a loose foot beside it.)
set -e
cd "$(dirname "$0")/../.."
IN=${1:?usage: build.sh <trellis.glb>}
D=game/assets/creatures
blender -b --python tools/pipeline/creature.py -- "$IN" $D/dragon_red.glb 12.0 flip game_src/dragon/preview.png axis=y drop=-1.625,-3.55,1.6 cut=-1.3,-2.8,1.62,-0.896,0,0,-1,0,0,2.15 center=0:0.17,0.4:0.2,0.8:0.27,1.2:0.37,1.6:0.49,2.0:0.6,2.4:0.8 mirror_mid=-2.3,1.9 widen=1.45 widen_neck=1.0   # (axis: the wings span as wide as it is long; flip: the raised wing tips made the tail end look like the head; drop: the picture has five feet, the right foreleg reaching forward is one too many; cut: the upper arm the drop left on its chest; center: its spine ran off to the side toward the tail (mirrored about it, the rump forked); mirror_mid: its right legs were set on wrong (the foreleg's upper arm ran back along the flank to the hip): the middle of the body mirrored from its left side; widen: the body came out 0.57 m across, the neck base kept as it was)
blender -b --python tools/pipeline/scales.py -- $D/dragon_red.glb $D/dragon_red.glb size=0.12 reuv=1   # (the generated skin came out smooth as rubber; reuv: atlas islands sharing texels left the right wing smooth)
blender -b --python tools/pipeline/recolor.py -- $D/dragon_red.glb $D/dragon_green.glb 0.17,0.38,0.08 0.25
blender -b --python tools/pipeline/recolor.py -- $D/dragon_red.glb $D/dragon_gold.glb 0.85,0.58,0.1 0.1
blender -b --python tools/pipeline/recolor.py -- $D/dragon_red.glb $D/dragon_black.glb 0.13,0.11,0.14 0.6
blender -b --python tools/pipeline/recolor.py -- $D/dragon_red.glb $D/dragon_blue.glb 0.12,0.19,0.36 0.3
tools/build_creatures.sh dragon_red dragon_green dragon_gold dragon_black dragon_blue
