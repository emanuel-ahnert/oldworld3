#!/usr/bin/env bash
# Batch 19: the Mediterranean's Labyrinth (design/dungeons.md). The Minotaur (an outfit baked
# onto the base body and a bull's head worn over it), the living statues (an outfit of marble),
# big storage jars, the horns of consecration, two wall frescoes (images: dolphins, bull-leaping).
cd "$(dirname "$0")/raw"
mkdir -p maze
N3="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, base, pedestal, cropped"
S3="three-quarter view, game asset, soft studio light"
D=../../spike/control/depth.png
SC="front view, stylized fantasy game character, hand-painted texture style"
mdl(){ gen3d model "$2" --negative "$N3${4:+, $4}" --seed $3 --faces ${5:-8000} --texture 1024 -o $1.glb -q > $1.json 2>&1 && echo "ok $1" || echo "FAIL $1"; }
out(){ name=$1; seed=$2; prompt=$3
  gen3d image "$prompt, $SC" --object --control $D --control-scale 0.6 --control-end 0.75 --seed $seed -o ${name}.png -q >/dev/null 2>&1 \
  && gen3d model --image ${name}.png -o ${name}.glb --seed 7 --faces 60000 --texture 2048 -q > ${name}.json 2>&1 && echo "ok $name" || echo "FAIL $name"; }
img(){ gen3d image "$2" --negative "photo, perspective, frame, border, shadow, modern, text, letters, watermark, 3D, room, wall edge" --seed $3 -o $1.png -q >/dev/null 2>&1 && echo "ok $1" || echo "FAIL $1"; }
out maze/minotaur 1901 "full body minotaur, a huge hulking muscular brute covered in short dark brown fur, bare broad chest, a short red leather kilt with bronze studs, a wide bronze belt, bronze bracers on both forearms, dark hooves for feet, no weapon"
mdl maze/bull_head "3D render of the head of a minotaur, a big black bull's head with long pale curved horns, a bronze ring through the nose, glaring red eyes, shaggy fur on the brow, only the head and a thick neck, $S3" 1902 "body, shoulders, torso" 8000
out maze/statue 1903 "full body living marble statue of an ancient greek hoplite warrior, everything carved from pale grey weathered marble, a stone crested helmet, a stone muscle cuirass, a stone pleated kilt, stone greaves, dark cracks and green moss in the cracks, blank stone eyes, no colour but grey stone, no weapon"
mdl maze/pithos "3D render of a single huge ancient minoan clay storage jar, pithos, terracotta with raised rope pattern bands and small handles round the shoulder, $S3" 1904 "" 4000
mdl maze/horns "3D render of minoan horns of consecration, a white limestone sculpture shaped like a pair of upright curved bull horns rising from a low block, $S3" 1905 "bull, head, animal" 3000
img maze/fresco 1906 "minoan wall fresco, a long horizontal band of blue dolphins and small yellow fish swimming among wavy blue lines on cream plaster, ochre and blue pigments, flat front view, evenly lit, no frame"
img maze/fresco2 1907 "minoan wall fresco, a long horizontal band of a charging red-brown bull with acrobats leaping over its horns, pale ochre background, wavy border, ochre red blue and black pigments, flat front view, evenly lit, no frame"
echo BATCH19 DONE
