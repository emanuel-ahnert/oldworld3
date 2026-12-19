#!/usr/bin/env bash
# Batch 25: the Necropolis's own look (design/dungeons.md 10b), apart from the Mausoleum's
# churchyard: small stepped tombs of dark basalt, obelisks along the way in, stone sarcophagi.
# Images first (seeds per piece), picked, then modelled.
cd "$(dirname "$0")/raw"
mkdir -p undead
N="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, landscape, trees, grass, people, cropped"
img(){ gen3d image "$2" --negative "$N, $3" --object --seed $4 -o undead/$1_$4.image.png -q >/dev/null 2>&1 && echo "ok $1 $4" || echo "FAIL $1 $4"; }
for s in 2501 2502 2503; do
img necro_tomb "3D render of a small squat ancient tomb of black basalt blocks, a stepped pyramid of three low tiers with a flat top, a small dark rectangular doorway at the front sealed by a cracked stone slab, a big carved stone skull above the doorway, weathered dark grey stone with patches of yellow-green lichen, front three-quarter view, game asset, soft studio light" "gothic, spires, arch, archway, windows, white marble, sandstone, yellow stone, cross, open doorway" $s
done
for s in 2511 2512 2513; do
img obelisk "3D render of a single tall slender ancient obelisk of black basalt, square in section tapering to a pointed pyramid tip, a vertical column of carved skulls and runes on its face, standing on a stepped square stone base, weathered with yellow-green lichen, game asset, soft studio light" "egyptian, hieroglyphs, sandstone, gold, cross, gothic, statue, figure" $s
done
for s in 2521 2522 2523; do
img sarcophagus "3D render of a single ancient stone sarcophagus of dark grey stone, a long heavy rectangular chest with a thick lid carved as a lying dead king with a crown and his arms crossed on his chest, a row of small skulls carved along its side, weathered and cracked with lichen, three-quarter view, game asset, soft studio light" "wooden, coffin, cross, egyptian, gold, painted, open, lid off, body, mummy" $s
done
echo IMAGES DONE
# Picked: necro_tomb 2501 (a stepped pyramid, a small pillared shrine on top), obelisk 2511 (runes
# glowing green), sarcophagus 2523 (carved skulls) and 2522 (skulls heaped on its lid).
mdl(){ gen3d model --image undead/$1.image.png -o undead/$2.glb --seed 7 --faces $3 --texture 2048 -q > undead/$2.json 2>&1 && echo "ok $2" || echo "FAIL $2"; }
mdl necro_tomb_2501 necro_tomb 14000
mdl obelisk_2511 obelisk 5000
mdl sarcophagus_2523 sarcophagus 8000
mdl sarcophagus_2522 sarcophagus_bones 10000
echo MODELS DONE
# All four made matte (tools/pipeline/matte.py), then copied: necro_tomb to assets/buildings/,
# the rest to assets/props/necropolis/.
