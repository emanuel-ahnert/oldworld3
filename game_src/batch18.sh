#!/usr/bin/env bash
# Batch 18: two dungeons (design/dungeons.md). The North's Frozen Halls: yetis (an outfit baked
# onto the base body and a yeti head worn over it), the Frost Giant jarls (an outfit), things
# frozen in the ice (a mammoth, a longship's prow). The Desert's Sunken Palace: the Efreets (an
# outfit), brass lamps (the boss's lamps, hanging lanterns), a dry fountain, an urn, the walls'
# tiles (an image).
cd "$(dirname "$0")/raw"
mkdir -p frozen palace
N3="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, base, pedestal, cropped"
S3="three-quarter view, game asset, soft studio light"
D=../../spike/control/depth.png
SC="front view, stylized fantasy game character, hand-painted texture style"
mdl(){ gen3d model "$2" --negative "$N3${4:+, $4}" --seed $3 --faces ${5:-8000} --texture 1024 -o $1.glb -q > $1.json 2>&1 && echo "ok $1" || echo "FAIL $1"; }
out(){ name=$1; seed=$2; prompt=$3
  gen3d image "$prompt, $SC" --object --control $D --control-scale 0.6 --control-end 0.75 --seed $seed -o ${name}.png -q >/dev/null 2>&1 \
  && gen3d model --image ${name}.png -o ${name}.glb --seed 7 --faces 60000 --texture 2048 -q > ${name}.json 2>&1 && echo "ok $name" || echo "FAIL $name"; }
out frozen/yeti 1801 "full body yeti, a big ape-like snow beast covered all over in long shaggy white fur, pale blue-grey skin on the chest, hands and feet, no clothes, no weapon"
mdl frozen/yeti_head "3D render of the head of a yeti, shaggy white fur all round, a pale blue-grey ape-like face with a heavy brow, small curved horns and two fangs, only the head and neck, $S3" 1802 "body, shoulders, torso" 8000
# (Seed 1803 gave a slim man in a sweater; the jarl is the image of seed 1821, picked from 1821-1822:)
out frozen/jarl 1821 "full body frost giant king, a huge broad warrior with pale icy blue skin and a long braided white beard, dark iron scale armor on the chest, a thick white bear pelt over both shoulders, iron pauldrons, a wide leather belt with an iron buckle, fur kilt, heavy fur boots, iron bracers, a simple iron crown, no weapon"
mdl frozen/mammoth "3D render of a woolly mammoth standing on all four legs, long curved tusks, shaggy brown fur, side view, full body, $S3" 1804 "lying, baby" 9000
mdl frozen/prow "3D render of the carved wooden prow of a viking longship with a tall dragon head, a few shields along its side, $S3" 1805 "sail, water, whole ship" 7000
out palace/efreet 1811 "full body efreet, a fire genie with deep red skin and a muscular build, a short open golden vest, golden arm bands and bracers, a wide red silk sash, baggy black trousers glowing with ember cracks, bald head with a black topknot, pointed ears, no weapon"
mdl palace/lamp "3D render of a single brass oil lamp of arabian style with a long curved spout, a lid and a curled handle, $S3" 1812 "flame, fire, genie, smoke" 3000
mdl palace/lantern "3D render of a single ornate moroccan brass hanging lantern with pierced star patterns and colored glass, with a short chain on top, $S3" 1813 "" 4000
mdl palace/fountain "3D render of a dry octagonal marble fountain with a wide basin decorated with blue tiles and a small central spout, $S3" 1814 "water" 8000
mdl palace/urn "3D render of a single tall arabian ceramic urn with a narrow neck and blue and turquoise glaze patterns, $S3" 1815 "" 3000
gen3d image "seamless moroccan zellige tile mosaic, an eight-pointed star pattern in cobalt blue, turquoise, white and ochre glazed tiles, flat front view, evenly lit, no perspective" \
  --negative "photo, perspective, frame, border, shadow, text, watermark, 3D, room, floor" --seed 1816 -o palace/tiles.png -q >/dev/null 2>&1 && echo "ok tiles" || echo "FAIL tiles"
# The lantern again (the first one's image was cropped: the chain ran off the top): no chain.
mdl palace/lantern "3D render of a small ornate moroccan brass lantern with pierced star patterns and colored glass panels, a domed top, $S3" 1818 "chain, hanging" 4000
echo BATCH18 DONE
