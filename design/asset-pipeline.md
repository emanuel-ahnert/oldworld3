# Asset Pipeline: Characters, Bones and Gear

> Part of the [Oldworld3 design docs](game-design.md).
> How to use the generation server: [gen3D-server.md](gen3D-server.md).

How the things in the game are made today:

| What | How | Where |
|---|---|---|
| Heroes, townsfolk, guards, children and nearly all humanoid enemies | A MakeHuman body on our skeleton; clothes, armor and hair are meshes grown off that body | `mh_*.py`, section 6.9 |
| The Skeleton Warrior (his rig) | One generated base body; an outfit is a texture baked onto it, with rigid pieces on bones | sections 1–3 |
| Creatures | Generated, then rigged by geometry | section 4 |
| Weapons, buildings, shrines, ships, wagons | Built from shapes by Blender scripts | sections 6.4, 6.5 |
| Props, ground textures, icons, title pictures | Generated | sections 6.5, [gen3D-server.md](gen3D-server.md) |
| Animations | Keyed in code, some from text-to-motion | sections 6.6, 6.7 |
| Sounds and music | Synthesized; music partly generated | section 6.8 |

TRELLIS (on the gen3D server) makes **static meshes**: one fused piece, no skeleton, its own UV
layout per model. Sections 1–3 say how the base body and the baked outfits come from that. They follow
WoW Classic: a character is **one fixed body**, most armor is **texture** on that body, and only bulky,
rigid pieces are separate meshes on bones.

## 1. Base bodies

The base body is made **once**, carefully, and reused by every outfit.

1. Generate it in an **A-pose** (arms about 45° away from the body, legs apart) in plain
   clothes, so limbs don't fuse. `gen3d image --object` with several seeds, pick the cleanest,
   then `gen3d model --image`
2. Clean it in Blender (script):
   - scale to real size (human ~1.85 m), feet on the ground, facing −Y (glTF +Z)
   - **remesh** to a closed (manifold) mesh, then decimate to the polygon budget. Raw TRELLIS
     meshes aren't closed, and Blender's automatic weights fail on them
   - **re-unwrap with our own UV layout** and bake the TRELLIS colors onto it. The UV layout is
     fixed per body type and split into slot regions (section 3)
3. Fit the **skeleton** (section 2) and compute skin weights
4. Export as `.glb`; Godot imports it

## 2. Skeleton and animation

- **One skeleton per body family.** Humanoids use bone names from Godot's
  `SkeletonProfileHumanoid`, so one animation library can be retargeted onto every humanoid
  body. Creatures have rigs of their own (section 4)
- **Placing the joints:** the body is in a known A-pose, so a script finds the joints from
  horizontal slices through the mesh (crotch, knees, ankles, hips, waist, chest, neck, head)
  and from the arm direction (shoulders, elbows, wrists)
- **Weights:** Blender's automatic weights (bone heat) on the remeshed body, checked in motion
  (shoulders, hips, knees), not only in the bind pose
- **Animations:** keyframed by Blender scripts (sections 6.6 and 6.7), on
  the shared skeleton: idle, walk, run, jump, two auto-attacks, ability strike, hit, death.
  Godot adds procedural layers: foot IK on slopes, head look-at, an additive flinch on hits,
  blending through `AnimationTree`

## 3. Gear

Slots are split by how they move:

| Slots | How | Why |
|---|---|---|
| Chest, legs, hands, feet, wrists, waist | **Texture regions** on the base body's UV layout. Equipping swaps that region's texture | Moves with the body perfectly, never clips, needs no extra rigging |
| Head, shoulders, main hand, off hand, belt buckle, knee guards | **Separate meshes**, each attached to one bone (`BoneAttachment3D` in Godot) | Rigid anyway; gives plate armor its bulk |
| Back (cloak) | Later: small mesh with 2–3 bones of its own | The only piece that needs its own motion |

### 3.1 Making an armor texture

1. Generate the whole outfit as a full-body model **in the same A-pose** as the base body
2. Align it to the base body: the same slicing as in section 2 finds its joints, then a
   per-region transform (legs, torso, arms) moves it onto the body
