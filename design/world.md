# World, Zones and Enemies

> Part of the [Oldworld3 design docs](game-design.md). Distances in meters.

## 1. World Structure

- **Endless and seeded:** the same seed always gives the same world. Zones are generated when
  the hero gets near them.
- **Zone grid** (`game/scripts/world/zones.gd`, `zone.gd`, `zone_types.gd`): each zone is a square cell. The
  Grassland is in the middle; north leads to the North, east to the Unholy or the Undead lands, west to the
  Mediterranean, south to the Desert or the Ancient Desert. The first ring stays Grassland with 30% chance (15%
  in the second, 5% beyond), and the diagonals between these lands (|x| = |y|) are Grassland, so every way from
  one land into the next crosses it. Difficulty is
  1 + the zone's steps from the start (east/west plus north/south: the zones meet only at
  their sides, so a diagonal is two steps); enemy levels at difficulty d are 10d−9 to 10d. Each zone has a main story ([stories.md](stories.md)), which settles its
  settlements, its enemies and its name.
- **Zone size:** a cell is **1344 × 1344 m** (`Terrain.SIZE`, a whole number of 64 m
  chunks): a good 3 minutes to cross at 7 m/s. Six groups per kind of enemy the zone lists.
- **Borders:** each border between two land zones is a mountain range, a river or a dense forest (section 2.2),
  with one road across it (none to the sea).

## 2. Terrain

- A **heightmap** per zone, 1 sample per 2 m, from layered
  noise (FastNoiseLite, seeded):
  - low rolling hills everywhere (amplitude ~8 m, wavelength ~150 m)
  - a few larger hills (up to ~25 m) away from the center
  - flattened areas for the settlement, roads and camps
  - gentle roads (`Terrain._grade_roads`): along a road the ground climbs about 10% at most; hills
    and cliff tops in its way are lowered, dips partly filled, fading out to the sides
  - at the zone border mountains, a river's valley or a dense forest (section 2.2)
- **Water:** a river or lakes where the terrain is carved below the water level.
  In the Desert and the Ancient Desert the lakes are oases (date palms; in the Ancient Desert
  broad palms, zone info "palm"): palms grow only within 25 m of
  the water, and each water hole gets a ring of 8–14 of them (`Scatter._oases`, zone `oasis`).
