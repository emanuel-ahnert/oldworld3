#!/bin/bash
# Rigs and animates the creatures (tools/pipeline/creature_rig.py): game/assets/creatures/<name>.glb
# (static, from creature.py) -> <name>_rig.glb + <name>_rig.json (walk/run speeds).
# The game prefers the _rig model (scripts/enemies/enemy.gd). Floating creatures (wisp, ember,
# wind spirit, bats) stay procedural.
# Usage: tools/build_creatures.sh [name ...]   (default: all)
set -e
cd "$(dirname "$0")/.."
D=game/assets/creatures
DRAGON="quad style=dragon hock=1 wings=1 tail4=1 neck2=1 neck3=1 core=0.1 belly_min=0.08 feet=groups limb_r=0.09 soft=0.03 wing_z=0.8 wing_root=0.75,-1.95,3.2 wing_mid=2.77,-0.94,5.3 wing_tip=5.1,-1.35,8.3 fore_top=1.0,-2.3,2.15 fore_mid=1.5,-1.15,1.3 hind_top=1.0,-0.1,2.1 hind_mid=1.3,0.3,1.15 hind_hock=1.5,1.42,0.98"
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
  # (winged ones, tools/pipeline/winged.py: the wings' and legs' joints read off the model, wing_z..x
  # what counts as wing; tail4: a tail of four bones; teeth=0: a beak, no made mouth)
  [gryphon]="quad style=gryphon jaw=1 teeth=0 hock=1 wings=1 tail4=1 core=0.1 feet=groups soft=0.03 wing_z=0.86 wing_y=-0.24 wing_x=0.055 wing_root=0.38,-1.0,1.95 wing_mid=1.15,-0.38,2.95 wing_tip=2.2,0.15,3.95 fore_top=0.36,-1.1,1.5 fore_mid=0.38,-0.82,1.08"
  # (dragons: no jaw; their model has its own teeth in a half-open mouth, and a generated mouth
  # stuck out of the narrow, spiky head while the jaw dragged the snout open like a curtain;
  # core, belly_min: the spread wings made the model far wider and taller than the body; feet:
  # its long tail lies low, the tip on the ground; limb_r: the leg bones kept off the fused belly,
  # soft: weights fading out over a band, not at a hard line; checked with tools/rig_check.sh)
  [dragon_red]="$DRAGON"
  [dragon_green]="$DRAGON"
  [dragon_gold]="$DRAGON"
  [dragon_black]="$DRAGON"
  [dragon_blue]="$DRAGON"
  [cyclops]="biped style=smash arm_in=0.5 arm_lo=0.42 fore_in=0.55 hand_in=0.6 arm_split=1 leg_split=0.42 club=game/assets/weapons/club.glb:3.2:40:18 smooth=6 shoulder_x=0.7 shoulder_z=0.82 hip=0.46 chest=0.72 neck=0.88"
)
names=("$@")
[ ${#names[@]} -eq 0 ] && names=("${!ARGS[@]}")
for n in "${names[@]}"; do
  echo "== $n: ${ARGS[$n]}"
  blender -b --python tools/pipeline/creature_rig.py -- $D/$n.glb $D/${n}_rig.glb ${ARGS[$n]} 2>&1 \
    | grep -E "QUAD|BUG|SNAKE|SPEEDS|Traceback|Error" || true
done