3. Bake its colors onto the base body's UV layout (Blender: selected-to-active, with a ray
   distance a few cm outward and inward)
4. Cut the result into the slot regions. One generated outfit gives a matching chest, legs,
   gloves and boots; slots from different outfits mix because they share the body and layout

### 3.2 Rigid pieces

- Generated on their own (`gen3d model "<helmet>"`), or cut out of an outfit picture: an
  RGBA PNG passed to `gen3d model --image` uses its alpha as the mask, so a helmet or pauldron
  can be masked out of the same picture the outfit came from, in the same style
- Each piece records its bone, offset and scale in the asset manifest

### 3.3 Trade-off

Armor on the deforming slots is only as bulky as the body under it. The rigid pieces make up for
most of that (as in WoW Classic).

### 3.4 Armor layers

A texture alone made plate legs look like painted pants. Plate now has **layers**: extra skinned
meshes on the shared skeleton, worn over the body and shown or hidden per gear (WoW's geosets).

- `tools/pipeline/armor.py <body_dir> <set> <out.glb>` builds a set from the base body itself:
  each piece is a shell cut out of the body surface between two heights (so it fits), smoothed
  sideways (the pants' folds go), rounded and pushed out from the bone axis, given thickness
  (Solidify) and hung **rigidly** on its bone, like real plates. Knee cops sit halfway
  between thigh and shin; the skirt is on the hips.
  - `plate_legs`: fauld (waist skirt, snug at the belt, lames), tassets, cuisses, knee cops,
    greaves, sabatons. `plate_shoulders`: pauldrons in lames.
  - `cut(..., arms=True)` allows arm vertices (pauldrons); otherwise vertices mostly weighted
    to the arms are left out (the hands rest against the thighs in the rest pose).
- Per-vertex data for `game/shaders/armor.gdshader`: UV.x = height above the piece's bottom
  edge, color = (inside, lame spacing, trim width, piece height). The shader draws crisp brass
  trim on the top and bottom edges, lames, polish noise and a dark inside. (Vertex colors alone
  gave torn-looking trims: the body mesh is too coarse for a sharp line.)
- Review: `anim_dev.py out --armor spike/body/plate_legs.blend --armor ... clip:view`.
- Game: `Humanoid.set_layer(key, path)` moves the glb's mesh onto the body's Skeleton3D;
  `Player._show_weapons` shows plate legs with plate leg items (or the warrior's default
  look) and pauldrons with a plate chest. The body's own legs slot stays underneath and shows
  only in the gaps (back of the knee).

## 4. Creatures

`tools/pipeline/creature_rig.py` rigs a prepared static creature
(`creature.py` output) by geometry, without remesh or bakes; `tools/build_creatures.sh` holds
the settings per creature and writes `<name>_rig.glb` (skeleton, skin, clips) and
`<name>_rig.json` (walk/run speeds at rate 1). The game uses the `_rig` model when there is one.

- **quad** (`style=bite|swipe|gore`, `lie=side`): legs tracked up from the feet to the belly,
  spine from hip to shoulder, neck and head toward the snout, a two-bone tail. Leg bones only
  weigh their own quarter of the body.
- **bug** (`limbs=N`, `claws=N`, `tail=1`, `turn=deg`, `core=f`, `spread=deg`): limbs are the
  peaks of a direction histogram seen from above (mesh islands and thickness failed: spider
  legs touch each other); a limb that is its own piece goes wholly to one direction; above the
  shell counts as limb (raised claws). Three bones per limb, parameterized along the surface.
- **snake**: the raised neck (above ~0.38 H) as a four-bone chain from the coil.
- Weights: inverse distance to the bone segments (power 4, allowed bones only), smoothed over
  the welded surface (glTF splits vertices at UV seams), top 3 kept.
- Clips are keyed procedurally; deaths are grounded by the deformed mesh (quads: the torso
  only, so thick folded legs may sink into the ground instead of propping the body up), limbs
  are laid on the ground by a numeric angle search.
- Review: `preview=<dir> view=side|front|top` renders 6 frames per clip, `weights=1` colors
  vertices by their strongest bone. Previews have no ground: check lying poses in game
  (`--creatures death --creature-t 2`) or measure the lowest point.
- **Shape guides for creatures** (the crab, 2026-12-14): text prompts gave crabs with one
  claw raised like a tail, too few legs or pincers that weren't pincers. A blockout of simple
  shapes in Blender (`game_src/raw/med/crab2_blockout.py`: shell, eight legs, two claws held
  forward) rendered as depth guides SDXL (`--control-scale 0.6 --control-end 0.45`: higher
  copied the blockout's smooth tubes, a plastic toy). The creature's facing comes from the
  model's longest axis, so check it from above: the crab needed `turn=32`.

## 5. Asset manifest

Every asset records: prompt, negative prompt, the seed passed (not `used_seed`), faces,
texture size, resolution, job id, date, the post-processing script and its settings, real-world
size, and for attachments the bone and offset. The pipeline must be able to rebuild every asset
from the manifest.

## 6. How it is done, and what was learned

### 6.1 Base body and baked outfits

Scripts: `body.py`, `outfit.py`, `skeleton.py`, `common.py`, `debug_joints.py` in `tools/pipeline/`.

- **Body** from one generated A-pose image: weld, voxel remesh (8 mm), decimate to 24k triangles, smart UV,
  bake the TRELLIS colors (2048²). About 8 s in Blender on the laptop
- **Joints by slicing** (edge–plane intersections, 2D flood fill per slice): crotch from the central parts
  merging, shoulder top from the width jump below the neck, elbows where the arm separates from the torso,
  hand tips as the lowest outer point
- **Slots** as a per-vertex attribute (`slot` color, R = slot / 8 + 1/16, from the dominant bone) and a
  shader that picks each slot's texture from outfit A or B
- **Outfit bake:** the outfit gets its own skeleton (same joint finder), the skeleton is posed onto the
  body's, then colors are baked into the body's UVs. Texels whose rays miss the outfit are filled with the
  body's own color (hit mask), so there are no black holes
- **Rigid pieces on bones:** placement in character space relative to the bone's rest position
  (offset, rotation, scale), converted in code
- **Generated weapons:** `weapon.py` aligns the long axis (PCA), finds the handle end by the pommel bump, puts
  the origin on the grip and scales to a real length

What to watch for:

1. **Pose by prompt is unreliable** (2 of 12 images usable), and outfits generated separately have other
   proportions. The cure is ControlNet (6.2)
2. **Alignment limits the bake.** A tabard between the legs moved an outfit's crotch and smeared the legs.
   Loose parts (tabards, skirts, capes) are lost
3. **The single-object check passes overlapping objects** (two crossed swords became one broken mesh).
   Generate the image first, check it, then `gen3d model --image`
4. **TRELLIS fattens thin, flat shapes:** sword blades come out cone-like, so weapons are built (6.4)
5. **Hair pokes through helmets:** it needs a head of its own under a helmet

### 6.2 ControlNet

The gen3D server takes a control image (`gen3d image|model --control <png>`, see
[gen3D-server.md](gen3D-server.md#pose-and-shape-control-controlnet)), using
`xinsir/controlnet-union-sdxl-1.0` (Apache-2.0). Peak VRAM 8.3 GB, about 80 s per image.

1. `tools/pipeline/control.py` renders the base body's front depth map (orthographic, near =
   white, front 25 cm of depth mapped, background black) from `body.blend`
2. `gen3d image "<outfit prompt>" --object --control depth.png` gives outfits in exactly the
   body's pose and outline: 2 of 2 knight images usable, both without a helmet as asked
   (before: 0 of 4 plate images usable)
3. The joints of the generated knight match the body's within 2 cm (crotch 0.78 vs 0.80 m,
   shoulder top 1.53 vs 1.52 m); the mail outfit before was 17 cm off at the crotch

Fixes found on the way:
- The spine's depth now comes from the legs just below the crotch; a waist slice picked up a
  belt flap and moved the outfit's spine 14 cm back, which tilted the wrapped torso
- Cycles' diffuse color pass is base color × (1 − metallic), which baked steel as black.
  The color bake now switches metallic off on the source, and a second bake carries the
  metallic/roughness texture (`<name>_mr.png`, glTF layout). The Godot shader reads both per
  slot, so plate armor looks like steel

Result: the knight's plate covers the body front and back, the belt line matches, metal shines,
and chest and legs mix with other outfits. Remaining:
- Folds of the base body's shirt are part of its geometry and show through as streaks under
  plate. Make the base body from a tight, plain outfit (or a smoothed body) so armor reads clean
- Small gaps on the forearms where the armor is far from the body
- Armor follows the body's silhouette closely (control_scale 0.7, control_end 0.8); bulkier
  plate may need a lower scale or end, at the cost of alignment. To try

### 6.3 Normal maps

`body.py` and `outfit.py` also bake a tangent-space normal map (`body_normal.png`,
`<outfit>_normal.png`) from the generated high-detail surface onto the base body. The game's
body shader takes the normal map per slot, like color and metallic/roughness. This puts plate
edges, mail and straps into the shading, and it cancels the folds of the base body's shirt under
armor (the map reproduces the outfit's surface direction). Detail is limited by the source
outfit: a prompt asking for articulated plate, mail at the joints, straps and buckles gives
far more than "plate armor".

### 6.4 Built from shapes

Thin, flat objects come out thick from TRELLIS (the sword looked like an umbrella), so weapons
are built by Blender scripts: `tools/pipeline/sword.py` (sword, dagger, short sword by blade
length), `staff.py` (crystal color), `mace.py`, `axe.py` and `bow.py`. Outfits: every class,
every humanoid enemy and the village people; `tools/build_characters.sh` rebuilds the base body
and re-bakes all of them.

### 6.5 Preparing generated props, and buildings

- `tools/pipeline/creature.py`: four-legged creatures (body along the forward axis, real length,
  feet on the ground; the head end is guessed, `flip` reverses it).
- `tools/pipeline/prop.py`: everything that stays upright (floating spirits, bushes, props),
  optionally cutting off the bottom part first: TRELLIS often adds a base, a soil mound or a
  flower pot (`prop.py in out height 0.3`).
- `tools/pipeline/seamless.py`: ground textures made tileable. Grass textures must show **very
  short** grass, or the blades look like they lie flat on the ground: "seamless texture of very
  short closely mown (dry / withered) lawn grass seen from directly above, dense tiny upright
  grass blades, ..." works ("short grass" alone still gives long blades).
- **Skin showing through armor:** where the bake ray (0.15 m) misses the generated outfit, the
  texel falls back to the base body, so a sleeve sitting a little off the arm showed a bare
  forearm. `outfit.py ... <height> <reach_m>` bakes those misses again with a longer ray
  (`reach` 0.4 for the plate, set in build_characters.sh; it filled 1.9% of the texture) and only
  then falls back to the body. Opt-in, because outfits with bare arms (berserker) would get
  torso colors on them.
- `tools/pipeline/shrub.py`: SDXL draws a small tree for every "bush" prompt (even with a
  negative prompt; ControlNet would help but needs more VRAM than is free while the box is
  gaming). The shrub (`nature/shrub.glb`, the Unholy bushes) is built instead from the generated
  bush: its canopy cut off the stem, six copies turned, scaled and leaning outward, merged into a
  low mound whose leaves reach the ground.
- Colors that came out wrong (the "dark" pines were frosty) are fixed in the game with a per-kind
  `tint` in `scatter.gd` rather than regenerating.
- Prompts that fail: groups of things (a bat swarm) touch the image border; ask for one object.
  "No pot" in a prompt still gives a mound of soil; cut it off.

- **Farmhouses (2026-12-22):** built from shapes (`tools/pipeline/farmhouse.py`, all five with
  `tools/build_farmhouses.sh`), because the farmers must fit through the door: a generated house has
  no doorway, only a painted one. Generated are just its textures.
- **The towns' houses (2026-12-29):** the generated ones had melted fronts, torn windows and painted
  doors, so every town's inn and houses are modelled from shapes in real size: one script per land
  (`tools/pipeline/<land>_houses.py`: med, grass, north, desert, ancient, unholy, undead) on a shared kit
  (`housekit.py`: walls with true openings, roofs of single tiles, slates, shingles, thatch, turf or snow,
  timber frames, logs, domes, parapets, vaults ...), textures from noise (`house_textures.py`), all with
  `tools/build_houses.sh LAND [house ...]` (`all`, `textures`). Vertex colours carry each tile's shade and
  a baked ambient shadow (depth on Low too); their collision is in the models (`solid*-convcolonly`).
  `house_preview.py` renders them in Blender in the game's colours (it reads `TownHouse`'s tables);
  `--town-tour` shows them in the game. Since 2026-12-30 the rest of the
  buildings too, on the same kit: the graveyards' (`grave_houses.py`: crypt, mausoleum, stepped tomb, palace, and
  the necromancers' camp's cauldron, altar and stakes), the road shrines (`shrine_houses.py`) and the barns
  (`barn_houses.py`), one of each per land, and the blacksmith's smithy (`smithy_houses.py`), one of grey stone and one for the warm lands. No generated building is left; generated are still props (stalls,
  notice boards, gravestones, obelisks, sarcophagi) and the Ancient Desert's pyramids and statues.
- **Village houses (2027-01-02):** the simple houses of the villages are on the same kit: the grassland's in `grass_huts.py`
  (logs, planks, wattle, turf, on posts), the other lands' in `land_huts.py` (snowed-in log cabins, mud cubes, clay huts, goat-hair
  tents, a boathouse, dry stone ...). The North, the Unholy and the Undead lands share wooden ones with the grassland, each in its own
  roofs and timber colours, since poor people build alike; the deserts and the Mediterranean have only their own. Each land's script lists them in its `HOUSES`.