- **Ground materials** blended in the terrain shader: grass, dirt (roads, camp grounds), rock
  (slopes steeper than ~35°), sand/mud by water. Textures are generated
  ([asset-pipeline.md](asset-pipeline.md)), made seamless, tiled every few meters.
  The deserts' roads (zone `road_stones`) are paving drawn in the shader instead: rounded
  stones about 0.4 m across set in the sand, each a little askew and its own shade, their
  slopes lit by the sun (a generated stone texture's painted shading came out flat once
  turned and blended against repetition); far off they fade to an even stone color.
  Cliff faces (terrain.gdshader `rock_face`) are laid in hex cells about 10 m across, each
  offset, some mirrored, tilted at most 7° (the rock's layers stay level), one a little lighter
  or darker than the next: the high straight walls of the crossings showed the same ledges row
  on row. Rock is judged by the triangle's own slope where the smooth normal (blended over 2 m)
  takes a wall's foot for flat ground.
- **Footprints** (`world/footprints.gd`): in snow (the North, and snow caps above a zone's
  snow line) and sand (Desert, Ancient Desert) the hero leaves a print every 0.72 m, left and
  right, pressed into the slope (deepest under the ball and the heel, the waist between them
  fainter); dark grey instead of bluish on the North's roads, beaches and rock (`_bare`); each lasts 12 s, fading over the last 5. Not in water, a
  dungeon or on something standing on the ground. Test: `--prints-log`.
- Walkable: slopes up to 45°; steeper is a wall.
- Collision: Godot `HeightMapShape3D` per chunk.

### 2.1 Sea, coasts, rivers and bridges

- **Ocean zones** (`ZoneTypes.is_ocean`, type `ocean`): open sea, nothing else (no town, trees
  or monsters; the minimap shows no town and no arrow there). Placed per 3×3 block of zones: at
  most one sea in a block, a single zone or a pair (east–west or north–south), never in its
  last row or column and never in the first ring round the start. So no more than two ocean
  zones ever touch and no land is cut off. Chance per block by land: Mediterranean 60%,
  Grassland and North 30%, the deserts and Unholy lands 20%. About 7% of zones are sea.
- **Coasts** (`Terrain._plan_coast`, `_apply_coast`): every zone looks at the ocean zones round
  it (its 3×3) and measures each point's distance to their squares in world space, so the
  shore matches across zone borders. The shore runs 60–280 m inside the ocean zone's
  neighbours (noise along it, plus coves and points). Its look varies with noise: a sand beach
  (32 m wide) or low cliffs up to 16 m; inland the normal terrain returns over 140–320 m. No
  mountain rim on a sea side, no crossing to an ocean zone. Small **islands** lie off the shore.
  Sea level −6 m, the floor 16 m below it. Nothing grows on the beach's sand (`Terrain.beach_at`):
  no trees, bushes, wild lavender, grass, tufts or flowers (Scatter, Clutter; pebbles yes; the
  islands keep theirs).
- **Harbour towns** (`ZoneTypes.harbor_town`): a land zone with exactly one ocean neighbour,
  always in the Mediterranean, otherwise 30%. A bay brings the shore to ~90 m from the plaza,
  a road leads down to a timber **pier** with rowing and sailing boats tied up (bobbing), and a
  rowing boat lies on the beach (`Waterfront.harbor`). The boats have floorboards above the
  waterline (open hulls showed the sea or the sand inside), the beached one rests on the highest
  sand under it. Pier, boats and timber bridges are old weathered boards (`assets/wood/planks.png`,
  generated and made tileable, mapped on each mesh's own axes) tinted by vertex colour; the pier's
  and the bridges' mapped along the grain (`Waterfront._grain`): their decks' planks lie across
  them. Test: `--harbor`.
- **Under water** (`Underwater`, `shaders/underwater.gdshader`): with the camera below the water's
  level (the sea, a lake, a river) the view is through murky blue-green water, everything fading
  into it with its distance (from the depth buffer), darker the deeper, wavering a little.
- **The water** (`shaders/water.gdshader`, `Terrain.water_material`: "lake", "river", "sea"):
  one shader for all open water. It is worked out from the scene behind it rather than laid over
  it see-through: what's under the surface (the screen, bent by the waves) dimmed and tinted by
  how much water lies over it (the depth buffer: clear in the shallows, the water's colour, deep
  blue far down), the sky's reflection at a slant (fresnel, water's 2% straight down), foam in
  a thin band at the shore (lapping in and out on the sea). Drawn whole, so where a river runs
  into its lake the two come out the same. Rivers' waves flow downstream (UV2), stilling into a
  lake. The sea: bluer, clearer, bigger waves. Towards the shore it fades in with the real
  (vertical) depth, and the beach slopes on through the waterline with no step, so the shore
  line is rounded (a 0.65 m step there put it on the 2 m height grid: straight runs, corners).
  Cost: ~5% on an integrated GPU. Beaches and lake shores
  use sand (`sand_tex`; a zone's path texture can be cobbles), except in the Unholy lands: dark
  wet earth there (the soil texture, its look set by the zone's `shore_tint`, `shore_base`,
  `shore_detail`).
- **Swimming** (`Player._swim_level`, `SwimClips`): where the water is deeper than 1.4 m the
  hero floats, his head out of it, at ~2 m/s, no sprinting or jumping. Lakes too. Moving, he
  swims breaststroke (lying nearly level, the head tilted up); still, he treads water. Both
  clips are keyed in code (`scripts/character/swim_clips.gd`) the way skeleton.py keys its
  clips, built for each body from its own rest pose (not in the exported bodies).
- **The sea's wall** (`Terrain._build_sea_wall`, `_walled`): about 50 m out from the shore
  (`SEA_WALL_OUT`), and at least 16 m clear of a harbour's pier (`PIER_SWIM`). Only a last stop:
  the player shouldn't run into it. Should he ever be in the water past it, he is put back where
  he last stood ("Too far out", `Player._deep_water`).
- **Rivers** start on a land side and run into the sea (a zone with a coast) or into a lake
  (32–44 m) inside the zone (`_plan_river`, `_mouth_lake`). The lake's water is at the river's
  level, or 0.4 m under the lowest ground round it where that is lower (the river's own channel
  through its rim not counted: the lake came out 1.3 m under the river, whose last metres of
  water hung over it). The river's strip of water runs on over the lake's (a disc of 1.45 radii,
  `LAKE_WATER`, its top a centimetre under the lake's level) to the first point where it lies in
  that disc edge to edge; there the lake takes its flow on. (Ended where its middle first reached
  the lake, a river coming in at a slant left a wedge of bare ground under the water between its
  end and the disc's edge: a hole in the water.) From where its strip first reaches the disc it
  is at the lake's level; where the lake lies lower, its last 60 m before that come down to it,
  its bed dug down with them (as deep under its water as before), steep stretches white water.
  The water level the game uses (wading, ripples) follows the river's final levels, and in the
  lake the lake's.
  Its course meanders (`_meander`: the wander smoothed, then swung side to side up to ~30 m,
  a swing every 100–150 m; not at its ends, not near the settlement or a road). Its width
  varies along it (±30%, slow noise, `wids`) and its banks are ragged (bank noise, up to 28%
  wider; `_rwl`). Where it crosses a road it bends to cross nearly square
  (`_square_crossings`). (A zone's own river; those on the borders: 2.2.) Its water starts where its course levels out: the steep drop from the
  border's mountains is a dry ravine (water there was a tilted sheet). Steep stretches get
  white water and flow faster. A river ends where it first comes to the sea (it wound on over
  the bay). **In frozen lands** it is ice to walk on (`_river_ice`): its bed flat 5 cm under it
  (`ICE_BED`, as the lakes'), the ice laid over the terrain's grid and faded out toward the banks,
  running on into a lake's ice and a little over the sea at its mouth.
- **Bridges** where a road crosses a river (`_plan_bridges`, `Waterfront.bridge`): an arched
  stone bridge with parapets in the Mediterranean and the deserts, a timber one on piles with
  rails elsewhere. Built from pieces along the road's own path, so any length works: a **ramp**
  at each end up from the road, then as many **spans** between them as the length needs (stone
  ~7 m between piers, timber ~5 m between piles). It spans from where the road leaves the
  water to where it comes out again (followed along the road, up to 30 m each way), so both
  ends are on the road, and on up the banks while they rise (up to 20 m more: a river cut
  deep into the land had its bridge at the foot of a bank 3-4 m high). Where the road meets the river at under 16° it stays a ford. Shrines
  halfway along a road move along it to dry ground (one stood in a ford). Walkable; monsters
  wade the ford under it.
- Tests: `--feature river` (every zone has a river), `--feature-log` (rivers, bridges). Seed 1
  (test runs): ocean at (-2,-2)/(-2,-3) and (-3,0)/(-3,1); harbour town (-2,0).

### 2.2 Borders between zones

Worked out from the world's seed and the two cells alone (`world/zone_border.gd`), so both zones agree;
each builds its own half up to the line. Check: `--border-check R` (the ground of both must meet).

- **Corners** (where four zones meet) are never walked: a massif behind a cliff, ~150 m round and 28 m up
  (`Terrain.massif_in`, walls for hero and monsters), or the sea. So no more than two lands' ground is ever
  underfoot in one place. What a border is fades into its corners over the last ~330 m.
- **Rivers** spring from a massif or a lake and run into a lake or the sea (`ZoneBorder.source`). From a massif
  they come as a **waterfall** of 27-34 m through a notch in its cliff into a wide pool with boulders
  (`Waterfall`, shaders/waterfall; its own sound). A **lake** (50-60 m in radius) lies on the border 444 m
  from its middle, just before the massif, half in each zone. The rivers
  are about 27 m wide, 3 m deep, in a valley of their own, with rapids and
  rocks. The current carries a swimmer off at ~5 m/s and pushes him back from mid-stream: he can get
  across, landing far downstream, or blink part of the way (Blink goes over water at its surface). They
  never freeze. Between two different lands the river hides the seam.
- **Dense forests** (not in the deserts): 30–60 m deep on each side, thicker towards the line, where
  thickets as high as two men close it (`Scatter._dense_forest`, `THICKET` per land; solid
  `Terrain.WOOD_WALL` m deep).
- **Mountains**: everything else, of varying height; an unseen wall along the line up in them.
- **The road's way through** (`ZoneBorder.style`, built by `world/border_works.gd`): over a river a
  timber or stone bridge; between a forest's trees past two standing stones; in mountains a narrow
  gorge, a pass over a saddle 13–18 m up, a ruined gate with its wall up the slopes, or a natural
  rock arch.
- **The ruined gate** is laid stone by stone (`world/masonry.gd`): two round towers broken off at
  different heights, a gatehouse wall over a ring of arch stones, walls up the slopes with breaches,
  fallen stones at the foot. Both halves draw the same random numbers and meet on the line. Its stone and
  the stone bridges' walls: `assets/stone` (`tools/textures/stone.py`).
- **Between two lands** the ground changes in ragged tongues and patches, up to ~44 m to either side (8 m
  along rivers) (`Terrain.seam`, shaders/terrain: `near_*`): each zone paints the other's
  ground on its own side with the same noise, so both agree. The dense forests mix both lands' trees and
  thickets the same way. Shore sand, the rock of the slopes and the **roads** blend too (`land_tex`: every
  land's road, sand and rock): paving breaks up stone by stone, dirt roads change in patches.
- The hero may cross wherever he can get through. Monsters keep to their zone (`Terrain.FOE_LAYER`: a
  wall along every border, open at the road).
- Tests: `--at-border STYLE[,DIST[,ASIDE[,LAND]]]`, `--border-tour NAME`, `--border KIND` (forces it).

## 3. The Grassland, and what every land has

- Meadows, farmland at the edges, small forests of oaks and birches, a river or lakes, bushes,
  rocks and flowers.
- **Forests:** clusters from a noise mask, 40–75% tree density inside; dense forest bands form
  the zone border where there is no cliff.
- **Roads:** about 4 m wide, from each crossing to the settlement, winding (midpoint-displaced
  curves), flattened into the terrain and painted with the dirt material.
  The grassland's and the North's earth is generated (`tools/textures/road_dirt.py`: colour, with the
  height in alpha, which the shader turns into relief). Its edge follows the true distance to the road's line
  (`Terrain.road_in`, in the mesh's UV.x), moved by noise worked out in the shader, so nothing repeats along it.
  A road that would wind into the sea or along its very edge is bent inland there (`_off_the_sea`).
- **Loading:** sent to a zone that isn't loaded (the wizard's teleport, Town Teleport, Ancestral
  Recall, waking after a death), the hero sees that land's loading picture until it is built (`LoadingScreen`).
- **Settlements:** one to three per zone, by its story ([stories.md](stories.md), 4): a village (a plaza, an **inn** and six simple houses in a palisade), a town
  (50 to 60 houses, cobbled streets, a stone wall) or a castle. Every friendly inn is a checkpoint and heals. No enemies within 60 m of a friendly settlement; the country round it and along the roads from
  the crossings has the zone's lowest levels, the country round the villain's seat its highest.
- **Shrines:** a shrine halfway along roads longer than 180 m, 6–8 m beside the road, facing it; every land
  has its own (`shrine/` in `TownHouse`: a mossy fieldstone niche, a rune stone, a domed pavilion, a cat goddess's naos, a marble
  aedicula, a black gothic chapel, a broken arch with a hooded saint), a little light in it. No
  checkpoint: standing by one (6 m) out of combat restores health, mana and energy like a camp
  fire (`Player._shrine_process`); only the inn is a checkpoint.
- **Farmhouses** (`Farmhouse`, `tools/pipeline/farmhouse.py`, `tools/build_farmhouses.sh`): one for every land with
  farms, in real size: a doorway with a door on its hinge, steps, a furnished room with a floor of boards. Only the
  farmers go in (from raiders); to the hero the house is solid.
- **Children** (`Children`, `tools/build_children.sh`): two to four in every town, playing tag on the plaza, resting and
  talking in between; a boy's and a girl's model of their own (`Villager.child_look`).
- Zone name generated in the style of English place names, shown on entering; the other lands' in their own tongues.

**Birds** (`world/birds.gd`, `world/bird.gd`; zone key `birds`: 22): blackbirds, robins, blue tits, wood
pigeons and magpies, made in code. About 22 keep within ~60 m of the hero (one left behind turns up on a tree ahead of him), at most three to a tree, sitting on limbs
that bear them (they sway along with the tree) and flying to another tree every 6–26 s (at night
they mostly sleep). A hero running up to 15 m makes them fly off, often low across his way. Decoration: no collision, not to be targeted.
Where they can sit is worked out beforehand for each tree model (`tools/pipeline/perches.py` →
`assets/nature/birds/perches.json`, read by `world/perches.gd`; run it again when a tree model of theirs changes, or for
a new one): limbs thick enough to be seen under a bird of that size, not too steep, never a twig's tip, with room for its body, seen from the
ground, with the sides it is open to (a bird takes one the hero can see it on, in a tree with few others in between); on leafy crowns small birds also sit on the foliage where there are real leaves under them. They face
across the limb, one to a perch, and aren't drawn on a tree too far off to be drawn itself.
The North has ravens, hooded crows and bullfinches (20), the Mediterranean collared doves, magpies, hoopoes,
golden orioles and bee-eaters (22). The Unholy lands have ravens (14, only in the bare dead trees), the Undead lands vultures (9, gliding on broad wings; `world/vulture_mesh.gd`, feathers by `shaders/plumage`); the
zone key `bird_mix` says which kinds.
When the hero crosses a bird's way (7 m), it goes for him a quarter of the time: it flies over him,
4.5 m above his head, or above the spot he will be at if he goes on as he does, and lets a dropping fall, almost straight
down (about a second). Standing still he is hit; stopping or turning off he is missed, and it splats on the ground. Then 4 min of peace. Not while he is dead, stealthed, swimming, flying, shapeshifted,
in a dungeon, or under a roof. The dropping stays on his head (`Player.soil`, a decal over whatever he wears;
on the paper doll too, and in the save) until he stands in water 1 m deep or swims, or
changes his headgear (off and on again will do). No effect on play.

## 4. Enemies

Tiers (health on top of the kind's own; mechanics.md, 4):

| Tier | Health | Damage | XP | Notes |
|------|-----:|-----:|---:|-------|
| Trash | 1× | 0.8× | 1× | Beasts, goblins; fight in packs |
| Elite | 1.4× | 1.4× | 2× | Mostly humanoids; the main source of gear |
| Champion | 3.5× | 1.54× | 3× | The named ones have a random modifier (Burning, Swift, Shielded, Thorned, Winged) |
| Boss | 6.5× | 1.68× | 5× | In the dungeons; the dragons and the sandworm outside |

### 4.1 Grassland Enemies

Level-1 values (`EnemyData`, where the other lands' are too), cooldowns in seconds.

| Enemy | Tier | Types | HP | Atk | Def | Res | Behavior | Speed | Group | Habitat |
|-------|------|-------|---:|----:|----:|----:|----------|-------|-------|---------|
| Wolf | Trash | Physical | 200 | 8 | 10 | 8 | Aggressive | Fast | Packs of 2–4 | Forests and forest edges |
| Boar | Trash | Physical, Nature | 240 | 9 | 12 | 6 | Defensive | Normal | Alone or pairs | Meadows, farmland edges |
| Goblin | Trash | Physical, Dark | 180 | 9 | 8 | 7 | Normal | Fast | Groups of 2–3 | Camps by water |
| Bandit (Rogue) | Elite | Physical, Dark | 320 | 13 | 9 | 8 | Normal | Normal | 2–3 | Camps within 40 m of a road |

| Enemy | Attacks and abilities |
|-------|----------------------|
| Wolf | Bite (auto-attack, 2.0 s); **Howl** once when the fight starts: Attack +25% for 15 s for the whole pack |
| Boar | Gore (auto-attack, 2.4 s); **Tusk Charge** when the hero is 8–20 m away: rushes in, power 55, knocks back 3 m; 12 s cooldown |
| Goblin | Club (auto-attack, 2.0 s); **Sling Stone** from 10–25 m before closing in: power 30, slow 30% for 4 s; 8 s cooldown |
| Bandit | Quick Stab (auto-attack 1.8 s, 20% crit); **Poisoned Blade** (Poison 15 s, 12 s cooldown); **Smoke Screen** once per fight at 70% health: a 5 m cloud for 9 s; the hero's attacks from inside it miss 50% (Overwhelm answers that) |

**The sandworm** (`Sandworm`, `WormBody`, `SandRidge`, `WormBones`; one in each Desert and Ancient
Desert zone, level 5d + 2, a boss with a name): about 25 m of ringed rock-coloured plates with five
jaws that open like petals, living under the open sand.
- **Seen:** every 3–6 min on the sand a ridge runs by at 35–55 m, or it leaps out of the dunes far
  off and dives again. Common monsters within 20 m of the ridge run from it.
- **It hunts** a hero on deep sand (`deep_sand`: off the roads, shores, rock, steep slopes, towns, camps
  and buildings, 130 m from where a road leaves the zone, 20 m of open sand all round) at most every 10–14 min, never one more than 4 levels below it, in a fight or
  camping. Its **hunting ground** out in the sand, marked by a great beast's bones, is different: walking in
  (30 m) always brings it.
- **The strike:** the ridge comes for him, the sand under him runs in (a circle of 3.7 m, 2 s), it bursts out
  there: heavy damage and a throw to who is still inside. Then it stands out of the sand for 10 s: a
  **bite** where he stood, a **fall** along a marked line (12.5 m), a **spray** of sand that hurts and slows
  him (a cone of 17 m). It dives and comes again; under 35% health three strikes in a row.
- **Safe ground:** off the deep sand it circles for 14 s and gives up (whole again); so it does when he gets
  75 m away. Immune to sheep, fear, sap, gouge and mind control; stuns hold it.
- Slain: an item of at least rare quality and its tooth (quests.md); another has moved in 20 min later.

**Rare beasts** (`Spawner._spawn_rare`, ZoneTypes `"rare"`; by the zone's seed, out in the
open far from the village and the roads):

| Beast | Chance per zone | Strength | Attacks and abilities |
|-------|----------------:|----------|----------------------|
| Gryphon (Physical, Air; ~4 m long) | 45% | Champion (unnamed), level 5d+1 | Beak thrust (auto-attack, 2.4 s); **Beak Strike**: power 35 and bleeding 15 s, 10 s cooldown |
| Dragon (~17 m long; red, green, golden, black or blue) | 12% | Boss with a name of its own ("Vyrathax the Crimson"), level 5d+8, twice a boss's health; a dark-red mark on the map | (Both are animated in `tools/pipeline/winged.py`.) Bite or a foreclaw raked from the outside in (auto-attack, 3.2 s); **Breath** of its element (a cone for 2.4 s at a hero up to 25 m away, standing and aimed at him, down at him at its feet; 15 s cooldown): red fire (burning), green poison, golden light, black shadow (heals it), blue frost (slows) |

Each dragon colour has spells of its own: red **Meteor Rain** (a warning ring, then two waves of
meteors on the hero's spot, burning), green **Toxic Cloud** (a poison fog 6 m round for 9 s),
golden **Searing Light** (a column of light, stunned 1.5 s) and **Golden Renewal** (below half
health heals 12%), black **Terrifying Roar** (stunned 3 s within 25 m) and **Life Drain**, blue
**Frost Nova** (frost creeps over the ground for 1.6 s, then everything within 10 m is frozen to the ground for 3 s: run out of the frost). They are meant to be gone round, not
fought, until the hero is far above the zone's level. No bounty is posted on them.

- Auto-attack power for enemies follows the same rule as the hero's (speed × 12) before tier
  damage scaling.
- Levels within a zone rise with the distance from the settlement: trash at the low end near it, elites at
  the high end.
- **The hero's first zone starts gently:** the lowest level reaches 130 m out from the town (`LEVEL_FROM_HOME`), also where the
  villain's seat is close. In that ring stand 14 single beasts of the land's easy kind (`ZoneTypes.EASY`, `Spawner._beginners`):
  boars, in the other lands snow wolves, scorpions, scarabs, crabs, dire wolves or zombies. Packs and anything tougher keep
  150 m away (`PACK_SAFE`). The first story quest and the first hunt ask for that kind (the Undead Lands' story starts with an errand instead).
  *Why: a level 1 hero with two or three skills can't yet fight a pack.*

## 5. Placement

- **Habitats** decide where each creature spawns (table above).
- **Groups** keep at least 30 m from each other (Poisson disc); group sizes are rolled.
- **Safe areas:** no spawns within 60 m of the settlement's middle and 20 m of shrines, no camps (tents and a fire; the
  story's too) within 150 m of a friendly one (`Spawner.CAMP_SAFE`), about 100 m from its gates; roads are
  quieter (no groups within 10 m) except bandit camps near them.
- **Density** grows with distance from roads and the settlement, highest near the zone border.
- A few enemies wander within 15 m of their spawn point.
- **Respawn:** 5 minutes after death, if the hero is more than 60 m away and its spot isn't in view.

## 6. Points of Interest

Raiders' camps (tents opening toward the fire, crates), farms, graveyards, ruins, necromancers' camps, pyramids,
old mines, pirate ships and dungeons; each in its place below, in quests.md or in dungeons.md.

## 7. The Lands and their Towns

- **Crossings:** one per border, placed along the border from `hash(seed, zone A, zone B)`, so
  both zones agree. Every crossing has a road to the settlement; the rim is lowered along roads,
  and near a crossing both zones meet at the same height (`ZoneBorder.cross_h`).
- **Hills** come from world-space noise (continuous across zones); lakes and roads per zone.
- **Loading:** a neighbor zone is built on a worker thread when the hero comes within 500 m of
  its border (`LOAD_DIST`), then attached; one more than 800 m away is unloaded.
- **Lakes:** 2–3 per zone, irregular shores, shallow (wade through); frozen and walkable in the
  North. Goblin camps sit by the water.
- **Settlement:** inn (checkpoint) north of the plaza, houses around it, a well; shrines halfway
  along long roads. Each land has five house models of its own beside the inn (the grassland four; `TownHouse`,
  next bullet); a town draws them in a shuffled order of its own, so no model stands twice in a town
  before all have stood. **Foundations** (`Placement.add_footing`): a building whose walls
  stop short of its lowest point (a step, a sloping base) gets a
  plinth: the hull of the walls' foot (the lowest level whose vertices span most of the
  footprint), drawn in a little, from there 3 m down into the ground, stone of the house's own
  colour (sampled from its texture at the foot). Worked out once per model.
- **North enemies** (`EnemyData.NORTH`): Snow Wolf (packs, Howl), Frost Wisp (floats, shoots ice
  from 14 m), Ice Troll (big, slow, Troll Smash), Berserker (elite, goes berserk at half health,
  Cleave).
- **Desert, Mediterranean, Unholy lands:** their own ground, trees, houses, music, light and
  enemies (`zone_types.gd`, `EnemyData.DESERT`, `WEST_EAST`).
- **Towns' buildings** (`TownHouse`, `tools/build_houses.sh`): modelled from shapes in real size, plaster and
  paint in two to four colourings per land. Up to six houses round the plaza, the open smithy in one's place,
  at most one chapel. Outside stairs and terraces can be walked on.
  - *Grassland:* a half-timbered tavern (inn); a thatched cottage, a fieldstone house, a jettied townhouse, a stone farm.
  - *North:* a mead hall with dragon heads (inn); a turf-roofed log cabin, a loft on a log store, a stone hut, a
    round hut, a steep Viking house. Snow lies on the roofs, icicles hang from some.
  - *Desert:* a caravanserai with a tiled gate and a turquoise dome (inn); a domed house, a bazaar with awnings,
    a tower house, a house with a wind tower, one with a roof terrace.
  - *Ancient Desert:* a pylon temple with flags (inn); a mud house with stairs to its roof, a villa with lotus
    columns, a stone house with painted eyes, granaries, a reed hut.
  - *Mediterranean:* a taverna with an arcade, a terrace over it and a tower (inn); a whitewashed Cycladic house
    with stairs onto its roof, a townhouse with a balcony, a stone house with a vine pergola, a tower house, a
    chapel with a blue dome.
  - *Unholy lands:* a gabled gothic inn with an oriel; a crooked house, a chapel, a manor, a dark boarded house,
    a gabled row. Their windows glow orange by day too.
  - *Undead lands:* a necromancer's tower with flying buttresses (inn); a plague house, an apothecary, a rotten
    chapel, a fieldstone homestead with a wood shed, a rotting thatched house. Candlelight in the windows: people live here. In the wild:
    roofless ruins and bone huts.
- **Champions:** every zone has three named champions ("Vessa Two-Scars") of its elite kind (or, in a land with a pool of champion kinds, each of another kind: the Mediterranean's are drawn from cyclopes, minotaurs, corsairs and hoplites. Cyclopes are one-eyed giants about 6 m tall, with names and titles of their own: "Brontes the Shepherd"; they bring a big club down or sweep it low at the hero, and stamp the ground in a Thunder Clap that hurts and slows the hero within 8 m), far
  from the settlement and at least 160 m from each other: level 5d + 1, 3.5× health, +15% stats, 1.2× size, an orange nameplate
  and an orange dot on the minimap. Always drops gear (uncommon or better), 40 × level bronze,
  3× XP. Respawns like everything else (5 min); its bounty handed in, a new champion (a new name) takes its place and rises as soon as the hero is away (quests.md).
- **Inn:** merchant (design/items.md) and notice board with quests (design/quests.md).
- **Ancient Desert:** a desert zone is Middle Eastern or Ancient by
  smooth noise over the grid (`ZoneTypes.type_at`), so neighbors usually share the theme. Same
  sand as the desert, fewer trees; two pyramid groups per zone 70–180 m from the settlement
  (`Settlement.landmark_spots`, computed before vegetation: trees keep 45 m away, other enemies
  30 m): a big pyramid facing the settlement, two small ones beside it, a sphinx or a pharaoh
  statue in front. Obelisks before the temple (inn). Enemies
  (`EnemyData.ANCIENT`): Scarab (swarms of 2–3, aggressive, Hard Shell), Cobra (spits venom
  from 12 m, Venom Bite; built in code, `enemies/serpent.gd`: reared up with its hood spread
  when still, slithering stretched out when it moves; scaled skin, `shaders/serpent`; a modelled
  head with brows, eyes, nostrils, a jaw that drops open to strike and a flicking tongue; the
  desert's Sand Snake the same body in sand colours, dark pale-edged saddles and slit pupils), Mummy (slow; Wrap: 30% slow for 5 s; Ancient Curse: −25% Attack for
  10 s), Tomb Guardian (elite, 32–55 m from a pyramid; Sun Strike: Holy blow; Sacred Ward).
- **Sky** colors are part of the zone type (murky grey-green in the Unholy lands, pale gold over
  the deserts); so is the fog density (`fog_density`, default `DayNight.CLEAR_AIR`).
- **Fog** comes with the weather. Every land has clear air, except the misty Unholy and Undead lands
  (`fog_end`: m where it is full). Low quality ends the world in thick fog instead.
  Medium and High draw it to 1400 m, past the mountains on a zone's far side (`GameMenu.QUALITY` far).
- **Houses fade like the land:** the dirt laid over them (`shaders/grime`) takes the fog too.
- **The grassland's trees and bush** (`tools/pipeline/tree.py`, species with `fine`): leaf cards are sprays of some
  80–130 leaves at about their real size, bark has its height in alpha. High adds relief and moss at the foot of the
  trunks and sun through the leaves (`tree_detail`, `GameMenu.QUALITY` trees).
- **Trees go one by one:** each tree with our own shaders fades by its own distance over the last 12 m of the view
  range, as a fine dither (`shaders/far_fade`). Godot's own fade took a 64 m patch at once and drew it without depth.
- **Lakes and rivers fade like the land:** they take the same distance fog. What shows through the water is fogged
  already, so the shader takes that off first (`DayNight._fog_globals`, `fog_at` in `shaders/water`). The sea takes
  none: it stays blue to the horizon.
- **Unholy lands as a haunted forest:** dark pines and dead trees grow denser and over more of
  the zone (`tree_density` 1.5, `forest_min` 0.52, the forest-noise threshold), dark bushes
  (`deadbush`, the bush model tinted; `Scatter.MIX` puts tall gloomshrubs, bare thornbushes, low red-leaved
  bloodbushes and big thickets in many of their places, each with its own width) mix with gravestones, the grass is pulled toward a dull
  olive (`grass_tint`, alpha = amount, in the terrain shader), the light is pale green
  and a thick green mist (0.016; at night a dark green one, `night_fog`, `night_sky`) hides everything past ~100 m (vegetation is culled at 105 m,
  `view_range`, which keeps the frame rate near the other zones'). **Eyes in the bushes**
  (`world/bush_eyes.gd`): every 1.5–5 s a pair of faint yellow-green eyes (dimmed by the mist) may flare up in a
  bush 15–55 m ahead of the camera, stare for under a second (sometimes blinking) and close;
  at most two at a time; never in a bush within 13 m of the hero, and open ones close at once
  when the hero comes that close. `--eyes` shows many, often (screenshots).
- **The crypt** is no home: it stands in the wild instead, three to a zone (`world/ruins.gd`, as the Undead
  lands' wrecks).
- **Undead lands:** the other face of the east: an eastern zone is the Unholy lands or
  the Undead lands, half and half, by smooth noise over the grid like the two deserts
  (`ZoneTypes.land_type_at`), so neighbours mostly share it. The necromancers' country, a plague
  on everything: sickly yellow-green grass with grey mould (`undead_grass`), ashen mud paths
  with bone splinters (`undead_path`, also its shores), the grass gone dead and brown (the
  texture's colour shifted), no green left in the trees: bare dead trees (`baretree`: the dead
  tree without its leaf cards), rotting trees (`rottree`), and rotten mushrooms as big as trees
  (`shroomtree`, `shroomtall`, matte; the tall one recoloured from a red toadstool by
  `tools/pipeline/recolor.py`). Crows sit in 15% of the trees, one to three on the
  birds' perches (`Perches`; zone key `crows`, decoration only, no collision,
  drawn within 60 m). Among the bushes: pale fungus, bone piles, brown thickets, tall brown shrubs (`sickshrub`) and
  half-eaten bodies (`cadaver`). A pale yellow-green haze. Six graveyards, the
  Mausoleum, one farm (rotten pumpkins). Its town: see Towns' buildings.
  The ruined cottage and the bone hut looked deserted in a town:
  they stand in the wild instead (`world/ruins.gd`, info `ruins`, `ruin_count` 5), by a road
  but away from it, the town, the graveyards, farms and dungeons, in a small clearing.
  Before every bone hut is a **necromancers' camp** (`world/necro_camp.gd`): a cauldron over a camp fire, an altar
  with candles, skulls on stakes, a necromancer and two skeletons (from difficulty 3 two of each).
  The watch wear plague doctors' leather. Enemies (`EnemyData.UNDEAD`, with the Mausoleum's
  zombies and ghouls): **Necromancer** (elite caster in black and green robes, Life Drain from
  15 m; **Raise Dead**: two skeletons claw their way out of the ground between him and the hero,
  again once both are down, six in a life; raised ones never respawn), **Skeleton Warrior**
  (bare bones: `BoneBody` builds ribs, spine, pelvis and limb bones as one mesh skinned to the
  base body's rig, the body hidden; the generated skull worn over the head; sword and shield,
  Cleave),
  **Death Knight** (elite in black rusted plate, Cleave, Dark Pact, a diseased blow),
  **Abomination** (elite, huge and slow: Troll Smash and a rotting bite).
  A start land too (title paintings `title/undead_<class>.jpg`); the hero starts in the
  nearest Undead zone, difficulty 1 there.
- **Ground:** the terrain shader adds drier and darker grass patches, bare-soil spots and soil
  grit (zone key `bare`); **ground clutter** (`world/clutter.gd`) puts grass tufts, flowers and
  pebbles near the hero, more on High graphics quality.
- **Farms** (`world/farm.gd`; grasslands 2 per zone, Mediterranean 2, North 1, Unholy 1):
  150-330 m out, near a road, on open level ground, turned so that nothing of it stands on the road. Two plowed fields in the middle, the
  farmhouse (a home of the land: `farmhouses`, never a crypt or a villa) at their head and the land's own barn (`barn/` in `TownHouse`) on their right, both doors
  toward the fields; on their left a fenced pig pen with 3-5 pigs. The pigs are monsters like
  wild boars (`pig`: defensive, one group per pen, keeping to it), each with its own name
  (Herbert, Hilde, Truffles: `Farm.PIGS`, on its nameplate); strike one and only that one fights
  back (`loner`: no social aggro, the pen roots on). The fields carry their crop in rows: wheat in the grasslands and by the sea,
  pumpkins in the Unholy lands (the wheat and the pumpkins built in code); the North has no
  fields. Two farmers (friendly townsfolk, a man and a woman) walk between the fields, the pen and the yard. No
  other monsters stand within 42 m and no camps (bandits, goblins, cultists...) within 110 m
  (`Spawner.FARM_GAP`), no trees grow on it.
  Every farm belongs to a family (`Farm.FAMILIES`, made-up homely names, by the farm's place):
  "Applegate's Farm", shown as a banner on walking onto it (30 m), and the farmers are "Tom
  Applegate <Farmer>" and his wife. They give the farmer's quest (quests.md).
- **People's names** (`FolkNames`): townsfolk, gamblers, farmers and their families, soldiers and
  children of the quests have names of their land: Norse, Arabic, Egyptian, Greek, Romanian and Hungarian
  (unholy), old German (undead); English ones in the grasslands (the lists by trade in Villager, Farm, SideQuests).
  No two of a town's tradesmen have the same name (one shuffle per town).
- **Town names** (`ZoneNames.town`): every settlement has its own name from the land's
  syllables (Thornwick, Frostvik, Per-Merka, Ravenmora), shown as a banner on walking in through
  the palisade, on the minimap over the inn and on the notice board's messages.
- **Guards:** a monster a gate guard strikes turns on him and leaves the hero alone while he
  keeps after it (`Enemy.turn_on_guard`).
- **Village people:** a merchant at the stall, a wizard by the notice board (draws
  enchantments out into orbs, design/items.md 5) and two villagers walking over the plaza
  (`world/villager.gd`); they turn to face the hero.
- **Crafters** (`Settlement._build_crafters`, `world/workshop.gd`): a blacksmith, a
  leatherworker and a tailor, each at the door of one of the town's houses (never the chapel; the
  blacksmith's open smithy stands in the house's place). The
  trade's things stand beside the door, built in code: a stone forge with glowing coals under a
  hood, bellows, an anvil on a stump, a quench barrel; a drying rack of hides, a workbench with a
  rolled hide and straps, folded hides on a crate; a table of cloth bolts, a dress form, a line of
  dyed cloth. A sign on a post shows the trade as a picture, no words (`tools/pipeline/signs.py`): an
  anvil and hammer, a stretched hide and a round knife, scissors. The blacksmith's own smithy
  (`tools/pipeline/smithy_houses.py`, `assets/buildings/smithy/`) is all stone, nothing by the fire to burn: two arches open to
  the front to walk in through, the right side open over a low wall, a stone hood over the forge and a chimney open at its
  top; the only wood is three roof beams. Grey fieldstone under slates, limestone under clay tiles in the mediterranean, desert and
  ancient lands. Its ramp and floor are walked on, its roof holds the camera under it. They reforge armour (design/items.md 4).
  With no house left for one, the crafter stands on the plaza's south side, clear of the roads.
  In the Desert and the Ancient Desert all of them (and the farmers) wear white robes and
  white cloths over the head (`Villager.desert_dress`; the women's robe, head cloth and belt
  built with `MH_GEAR_ONLY=cloth_robe,cloth_head,belt` in tools/pipeline/mh_body.py).
- **World map** (M, `ui/world_map.gd`): visited zones with name, type and difficulty; their
  neighbors by type color only.

## 8. Wind and weather

- **Weather** (`world/weather.gd`, zone info `weather`): about a tenth of the time a storm
  rises for a minute or so and clears: sandstorms in the deserts, rain in the grassland and the
  Unholy and Undead lands (thunder in the latter two), snow in the North, none by the
  Mediterranean. Rain soaks the ground, grass and bark (shader global `rain_wet`) and they dry
  slowly after.
- **Wind** (`world/wind.gd`): one wind round the hero. A breeze of 1–6 m/s freshens and
  slackens over minutes and veers slowly round; each land has its own share (zone info `wind`:
  the North 1.35, the Mediterranean coast 1.25, the deserts 1.1–1.15, the Unholy lands 0.8,
  the Undead lands 0.65). Weather raises it (rain 9 m/s, a thunderstorm 12, snow 6, sand 16)
  and it holds its way while the storm blows. Gusts on top.
- **What moves with it** (shader globals `wind_dir`, `wind_speed`, `wind_gust`, `wind_shift`;
  `shaders/wind.gdshaderinc`): trees and bushes lean and sway (taller ones slower), their limbs
  bob and their leaves flutter, harder in gust cells that roll across the land with the air
  (procedural trees and palms: `shaders/leaf`, `shaders/bark`; dry bushes: `shaders/sway`;
  how much each gives: `Scatter.WIND`, `Scatter.SWAY`); the grass and ground clutter bend; the
  clouds drift at its pace; rain slants and is carried along, snow drifts along it, sand blows
  at its speed (particles and the veils over the screen); camp fires and torches lean
  (`Wind.lean`, not indoors); a strong wind is heard (`sounds/wind`, giving way to a storm's own
  sound). `wind_shift` (how far the air has moved) wraps at 1000 m, and every pattern that moves
  with it repeats within that, so the wrap never shows.
- **Clouds** (`shaders/clouds.gdshader`, `DayNight._clouds_process`): a slab of air with
  thickness, bent like the earth so it sinks toward the horizon. Each view ray is marched through
  it (12 steps, 9 on Low; up to 2.6 times as many low over the horizon, where long steps showed as lines); a flat noise places the big masses, round 3D noise makes their lumps,
  and the side toward the sun or moon is lit, the bellies dark. Thin streaks far above. Cover and
  tint per zone type (`clouds`, `cloud_tint`); rain closes them.
- Tests: `--wind S` (m/s, held), `--wind-dir DEG`, `--storm [L]`, `--no-storm`, `--weather-demo`.
