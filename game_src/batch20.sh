#!/usr/bin/env bash
# Night batch 20 (2026-12-08): more houses for every land (towns showed the same one or two
# models over and over), and the Undead lands (a variant of the Unholy east: diseased, the
# necromancers' country).
cd "$(dirname "$0")/raw"
mkdir -p houses2 undead
T="seen from directly above, top down, flat even lighting, no shadows, stylized game texture, seamless tileable"
N3="flat, 2D, painting, illustration, drawing, sketch, multiple, group, ground, base, pedestal, platform, cropped"
S3="three-quarter view, game asset, soft studio light"
D=../../spike/control/depth.png
SC="front view, stylized fantasy game character, hand-painted texture style"
img(){ gen3d image "$2" --negative "${3:-}" --seed $4 -o $1.png -q >/dev/null 2>&1 && echo "ok $1" || echo "FAIL $1"; }
mdl(){ gen3d model "$2" --negative "$N3" --seed $3 --faces $4 --texture 1024 -o $1.glb -q > $1.json 2>&1 && echo "ok $1" || echo "FAIL $1"; }
out(){ name=$1; seed=$2; prompt=$3
  gen3d image "$prompt, $SC" --object --control $D --control-scale 0.6 --control-end 0.75 --seed $seed -o ${name}.png -q >/dev/null 2>&1 \
  && gen3d model --image ${name}.png -o ${name}.glb --seed 7 --faces 60000 --texture 2048 -q > ${name}.json 2>&1 && echo "ok $name" || echo "FAIL $name"; }
H="3D render of a single"
# Grassland
mdl houses2/cottage "$H small medieval cottage with whitewashed walls, a dark timber frame and a thick thatched straw roof, walls standing straight on the ground, $S3" 2001 12000
mdl houses2/stonefarm "$H medieval stone farmhouse of grey fieldstone with a grey slate roof, a wooden door and small windows, walls standing straight on the ground, $S3" 2002 12000
mdl houses2/smithy "$H medieval blacksmith workshop with a big stone chimney, timber walls and a wooden shingle roof, walls standing straight on the ground, $S3" 2003 12000
mdl houses2/townhouse "$H narrow two storey medieval townhouse with a stone ground floor, a half-timbered upper floor and a brown tiled roof, $S3" 2004 12000
# North
mdl houses2/logcabin "$H nordic log cabin of thick round logs with a turf grass roof and a small porch, $S3" 2011 12000
mdl houses2/vikinghouse "$H small viking wooden house with carved dragon head gables and a dark wooden shingle roof, $S3" 2012 12000
mdl houses2/stonehut "$H nordic house of rough grey stone walls with a steep wooden roof and a stone chimney, $S3" 2013 12000
mdl houses2/roundhut "$H round viking hut of stone walls with a conical thatched roof, $S3" 2014 10000
# Desert
mdl houses2/sandhouse "$H flat-roofed sandstone desert house with arched windows and a wooden ladder to the roof, $S3" 2021 10000
mdl houses2/towerhouse "$H arabian mud brick house with a small square tower and wooden beams sticking out of the walls, $S3" 2022 12000
mdl houses2/awninghouse "$H desert merchant house of pale sandstone with a striped cloth awning and a small dome, $S3" 2023 12000
mdl houses2/adobe "$H two storey square adobe house with a rooftop terrace and palm wood shutters, $S3" 2024 10000
# Ancient (Egypt)
mdl houses2/egypthouse "$H small ancient egyptian mud brick house with a flat roof and a painted door frame, $S3" 2031 10000
mdl houses2/egyptstone "$H ancient egyptian sandstone house with two lotus columns at the entrance, $S3" 2032 12000
mdl houses2/reedhut "$H ancient egyptian hut of reeds and mud with a palm frond roof, $S3" 2033 10000
mdl houses2/granary "$H ancient egyptian granary of mud bricks with a rounded dome top, $S3" 2034 8000
# Mediterranean
mdl houses2/greekstone "$H greek stone house with a terracotta tiled roof, blue shutters and a grapevine pergola, $S3" 2041 12000
mdl houses2/farmtower "$H small italian stone farmhouse with a terracotta roof and a little bell tower, $S3" 2042 12000
mdl houses2/cubehouse "$H whitewashed cubic greek island house with an outside staircase and a flat roof terrace, $S3" 2043 10000
# Unholy
mdl houses2/crooked "$H crooked dark timber house with a steep black roof and a leaning chimney, gothic, $S3" 2051 12000
mdl houses2/chapel "$H small gothic stone chapel of dark stone with a pointed bell tower, $S3" 2052 12000
mdl houses2/manor "$H decrepit black wooden gothic manor house with boarded up windows and a gabled roof, $S3" 2053 14000
# Undead lands
mdl undead/plaguehouse "$H rotten wooden plague house with a crooked sagging roof, sickly green mold on the walls and boarded windows, $S3" 2101 12000
mdl undead/ruinhouse "$H ruined stone cottage with a half collapsed roof, rotten beams and pale green moss, $S3" 2102 12000
mdl undead/bonehut "$H hut built of bones and skulls with a tattered hide roof, $S3" 2103 12000
mdl undead/necrotower "$H necromancer's tower of black stone with glowing green windows and a pointed roof, $S3" 2104 14000
mdl undead/sicktree "$H sickly diseased tree with pale grey-green bark, drooping bare branches covered in green mold and fungus, $S3" 2111 8000
mdl undead/rottree "$H dead rotting tree with a split hollow trunk, sickly yellow-green lichen and a few pale leaves, $S3" 2112 8000
mdl undead/fungus "$H cluster of big diseased mushrooms with pale sickly green caps and purple spots, $S3" 2113 4000
mdl undead/bonepile "$H pile of old bones and skulls, $S3" 2114 4000
mdl undead/skeleton "$H skeleton warrior standing upright with a rusty sword and a broken round shield, full body, front three-quarter view, stylized fantasy game creature, $S3" 2121 10000
mdl undead/abomination "$H hulking undead flesh abomination with stitched pale green skin and a huge belly, standing upright on two legs, full body, stylized fantasy game creature, $S3" 2122 12000
img undead/grass "close-up texture of sickly diseased yellow-green grass with grey patches of mold and dark soil, $T" "stones, objects, text, flowers" 2131
img undead/path "close-up texture of grey ashen mud path with small bone fragments, $T" "objects, text, skulls" 2132
out undead/necromancer 2141 "full body necromancer in tattered black and sickly green robes-like long tunic with bone ornaments, a skull clasp, a high collar, pale grey skin, bald head, bare hands, no weapon"
out undead/deathknight 2142 "full body undead death knight in dark rusted black plate armour with green glowing cracks, a tattered black cape, pale grey skin, no helmet, no weapon"
echo BATCH20 DONE