- **Castles, town walls, streets (2027-01-02):** no files: `StoneKit` builds them in the game from a seed, with the houses'
  textures (one surface for every material, one collision shape). `tools/castle_look.sh out.png 1,2,3 LAND [hostile] [near|in|high|stairs|walk|yard]` shows several side by side.
  Field stone, rubble, blocks and the yard's cobbles are no pictures but laid stone by stone in `shaders/masonry.gdshader`
  (colours and sizes: `StoneKit.MASONRY`), so no wall repeats itself. Steps, wall tops and dressed stone are of the walls'
  own stone, and a narrow face is one row of stones along its edge. *Why: the repeating pictures showed on walls this
  long, and the steps and wall tops were another stone, cut across their edges.*
- **The warlock's demon wings (2027-01-01):** `tools/pipeline/demon_wings.py <out dir>` (about a minute;
  `WING_SIZE=1024` for a quick look, `mesh` after the folder leaves the textures) models both wings with a skeleton
  (arm, forearm, four fingers of three joints) and paints the hide for the whole open wing in one picture: creases
  from the wrist, branching veins, grain, holes and a torn edge in its alpha. `DemonWings` turns the joints,
  `shaders/wing_skin` bags the hide out as they fold. `tools/wing_look.sh out.png` pictures them, folded to open.
