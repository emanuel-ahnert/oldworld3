#!/usr/bin/env bash
# Batch 26c: the picks of batch26b and the urn (batch26.sh's images).
cd "$(dirname "$0")/raw"
mdl(){ gen3d model --image undead/$1.image.png -o undead/$2.glb --seed 7 --faces $3 --texture $4 -q > undead/$2.json 2>&1 && echo "ok $2" || echo "FAIL $2"; }
# Picked: urn 2661 (black, bronze handles, a skull and crossbones on its belly).
mdl urn_2661 urn 3000 1024
# Made matte (tools/pipeline/matte.py), copied to assets/props/necropolis/; the king's statue
# turned to grey stone first: tools/pipeline/stone_tint.py king_statue_matte.glb
# king_statue_stone.glb 1.1 1.1 1.02 0.45.
# The palace: of batch26b's, 2605 (spiked crowns, a deep portal up a broad flight of low steps)
# and 2608 (a wide temple-palace, statues along its front) modelled to compare.
mdl necro_palace_2605 necro_palace_a 20000 2048
mdl necro_palace_2608 necro_palace_b 20000 2048
# The banner: a stray bit over it (the cord) dropped, tools/pipeline/drop_floaters.py.
# The treasure kept as it came (not matte: the gold shines).
# Picked necro_palace_a (2605): matte, copied to assets/buildings/necro_palace.glb.
