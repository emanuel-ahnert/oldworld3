#!/usr/bin/env bash
# Night batch 21 (2026-12-08): after batch 20. The two houses the GPU ran out of memory on, the
# Undead lands' skeletons (an outfit of bones baked onto the base body, a skull worn over the
# head), the abomination (an outfit on a big build, like the troll) and two more undead houses.
cd "$(dirname "$0")/raw"
N3="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, base, pedestal, platform, cropped"
S3="three-quarter view, game asset, soft studio light"
D=../../spike/control/depth.png
SC="front view, stylized fantasy game character, hand-painted texture style"
mdl(){ gen3d model "$2" --negative "${5:-$N3}" --seed $3 --faces $4 --texture 1024 -o $1.glb -q > $1.json 2>&1 && echo "ok $1" || echo "FAIL $1"; }
out(){ name=$1; seed=$2; prompt=$3
  gen3d image "$prompt, $SC" --object --control $D --control-scale 0.6 --control-end 0.75 --seed $seed -o ${name}.png -q >/dev/null 2>&1 \
  && gen3d model --image ${name}.png -o ${name}.glb --seed 7 --faces 60000 --texture 2048 -q > ${name}.json 2>&1 && echo "ok $name" || echo "FAIL $name"; }
H="3D render of a single"
mdl houses2/cottage "$H small medieval cottage with whitewashed walls, a dark timber frame and a thick thatched straw roof, walls standing straight on the ground, $S3" 2201 12000
mdl houses2/stonefarm "$H medieval stone farmhouse of grey fieldstone with a grey slate roof, a wooden door and small windows, walls standing straight on the ground, $S3" 2202 12000
out undead/skeleton_body 2211 "full body undead skeleton warrior, bare yellowed bones, a visible ribcage and pelvis, bony arms and legs, rusty iron shoulder plates and a torn dark loincloth, a bare skull, no weapon"
mdl undead/skull_head "3D render of a human skull with a lower jaw, yellowed old bone, dark empty eye sockets with a faint green glow, cracked, only the skull, side three-quarter view, game asset, soft studio light" 2212 4000 "body, shoulders, torso, base, flat, 2D, multiple"
out undead/abomination_body 2213 "full body hulking undead flesh abomination, huge and fat, stitched patchwork pale grey-green skin with crude black stitches and rusty hooks, a torn leather apron, a small bald stitched head, no weapon"
mdl undead/plaguechapel "$H small rotten wooden chapel with a crooked bell tower, sagging moss green roof and boarded windows, $S3" 2221 12000
mdl undead/bonehouse "$H crooked plague doctor's house of grey stone and rotten timber with a sagging roof, sickly green lanterns by the door, $S3" 2222 12000
mdl houses2/smithy "$H medieval blacksmith house, a timber framed cottage with a big stone chimney and an open forge shed with a wooden shingle roof at its side, walls standing straight on the ground, $S3" 2203 12000
mdl houses2/adobe "$H two storey square adobe mud brick house with small windows, wooden shutters and a flat roof with a low parapet, walls standing straight on the ground, $S3" 2204 10000
mdl houses2/towerhouse "$H arabian mud brick house with a small square tower on one corner, a wooden door and small windows, walls standing straight on the ground, $S3" 2205 12000
mdl houses2/greekstone "$H whole greek village house of rough stone walls with a terracotta tiled gable roof and blue wooden shutters, the full building, walls standing straight on the ground, $S3" 2206 12000
mdl houses2/cubehouse "$H whole small whitewashed cubic greek island house with a flat roof, a blue door and blue window frames, one simple solid block, walls standing straight on the ground, $S3" 2207 10000
mdl undead/fungus "$H giant diseased mushroom with a pale sickly green cap with purple spots on a thick pale stem, one mushroom, $S3" 2223 4000
echo BATCH21 DONE