- **The rogue's cowl** (`mh_cowl.py`): 4.5 mm off the skin, following the head and drawn in below the ears.
- **Children (2026-12-22):** MakeHuman bodies like the townsfolk's (`mh_body.py <out> boy|girl`), with
  clothes and hair of their own; `tools/build_children.sh`.
- **The druid's antlered wreath (2026-12-22):** `tools/pipeline/mh_antlers.py`, laid round the outline of
  the head and his hair together (his cowl before stood out round the head like a mushroom).

### 6.6 Animations

- All humanoids share the base body's skeleton and clips (idle, walk, run, jump, attacks, hit,
  cast, death), keyed in `tools/pipeline/skeleton.py`.
- Locomotion comes from per-joint curves over the gait cycle (`RUN_LEG`, `WALK_LEG`; degrees
  from human gait data) through `make_cycle`. The body is lowered so the standing foot touches
  the ground; flight phases follow an arc.
- Iterate with `tools/pipeline/anim_dev.py` (renders side/front/back/three-quarter strips in
  seconds, `--export` writes `spike/body/body.glb`; copy it to
  `game/assets/characters/warrior/body.glb`).
- `tools/pipeline/rerig.py` re-detects the joints and re-weights without changing the mesh or
  UVs (the outfits stay valid).
- **Whole-body poses:** `_full(upper, twist, pitch, left, right, shift)` builds a
  pose where the pelvis turns (`twist`) and tips (`pitch`) over planted feet: the thighs carry
  the opposite rotation, so the legs keep their direction in the world. Legs are
  `(thigh, knee, ankle[, adduct])`. `make_clip` keys with `hips_drop` None lower the body until
  the lowest foot point is on the ground; `"body"` does the same for the whole body (falling,
  lying; bone lines widened by `_BODY_MARGIN`). Attacks, the combat stance (`_guard`, the
  "ready" loop), cast, hit, death and idle use them.
