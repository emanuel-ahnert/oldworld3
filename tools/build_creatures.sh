#!/bin/bash
# Rigs and animates the creatures (tools/pipeline/creature_rig.py): game/assets/creatures/<name>.glb
# (static, from creature.py) -> <name>_rig.glb + <name>_rig.json (walk/run speeds).
# The game prefers the _rig model (scripts/enemies/enemy.gd). Floating creatures (wisp, ember,
# wind spirit, bats) stay procedural.
# Usage: tools/build_creatures.sh [name ...]   (default: all)
set -e
cd "$(dirname "$0")/.."
D=game/assets/creatures
declare -A ARGS=(
  [wolf]="quad style=bite jaw=1 hock=1 straighten=1 lunge=1.45"
  [direwolf]="quad style=bite jaw=1 hock=1 lunge=0.8"
  [snowwolf]="quad style=bite jaw=1 hock=1 lunge=1.5"
  [boar]="quad style=gore"
  [pig]="quad style=gore"
  [bear]="quad style=swipe lie=side jaw=1 paws=1"
  [crab]="bug limbs=10 claws=2 turn=32 core=0.42 spread=50"
  [spider]="bug limbs=8 turn=90"
  [scorpion]="bug limbs=11 claws=2 tail=1"
  [scarab]="bug limbs=6"
  [cobra]="serpent"
  [sandsnake]="snake"
  [imp_a]="biped"
  [imp_b]="biped"
  [imp_c]="biped"
  [gryphon]="quad style=peck jaw=1"
  # (dragons: no jaw; their model has its own teeth in a half-open mouth, and a generated mouth
  # stuck out of the narrow, spiky head while the jaw dragged the snout open like a curtain;
  # core, belly_min: the spread wings made the model far wider and taller than the body; feet:
  # its long tail lies low, the tip on the ground; wings: rigid on the chest, limb_r: the leg
  # bones kept off the fused belly, soft: weights fading out over a band, not at a hard line;
  # all three found with tools/rig_check.sh; the wings on bones of their own, laid on the
  # ground in its death)
  [dragon_red]="quad style=dragon core=0.1 belly_min=0.08 feet=groups neck2=1 neck3=1 wings=1 limb_r=0.07 soft=0.04"
  [dragon_green]="quad style=dragon core=0.1 belly_min=0.08 feet=groups neck2=1 neck3=1 wings=1 limb_r=0.07 soft=0.04"
  [dragon_gold]="quad style=dragon core=0.1 belly_min=0.08 feet=groups neck2=1 neck3=1 wings=1 limb_r=0.07 soft=0.04"
  [dragon_black]="quad style=dragon core=0.1 belly_min=0.08 feet=groups neck2=1 neck3=1 wings=1 limb_r=0.07 soft=0.04"
  [dragon_blue]="quad style=dragon core=0.1 belly_min=0.08 feet=groups neck2=1 neck3=1 wings=1 limb_r=0.07 soft=0.04"
  [cyclops]="biped style=smash arm_in=0.5 arm_lo=0.42 fore_in=0.55 hand_in=0.6 arm_split=1 leg_split=0.42 club=game/assets/weapons/club.glb:3.2:40:18 smooth=6 shoulder_x=0.7 shoulder_z=0.82 hip=0.46 chest=0.72 neck=0.88"
)
names=("$@")
[ ${#names[@]} -eq 0 ] && names=("${!ARGS[@]}")
for n in "${names[@]}"; do
  echo "== $n: ${ARGS[$n]}"
  blender -b --python tools/pipeline/creature_rig.py -- $D/$n.glb $D/${n}_rig.glb ${ARGS[$n]} 2>&1 \
    | grep -E "QUAD|BUG|SNAKE|SPEEDS|Traceback|Error" || true
done
