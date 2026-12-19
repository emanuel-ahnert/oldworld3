#!/usr/bin/env bash
# Batch 27: the Undead King's palace again (batch26's: its back and sides guessed and torn, a
# skull hanging in the air before its steps): a solid closed block, finished on every side,
# its door at the foot of its front (the podium and the steps are built in the game,
# Graveyard._palace). And the death knights' shield: a black kite shield with a skull.
cd "$(dirname "$0")/raw"
N="flat, 2D, painting, illustration, drawing, sketch, multiple buildings, group, landscape, trees, grass, people, cropped, stairs, staircase, steps, courtyard, open roof, ruins, broken, holes, floating, gothic spires, cross, church, sandstone, egyptian, interior, thin spikes"
img(){ gen3d image "$2" --negative "$N" --object --seed $3 -o undead/$1_$3.image.png -q >/dev/null 2>&1 && echo "ok $1 $3" || echo "FAIL $1 $3"; }
for s in 2701 2702 2703; do
img necro_palace2 "3D render of a monumental palace of an undead king, a massive solid rectangular hall of black basalt with closed thick walls on all sides, heavy square buttresses along its sides, a grand recessed portal with a tall dark doorway in the middle of its front between two colossal square pillars, a stepped attic and a raised central block crowned with a carved stone skull wearing a crown, a carved frieze of skulls under the cornice, bronze trim, faint green glowing runes, symmetrical, isolated on a plain light grey background, front three-quarter view, game asset, soft studio light" $s
done
for s in 2704 2705 2706; do
img necro_palace2 "3D render of a huge dark mausoleum temple, a broad solid block of black stone like an ancient tomb of a god king, a row of thick square columns across its front under a heavy flat entablature, a tall dark doorway in the middle, a stepped pyramidal roof in tiers rising to a flat top with a big crowned stone skull, plain massive side walls with deep relief panels of skeletal kings, symmetrical, isolated on a plain light grey background, front three-quarter view, game asset, soft studio light" $s
done
echo PALACE IMAGES DONE
NS="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, base, pedestal, cropped, sword, person, round shield"
for s in 2711 2712; do
gen3d image "3D render of a single knight's kite shield, tall and pointed at the bottom, blackened steel with a dark iron rim, a pale bone skull emblem in its middle, worn and scratched, front view, game asset, soft studio light" --negative "$NS" --object --seed $s -o undead/kite_shield_$s.image.png -q >/dev/null 2>&1 && echo "ok shield $s" || echo "FAIL shield $s"
done
echo SHIELD IMAGES DONE
# Picked: shield 2711 (a skull in relief on a pointed shield, an iron rim; the palace images
# all failed: an inside view, a courtyard, two buildings, a sheet of views. The palace was
# finished instead: tools/pipeline/palace_fix.py necro_palace_a_matte.glb necro_palace.glb -0.22).
gen3d model --image undead/kite_shield_2711.image.png -o undead/kite_shield.glb --seed 7 --faces 4000 --texture 1024 -q > undead/kite_shield.json 2>&1 && echo "ok kite_shield" || echo "FAIL kite_shield"
# The shield blackened, its skull bone-pale (tools/pipeline/relief_tint.py kite_shield.glb
# kite_shield_skull.glb 0.06), copied to assets/weapons/.