- **Pose experiments:** `ANIM_TEST=<dir>` makes anim_dev import `<dir>/anim_test.py` and call
  its `add(rig)`, which can add variant clips to render (or search a rotation numerically, e.g.
  the hand rotation that points the blade forward).
- `anim_dev.py --sword` holds the warrior's sword in the review renders.

### 6.7 Generated motion (MoMask)

- **Model:** MoMask (CVPR 2024, code MIT), text to motion, installed on the GPU box (own venv,
  outside the gen3d container; the path is in `design/local/gen3d-access.md`). It also runs on the box's CPU in about
  6 s per clip, so it doesn't need the GPU while the user games. HY-Motion 1.0 would be stronger,
  but its license excludes the EU.
- **Generate:** prompt files `game_src/motion/batchN.txt` (`name | prompt | seconds | repeats`),
  run the box's `gen.sh` on it over SSH (`design/local/gen3d-access.md`), copy the
  `.npy` joint arrays (frames × 22 × 3, SMPL joints, 20 fps) to `game_src/motion/batchN/`.
- **Retarget:** `tools/pipeline/motion_retarget.py` turns each bone toward its motion segment
  (swing in world space), with a calibration from a generated standing pose for the torso and
  feet (`spike/motion/calibration_idle.npy`). Loops are cut to one stride cycle from the steady
  part and kept in place; jumps keep only the airborne part. `STRIDE` lengthens the run's
  stride (generated sprints reach ~4 m/s, the game runs at 7) and `STANCE` narrows the idle.
