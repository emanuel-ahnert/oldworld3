#!/usr/bin/env bash
# Batch 21b (2026-12-08): the skeleton again, bare bones (batch 21's came out mostly brown rags).
cd "$(dirname "$0")/raw"
D=../../spike/control/depth.png
SC="front view, stylized fantasy game character, hand-painted texture style"
out(){ name=$1; seed=$2; prompt=$3
  gen3d image "$prompt, $SC" --object --control $D --control-scale 0.6 --control-end 0.75 --seed $seed -o ${name}.png -q >/dev/null 2>&1 \
  && gen3d model --image ${name}.png -o ${name}.glb --seed 7 --faces 60000 --texture 2048 -q > ${name}.json 2>&1 && echo "ok $name" || echo "FAIL $name"; }
out undead/skeleton_bare 2214 "full body undead skeleton warrior made only of bare ivory white bones, a visible ribcage, spine and pelvis, thin bony arms and legs, no clothes, no skin, only a small torn black loincloth and a rusty iron belt, a bare skull, no weapon"
echo BATCH21B DONE
