#!/usr/bin/env bash
# Batch 17: the Ancient Desert's pyramid tomb (design/dungeons.md): the jackal-headed tomb
# wardens (an outfit baked onto the base body by tools/pipeline/outfit.py and a jackal head worn
# over the head), and the tomb's furniture: golden mask (for the sarcophagus), canopic jar, jackal shrine statue,
# lotus column, brazier, gold hoard; a painted wall frieze (image).
cd "$(dirname "$0")/raw"
mkdir -p tomb
N3="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, base, pedestal, cropped"
S3="three-quarter view, game asset, soft studio light"
D=../../spike/control/depth.png
SC="front view, stylized fantasy game character, hand-painted texture style"
mdl(){ gen3d model "$2" --negative "$N3${4:+, $4}" --seed $3 --faces ${5:-8000} --texture 1024 -o $1.glb -q > $1.json 2>&1 && echo "ok $1" || echo "FAIL $1"; }
out(){ name=$1; seed=$2; prompt=$3
  gen3d image "$prompt, $SC" --object --control $D --control-scale 0.6 --control-end 0.75 --seed $seed -o ${name}.png -q >/dev/null 2>&1 \
  && gen3d model --image ${name}.png -o ${name}.glb --seed 7 --faces 60000 --texture 2048 -q > ${name}.json 2>&1 && echo "ok $name" || echo "FAIL $name"; }
out tomb/warden 1701 "full body giant egyptian temple warden with smooth black skin, a broad golden collar with lapis inlay, a golden scaled breastplate, golden arm bands and bracers, a pleated white and gold kilt with a golden belt, golden greaves, bald black head, no weapon"
mdl tomb/jackal_head "3D render of the head and neck of a black jackal god statue, egyptian style, a long narrow muzzle, tall pointed upright ears, glowing golden eyes, gold trim on the ears, a striped gold and blue headdress falling behind, only the head and neck, side three-quarter view, game asset, soft studio light" 1702 "body, shoulders, torso, base" 9000
# (Asked for a sarcophagus, came out its golden mask: used as the mask on the sarcophagus built in
# tomb_decor.gd.)
mdl tomb/mask "3D render of an ancient egyptian sarcophagus lying flat, painted gold and lapis blue, a carved pharaoh face on the lid with a striped headdress and crossed arms, $S3" 1703 "standing, upright, open" 7000
mdl tomb/canopic "3D render of a single egyptian canopic jar of pale alabaster with a carved jackal head lid and painted hieroglyph bands, $S3" 1704 "" 3000
mdl tomb/jackal_statue "3D render of a black jackal statue lying on a long golden plinth, egyptian anubis shrine, ears up, $S3" 1705 "" 6000
mdl tomb/column "3D render of a single tall egyptian stone column with a papyrus bundle capital, painted bands of hieroglyphs in ochre and blue, a square abacus on top, $S3" 1706 "broken, ruin" 5000
mdl tomb/brazier "3D render of an ancient egyptian bronze brazier, a wide shallow bowl on three lion legs, empty, $S3" 1707 "fire, flames, coals" 3000
mdl tomb/hoard "3D render of a pile of gold coins with golden goblets, a jeweled golden mask and a small golden chest, egyptian treasure hoard, $S3" 1708 "" 7000
gen3d image "ancient egyptian tomb wall painting, a long horizontal frieze of rows of hieroglyphs and small figures of gods and jackals, ochre, red, turquoise and black pigments on pale sandstone, flat front view, evenly lit, no frame" \
  --negative "photo, perspective, frame, border, shadow, modern, text, letters, watermark, 3D" --seed 1709 -o tomb/frieze.png -q >/dev/null 2>&1 && echo "ok frieze" || echo "FAIL frieze"
# The hoard again (the first prompt's image was cropped): one compact heap.
gen3d model "3D render of a small heap of gold coins with a golden goblet on top, egyptian treasure, $S3" --negative "$N3" --seed 1718 --faces 6000 --texture 1024 -o tomb/hoard.glb -q > tomb/hoard.json 2>&1 && echo "ok hoard" || echo "FAIL hoard"
echo BATCH17 DONE