- **Review:** `tools/pipeline/anim_dev.py out --motion game_src/motion/batchN run_1:side …`.
- **Use:** copy the chosen clip to `spike/motion/<clip>.npy` (run, walk, jump, idle so far);
  `anim_dev.py … --export` builds body.glb with them (hand-keyed clips remain for the rest:
  attacks, casts, hit, death). Set `CharAnimator.CLIP_SPEED` to the export's printed speeds.
- Prompts that worked: "a person sprints forward in a straight line as fast as possible",
  "a man walks straight ahead at a normal speed", "a person runs forward and jumps up high,
  then lands and keeps running". Plain "walks forward" often walks on the spot or in a circle.

### 6.8 Music and sounds

The sound effects are synthesized in code (tools/audio/makeaudio.py), the music partly generated. Generated
audio comes from models on the GPU box, set up like MoMask (own uv venv under `/data/audio`,
outside the gen3d container; `/data/audio/DOC.md` there).
- Music: ACE-Step 1.5 (MIT; outputs ours). `ssh <gpu box> 'cd /data/audio && ./gen_music.sh
  <prompts.txt> <out_dir>'`, prompt lines `name | caption | seconds | takes [| bpm]`
  (tools/audio/prompts/). Instrumental only; turbo model with the 0.6B planning LM (12 GB tier).
  ~35 s to load, then about 10-20 s per 30 s of music. Output 48 kHz stereo FLAC + .json (seed).
