#!/usr/bin/env bash
# Batch 32b (2026-12-22): the North's viking house again (batch 20's came out as two houses, one on
# top of the other) and its shrine without the forest behind. Pictures only; `batch32b.sh model`.
cd "$(dirname "$0")/raw"
N="flat, 2D, painting, drawing, multiple houses, two houses, stacked, tower, ground, base, pedestal, platform, cropped, forest, landscape, trees"
if [ "${1:-}" = model ]; then
  gen3d model --image houses2/vikinghouse2.png --seed 7 --faces 12000 --texture 1024 -o houses2/vikinghouse2.glb -q > houses2/vikinghouse2.json 2>&1 && echo "ok model vikinghouse2" || echo FAIL; exit
fi
for s in 3221 3222; do
gen3d image "3D render of a single low one storey viking wooden house with horizontal log walls, one steep dark wooden shingle roof, carved dragon heads at the ends of the roof ridge, a wooden front door, walls standing straight on the ground, three-quarter view, plain light background, game asset, soft studio light" --negative "$N" --seed $s --object -o houses2/vikinghouse2_$s.png -q >/dev/null 2>&1 && echo "ok viking $s" || echo "FAIL viking $s"; done
gen3d image "3D render of a small norse wayside shrine: a tall standing rune stone carved with knotwork and blue glowing runes under a small steep wooden roof on two carved wooden posts, a little snow on the roof, single object, whole object in view, three-quarter front view from slightly above, plain light grey background, stylized fantasy game asset, soft studio light" --negative "$N" --seed 3222 --object -o shrines/north.png -q >/dev/null 2>&1 && echo "ok north" || echo "FAIL north"
echo BATCH32B DONE