- Sound effects: generated ones didn't work. MOSS-SoundEffect v2.0, EzAudio (MIT) and Dasheng-
  AudioGen (Apache) were tried and removed: distorted, nothing like the prompt, or the prompt
  read aloud by a voice (trained on everyday recordings, not game sounds). Stable Audio was left
  out (gated, revenue-limited license). The effects are synthesized: tools/audio/makeaudio.py,
  hits by weapon and surface (hit_<weapon>_<surface>1..3: flesh, metal, bone, chitin, spirit).
- Picking: copy a batch to the laptop, `python3 tools/audio/listen.py <dir>` writes a listening
  page; the user picks takes (Claude can't hear them; it checks length, loudness, clipping).
- Battle music (2026-12-29): more takes of the prompt behind fight_elite_2 (about 80, also from its
  score, as a reference and repainted) never matched it; the user calls it a fluke, it stays as it is.
  What worked: a tune written as notes (tools/audio/tunes/battle_tunes.py) and orchestrated by ACE-Step
  (orchestrate.py: task cover, strength 0.6). The hunt tune was picked, for the Unholy
  and Undead lands: fight_unholy (ordinary fights) and fight_elite_unholy (elites and up, mixed with the
  common fight_elite takes). Each land has its own: fight_<music>,
  fight_elite_<music>. For the lands the user liked the plain synthesized tunes (battle_tunes.py, no drums)
  and turned down nearly all their orchestrated versions; flutes in those failed too. So: synthesize, don't
  orchestrate, unless a tune asks for it.
- Into the game: trimmed, loudness-normalized, music looped, as the same file names in
  game/assets/audio (so no code changes).
- Not used: MusicGen, YuE2, MMAudio, Sony Woosh (non-commercial weights).

### 6.9 The MakeHuman bodies

- `tools/pipeline/mh_body.py <out> male|female|boy|girl` makes a body with MPFB 2, the MakeHuman extension
  for Blender (its base mesh is CC0), from macro targets (gender, age, muscle, weight, proportions). The mesh
  keeps MakeHuman's topology and UVs; joints, skeleton, weights and clips are ours, as for the base body.
- **Gear made from the body itself** lies on it and moves with it: cloth, leather, mail and plate by slot, in
  cuts, dyes and patterns drawn by `shaders/cloth.gdshaderinc`. What a hero wears comes from his items
  (`Player.mh_dress`, `Humanoid.set_dress`). Only one piece again: `MH_GEAR_ONLY=<piece,…>`.
- Pieces with a script of their own: hair and beards (`mh_hair.py`), faces (`mh_face.py`), the Embroidered
  Robe (`mh_robe.py`), the shaman's gear (`mh_tribal.py`, `mh_headdress.py`), the rogue's cowl
  (`mh_cowl.py`), the druid's antlers (`mh_antlers.py`).
- **Creatures (2026-12-30): goblins, ice trolls, yetis.** `tools/build_creatures_mh.sh [goblin troll yeti]`
  (`GEAR_ONLY=1` with `CREATURE_WORK=dir`: only the gear). `mh_kinds.py` holds each kind's macro body, its
  targets (weights past 1 go further than MakeHuman's sliders), its bones' lengths and girths, its stoop and
  closed fingers (posed before the body is baked, so our clips keep them), a sculpt on top (nose, brow,
  muzzle, long ears) and a painted skin. `mh_creature_gear.py` grows teeth, claws, hides, fur, wraps, ice and
  the king's cape off that body; a piece's name says its material (`horn_`, `hide_`, `fur_`, `ice_`, `rag_`,
  `cloth.gdshaderinc`). Looks and colours: `EnemyData` `mh_look` (a list: they take turns by where the monster
  stands). The fist's middle, printed by the build, goes into `Humanoid.CREATURE_GRIP`.
  `tools/foe_look.sh out.png goblin:1,yeti front,back,face [run]` pictures them without the world.
- **The walking dead (2027-01-01): zombies and ghouls** are a fourth kind, `corpse`: starved and stooped, a decayed
  skin, rags torn through. The other humanoid enemies (bandits, nomads, hoplites, cultists, mummies, the giants,
  the minotaur...) wear the heroes' gear on the male body, all in `EnemyData` `mh_look`; a part's look is
  [colour, pattern, second colour, kind], the kind for cloth drawn as rags (14) or hide (12) instead of its own.
- **The abomination (2027-01-01)** is a fifth kind, `brute`: bloated, the right arm a bigger man's (a bone's size may be
  one side's own: `upperarm_r`). Its skins are patches round points on the body (`mh_kinds.PATCHES`); the skin's
  paint and the threads (`belt_stitches`) find the seams with the same function, so they lie on each other.
- **Enemies' weapons (2027-01-01):** `foe_arms.py` builds the spear (hoplites, living statues), the scimitar (nomads)
  and the cleaver (abomination); corsairs carry the pirates' cutlass. A spear only thrusts, is carried upright and
  levelled in a fight (`Humanoid.spear_level`). Their hit sounds: `Enemy.HIT_AS`.
- **Hands that close (2027-01-01).** The skeleton has no finger bones: `mh_hands.py` gives the people's bodies and
  the gloves two blend shapes, `fist_r` and `fist_l`, bent from MakeHuman's own finger joints (`mh_body.py <work>
  <body> hands` writes them), and lets open hands hang a little bent. It has to run again after a body or a glove
  is rebuilt. In the game `HandHold` closes the hand round whatever it holds, brings the forearm forward, keeps
  the wrist in line with it and holds staffs and spears upright in front. `tools/hand_look.sh` pictures it close up.
- **Robes that move like cloth (2027-01-01).** `robe_sim.py <male dir> <out> <clip> [preview]` hangs the long
  robe's skirt over the legs of the body playing the clip and runs Blender's cloth simulation (half a minute to two
  a clip; `-t 2` when several run side by side). Its table `CLIPS` has walk, run, idle, ready, cast_loop, jump, cast,
  release, attack1-3 and strike. Loops are closed and pushed clear of the legs; what plays once (jump, blows, a spell
  let go) starts from the cloth hanging still and keeps its last picture. Everything but the gaits hangs over a sleeve
  round both legs, as a skirt spans from leg to leg (over the legs themselves it fell between them, like trousers).
  The jump has the game's flight: next to no weight, the air from above, then from below. Written as `gear/robe_<clip>.exr`:
  a tile a frame (angle round the body x height) with the offset from where the bones put it, below them the normals.
  `RobeLegs` gives `cloth.gdshaderinc` the two clips that show most, with phase and share, and a spring's swing when the
  wearer sets off, stops or turns. Standing more than 45 m away the bones alone do. All long robes share the tables, also
  the women's and children's (scaled by the hips' height). A new or rebuilt robe: run `robe_mark.py` on it
  (its sleeves must not follow the skirt). Changed clips: run the simulation again. How far knees and thighs bend under the robe (`CLIPS` legs) must be the
  same as `RobeLegs.KEEP`. `tools/robe_film.gd` films them (also `cast`, `blows`, `jump`, `go`).
- **Casting gestures (2027-01-01).** `CastClips` (`game/scripts/character/cast_clips.gd`) makes nine casting loops and nine
  one-shots at runtime on each body's rest pose; `LOOP_OF` and `SHOT_OF` say which ability uses which (heroes' and
  enemies'; an enemy's plain bolt goes by its element, `bolt_Fire`). Not listed: the staff-raising `cast_loop` and the
  thrust `release`. Loops: hurl (a ball behind the head), sky (arms raised), pray, beam (palm at the target), drain, mind (fingers
  at the temple), ritual (arms wide), calm, tend. One-shots: throw, point, clench, burst, calldown, bless, shock, imbue, rally.
  Arms are given by the directions of upper arm and forearm; legs and hips are an older clip's, so the robes' simulated
  skirts fit without new simulations. A new ability: put it into the tables. `tools/cast_look.sh out.png hurl,throw
  [staff|two|none] [male|female|boy] [back]` pictures clips over time.
