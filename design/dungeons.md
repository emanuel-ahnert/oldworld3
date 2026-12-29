# Dungeons

> The next big feature after 0.14. Implemented so far: the Grassland's **Goblin Lair**, the
> Unholy lands' **Mausoleum**, the Ancient Desert's **Pyramid Tomb**, the North's **Frozen
> Halls**, the Desert's **Sunken Palace**, the Mediterranean's **Labyrinth** and the Undead
> lands' **Necropolis** (one per zone type)
> (`game/scripts/world/dungeon.gd`, the entrance in `dungeon_entrance.gd`, the quest in
> `items/quests.gd`).

## 1. What a dungeon is

- A place of its own beside the open world: tunnels, caves and halls, entered through an
  entrance somewhere in a zone (a cave mouth, a crypt door, a ruin's stairs).
- **Each zone has one or two dungeons.** Zone types have their own dungeon types; the first is
  the Goblin Lair of the Grassland. Later ideas: an ice cave with trolls (North), a bandit or
  smugglers' hideout, sea caves (Mediterranean), a cultists' crypt (Unholy lands); the
  Mausoleum, the Pyramid Tomb, the Frozen Halls, the Sunken Palace and the Labyrinth are built.
- **Larger on the inside than on the outside.** The inside is not under the entrance: walking
  into the entrance teleports the hero (a short fade to black) into the dungeon's own space,
  built far below the zone, and walking out of the daylight at its start brings him back in
  front of the entrance (8 m out, facing away). While inside, the open world is paused and hidden (its enemies,
  villagers, grass and sky); the dungeon has its own enemies, light and minimap.
- **The way out** at the entry tunnel's end: a cave's tunnel (the Goblin Lair, the Frozen Halls)
  just ends in daylight, its own rock the opening's outline; a built dungeon's way ends in a
  wall of its stone with a doorway in the shape of the way in outside (a pointed arch in the
  Mausoleum and the Necropolis, a lintel in the Pyramid Tomb and the Labyrinth, a horseshoe
  arch in the Sunken Palace), the daylight behind it. The daylight is the sky and the sunlit
  land, a blurred picture of the zone outside in it, blown out bright; beams of light fall in,
  the floor and walls before it are lit. The camera stays in front of a doorway's wall.
- The inside is built when the hero enters and freed when he leaves (nothing of it costs
  anything outside).

## 2. Monsters

- **All champion level**: champion strength (3.5× health, +15% attack and defence, 1.54× damage), shown with
  "(Champion)" and the orange health bar, but no names or modifiers of their own.
- **About two levels above the zone**: the zone's enemies are levels 5d−4 … 5d (d = the zone's
  difficulty), its champion 5d+1; dungeon monsters are 5d … 5d+1.
- **Smaller groups** because of that: 1–2 monsters, never 3, and no two groups closer than
  14 m with open way between them (`Dungeon.GROUP_GAP`), so a pull brings one group, not 4-5. Inside a dungeon a pulled
  monster brings along **every monster within 10 m, of any kind**, with open way between them
  (not through the rock of the next tunnel); only the one pulled calls, those it brings call no one in turn (`Enemy._social_peers`).
  A sapped or polymorphed monster is never pulled along, and calls nobody.
- **No evading in a dungeon:** a monster after the hero follows him however far from its spot
  (outside, past 40 m and 6 s unhurt, it gives up: "Evade"); it goes home only when he dies.
- **Round corners and props:** chasing (and going home) a monster takes the way round, not
  straight at the hero: in the Labyrinth through its cells, elsewhere (tunnels, caves, the
  crypt, the tomb) on a route grid of 0.5 m cells, open 0.55 m from the rock and closed where a
  prop stands (a shelf in a niche, a cross or a coffin in the way, crates, the brazier), grown
  by a body's width; Godot's A* (`Dungeon._grid_way`), the grid built on the first chase
  (~50 ms). Straight at the hero they stuck at corners and on the crypt's shelves.
- **Never wedged:** a feared monster runs only along the grid's open floor (fear drove them in
  behind a coffin's dais or a cross, where they stuck once it ended); one that is on its way
  (chasing, going home) and makes no headway for 2.5 s steps over to the nearest open grid cell
  (at most 2 m off; `Enemy._unwedge`).
- **Patrols by the bosses:** a group within 12 m of a boss chamber's edge walks back and forth
  between its spot and one 11 m further from the chamber, a few seconds' look round at each end
  (`Dungeon._patrol_out`), so it can be pulled out there; a pull never brings a boss along (a
  boss is only fought by going for it).
- Idle monsters stroll only to open spots with a clear way there (they used to walk into the
  rock and stick); bosses stay within 2.5 m of their place in the chamber.
- Killed monsters stay dead until the hero leaves the dungeon (no respawns behind him); a new
  visit brings them back (the dungeon is built anew).
- **Bosses**: a named boss (6.5× health, +25%, 1.68× damage, a champion modifier, bigger) waits at the end of
  each tunnel, level 5d+2. A killed boss stays dead for the round of the dungeon quest (saved).
  Crowd control on bosses and kings diminishes and lasts 10 s at most (mechanics.md 6).

## 3. Treasure

- Every boss guards a **treasure chest** in his chamber. The chest is locked (a padlock, and
  "Locked: slay <boss>" when the hero comes near) until its boss is dead; then it opens like any
  chest, with better loot (an item always, rare or better a third of the time).
- Opened chests stay open for the round of the dungeon quest (a new round fills them again).
- A boss's chest holds an enchantment orb 30% of the time (items.md, 5).

## 4. Quest

- Killing a zone's champion and handing in its bounty at the inn posts the **dungeon quest**:
  "Clear the Goblin Lair: slay its bosses 0/N" (N = the lair's tunnels).
- While on the quest, the **minimap points to the entrance**: an arrow at the minimap's rim
  toward it, or the entrance's mark when it is on the map. Entrances are always marked on the
  minimap once close.
- Handing in (at the inn, like the other quests) gives a champion bounty's XP, money and an
  epic item a third of the time (else rare). The next champion round posts the next lair round
  (a new layout, bosses and chests back).
- Leaving the zone drops the quest like the other quests; the board posts it again on return
  (with the bosses already killed still counted).

### The library (a book for the wizard)

- Three dungeons in ten (by the round's layout; `Dungeon.LIBRARY_CHANCE`, rolled apart from the
  rest of the layout) have **one room more**: a little library at the end of its own dead-end
  tunnel off one of the rooms (in the Necropolis a gallery out of a hall's side to a small
  hall; in the Labyrinth a chamber off an edge cell, like the Minotaurs'). A group of the
  dungeon's monsters guards it.
- Against its back wall a small **bookshelf** (`BookShelf`, built of boxes: rows of old
  books, a candle on top lighting the room), one book pulled out, its gilt glowing.
- Coming close (2.6 m), the hero takes that book (a title like "Meditations on Salt and
  Silver") and says, in a speech bubble: "I have no use for this, but maybe the wizard in town
  is interested." The quest "The book "...": to a wizard" is on.
- The book goes along everywhere (leaving the zone does not drop it). **Any town's wizard**
  takes it on walking up to him ("Meditations on Salt and Silver! I've searched for this for
  years."), never the inn: a hunt's XP, twice its money, a rare item. With full bags he asks
  for room first.
- Each round's shelf gives its book once (`Quests.books`); a new round rolls again.

## 5. The Goblin Lair (Grassland)

- One of the **smaller dungeons: about 100 m of tunnels in all.**
- Outside: a pile of big boulders on open ground 150–350 m from the settlement, away from roads
  and lakes, with a black opening between them under a flat stone and a tall torch stuck into
  the ground on each side; nobody camps right in front of it.
- Inside: an entry tunnel from the daylight to a cave with a campfire, 18 m long and 7 m wide
  past its narrow mouth, with no monsters in it: room to pull monsters back and kite them; from there the lair
  **splits at random into 2–4 tunnels** (a new layout every round of the quest), each winding
  20–35 m to a **boss chamber with the boss and his chest**.
- Earth and stone: rough, lumpy walls of packed dirt and rock, a vaulted ceiling, a dirt floor.
  **Torches** on the walls light it (flickering, warm), with darkness between them; crates and
  boulders lie about.
- Monsters: goblins (55%), Goblin Brutes (25%: big, an axe, berserk when hurt) and Goblin
  Hexers (20%: small, throwing dark bolts), in groups of 1–2: one in the cave, then
  every 10–13 m along the tunnels, the first about 10 m in. The bosses are goblins or brutes.

## 6. The Mausoleum (Unholy lands)

- The Unholy lands' alone (the Undead lands have the Necropolis, 10b).

- **Outside: a big graveyard** far out (230–380 m from the settlement, on open ground away from
  roads and lakes): 40 × 40 m behind an iron fence (the small graveyards are 20 m), its gate
  toward the settlement. At the back the **mausoleum, the entrance**: a spired gothic tomb, 16 m tall, its
  black iron double doors in a pointed arch up three steps, a tall torch with green fire on
  each side (walk into the doors),
  three crypts round it, rows of graves, dead trees, a cold green glow. **Zombies and ghouls**
  roam between the graves (five groups).
- **Inside: a built crypt** from the same generator as the Goblin Lair, about 100 m: straight
  corridors of one width, upright walls of cut stone blocks, flagstones, a vaulted ceiling,
  damp green moss low on the walls; torches with cold green flames, a green fire in a stone
  brazier in the hall. 2–4 corridors from the hall, each ending in a tomb chamber.
- **The dead in the walls** (CryptDecor): stone facades stand out of the walls along the
  corridors (every 3–5 m on either side) and round the hall and chambers (between the torches),
  with niches cut deep into them, shaded dark toward the back:
  - **loculi**: three long niches one above the other, each with a coffin lying in it, walled
    up behind a slab with a cross cut in it, or open on a few skulls and bones; an iron cross
    on top of some;
  - **ossuary**: sixteen small cells in four rows, a skull (or two, or a bundle of bones) in
    each, a pale stone cross over them;
  - **tomb**: a tall niche with an upright coffin (a brass cross on its lid), skulls and an
    iron cross on the cornice.
  Round the hall and the chambers: gravestones and stone grave crosses, heaps of skulls; in
  each tomb chamber the vampire lord's own coffin, dark red, open on a stepped dais beside his
  chest, its lid pushed half off. Skulls and bones lie along the corridors. All built in code
  (no models); the facades block like the walls.
- Monsters: **zombies** (slow, tough; Infected Bite gives **Disease**: 2.5% of max health
  every 3 s for 15 s, and while it lasts all healing and health regeneration do half), **ghouls** (fast, aggressive, clawing)
  and **vampires**, all of champion strength. **Bosses: vampire lords** (life drain, mesmerize,
  dark pact), one per tomb chamber, his chest behind him.
- The quest: "Clear the Mausoleum", posted with the champion's bounty like the lair's.
- Models: ghoul, zombie and vampire lord outfits and the mausoleum building generated in
  game_src/batch15.sh (the outfits baked onto the base body by tools/pipeline/outfit.py).

## 7. The Pyramid Tomb (Ancient Desert)

- **Outside: the great pyramid** of the zone's first pyramid group (the one with the sphinx,
  which lies off to the side there so it doesn't block the way). Built out from the foot of its
  face toward the settlement: a **gateway of sandstone blocks**, two heavy jambs under a lintel
  and cornice with the **winged sun** in gold and lapis, a dark passage going in; a torch on
  each side and a **black jackal shrine** beyond each torch. Walk into the passage.
- **Inside: a painted tomb** from the same generator, about 100 m: straight corridors of one
  width with **upright walls and flat ceilings**, stepped up twice (corbelled) over the hall and
  the burial chambers. Big sandstone blocks; at eye height a **painted band of hieroglyphs**
  between borders of blue, red, gold and green blocks, a dark red dado below; flagstones with
  drifts of sand; the ceiling **night blue with golden stars**. Warm torchlight.
- **Furnishings** (TombDecor): niches in the walls along the corridors (every 3.5–5.5 m on
  either side) and round the chambers:
  - **sarcophagus niche**: a tall niche with an upright sarcophagus, the winged sun over it;
  - **false door**: a stepped frame round a narrow dark door, a painted panel over it;
  - **canopic shelf**: a niche at waist height with three or four canopic jars;
  - **statue niche**: a pharaoh's statue standing in a tall niche.
  The hall: a **fire in a bronze brazier**, four **columns** with papyrus capitals round it
  (clear of the ways out). Each **burial chamber**: the **sarcophagus on a dais** of two steps
  with canopic jars at its corners, a **jackal shrine** on either side of the chest, the **gold
  hoard**, two braziers burning. Canopic jars, a few skulls and bones by the corridors' walls.
- Monsters: **mummies** (50%), **scarabs** (30%) and **tomb guardians** (20%), all of champion
  strength. **Bosses: Anubite Wardens**, giants with a jackal's head in gold over black
  (Physical and Dark, an axe): **Cleave**, **Sandstorm** (a whirl of sand round him for 6 s:
  within 5 m the hero moves 40% slower and loses health every second, walk out of it) and
  **Sacred Ward** when hurt (defense +50%).
- The quest: "Clear the Pyramid Tomb", posted with the champion's bounty like the others.
- Models (game_src/batch17.sh): the warden's outfit (baked onto the base body) and its jackal
  head (worn on the head bone over the body's head: the enemy data's `head_model`); the
  sarcophagus, canopic jar, jackal shrine, column, brazier and gold hoard; the painted frieze
  (an image, mirrored along the walls; without it the shader paints rows of glyph shapes).

## 8. The Frozen Halls (North)

- **Outside:** the lair's pile of boulders, rimed with frost, clusters of glowing ice crystals
  between them, torches with cold blue fire.
- **Inside: a cave in a glacier**, the lair's winding layout: walls of blue ice (deep blue where
  thick, pale where the light catches it, white cracks, a faint glow of its own), snow on the
  floor, **icicles** hanging from the vault, torches with blue fire, clusters of **glowing ice
  crystals** by the walls.
- **Frozen in the ice** (IceDecor): blocks of clear ice stand out of the walls every 6–9 m with
  something frozen in each, seen dimly through it: a bear, wolves, a boar, a longship's prow. In
  the hall a **mammoth** in a great block against the wall (clear of the ways out).
- **Slippery ice:** glassy patches on the floor (two in the hall, one or two per corridor); on
  them the hero's speed picks up and dies away slowly (he slides).
- Monsters: **yetis** (45%: big shaggy snow beasts, berserk when hurt), **ice trolls** (30%) and
  **frost wisps** (25%), all of champion strength.
- **Bosses: Frost Giant Jarls**, blue-skinned giants with an axe, each beside his **ice throne**
  (a dais, a tall back crowned with crystal spikes, a cold light over it):
  - **Avalanche**: frosted rings grow on the floor where three icicles will fall (on the hero
    and near him), 1.6 s later they drop and shatter: a heavy Ice hit, and the hero under one
    is **frozen solid** (stunned 2 s). The ring is the warning: step out.
  - **Deep Chill**: every second the hero stands (nearly) still within 25 m of him he chills
    further (Chill: 10% slower a step, up to five). Moving thaws him. (It no longer freezes:
    that stun landed while the Avalanche rings were still growing and read as theirs.)
  - Cleave.

## 9. The Sunken Palace (Desert)

- **Outside:** the top of a palace wall standing out of the dunes, a band of blue tiles and
  merlons along it, a **horseshoe arch** in red and cream voussoirs going dark inside, sand
  heaped against it, its **onion dome** rising behind, green-glazed with a golden finial; a
  torch either side.
- **Inside: a djinn's palace under the sand**, straight corridors like the crypt's under a
  smooth plastered vault of dark cedar with a gold lattice: **zellige tiles** up to 1.6 m
  (a generated mosaic, mirrored), a dark blue band with a gold line, carved cream plaster
  above; **marble** floors in a diagonal check under drifts of sand.
- Furnishings (PalaceDecor): **horseshoe arches** across the corridors every 7–9 m, **brass
  lanterns** hanging between them, a **heap of sand** under a crack in the vault in each
  corridor and in the hall with sand still pouring onto it, glazed **urns** by the walls, a dry
  **fountain** in the hall.
- Monsters: **ember spirits** (35%), **scorpions** (35%) and **nomad raiders** (30%: treasure
  hunters who got there first), all of champion strength.
- **Bosses: Efreets**, fire genies with red skin and gold, flames down their legs:
  - **Ring of Fire**: flames rise in a ring of 4.6 m round the hero with one gap; after 1 s,
    inside it burns, the flames themselves three times as hard. Leave by the gap.
  - Fire Brand.
  - **The lamps:** three dark brass lamps stand on pedestals round each chamber; walking up to
    one lights it, and each lit lamp binds the chamber's Efreet further (**Lamp-Bound**: attack
    ×0.82 and defense ×0.85 per lamp), a small puzzle within the fight. The gold hoard beside
    his chest.
- Models (game_src/batch18.sh): yeti (outfit and a worn head), jarl and Efreet outfits, mammoth,
  longship prow, brass lamp, lantern, fountain, urn, the tiles image; the hoard from batch 17.

## 10. The Labyrinth (Mediterranean)

- **Outside:** the ruin of a palace front on a stepped platform: a broken wall of limestone
  blocks with a dark doorway and the first steps going down, a porch of two **red Minoan
  columns** (wider at the top, black cushion capitals) under a beam banded black and red, the
  **horns of consecration** on top; stubs of the walls of rooms behind, blocks fallen in the
  grass, a column standing alone broken off, drums lying about, two big jars, torches.
- **Inside: a maze**, not tunnels to chambers: a grid of 7 × 6 cells 6.5 m apart joined by
  straight corridors 3 m wide, carved as a tree by a random walk with about one wall in ten
  knocked through (loops), from an **entrance court** (four red columns round an altar with
  the horns) at the end of the straight entry. Plastered walls painted in bands: a red dado, a
  black and white line, **frescoes** (dolphins; bull-leapers: generated, mirrored), a band of
  running spirals, ochre above; the plaster has **flaked off in patches, more the deeper in**,
  the limestone showing. Gypsum slabs on the floor, a flat ceiling of dark beams.
- **Light wells:** two inner cells are open courts under a round limestone shaft up to the sky
  (the ceiling has a hole there): grass, an olive tree, lavender, a fallen column drum, a
  shaft of sunlight (with shadows) and the sky's blue at the top.
- **The thread:** the hero ties a red thread at the doorpost on going in and it runs out behind
  him on the floor; walking back along it (within 1 m of an earlier stretch) winds it up, so
  it always shows the one way back out (MazeThread). On the map too.
- **The map:** only where the hero has been (cells, the courts, the chambers), a way into the
  unseen drawn half; monsters there only when seen or fighting.
- Furnishings (MazeDecor): the bones of the lost (in dead ends, a skull against the far wall
  and a dropped torch; scattered along the ways), big **storage jars** in corners, torches on
  about half the cells.
- Monsters: **hoplites** (40%), **living statues** (35%) and **corsairs** (25%: treasure hunters
  who got lost), all of champion strength, in at most 7 groups, in cells three steps in and further,
  three cells apart.
  - **Living statues** are marble hoplites (club and shield of stone too): idle they stand like
    statues, unmoving; in a fight they **move only while the hero isn't looking** (off the
    screen or behind a wall). Seen, they freeze mid-step, but in reach they still strike.
- **Bosses: Minotaurs** in 2–3 chambers off the maze's far edges (top, left, right: each from
  the edge cell furthest along the ways on its side), round, 8.5 m, a ring of six red columns,
  the chest under the horns on an altar between two braziers, bones heaped by the walls:
  - **Bull Rush**: he paws the ground (1.15 s); his stamping runs a crack across the floor
    from his hooves, grit jumping from it, up to what stops him (that is the way he will run;
    it fades a few seconds after), then charges along it at 16 m/s. Whoever stands in it is thrown aside and
    stunned for 1 s (75 power). If it ends in a **column** he is **Dazed** 4 s (a wall: 2.5 s;
    stunned, defense ×0.6) and the column cracks; the third blow brings it down, falling the
    way he ran, and the hero is hurt where it lands (70 power, "Crushed").
  - Cleave.
- Models (game_src/batch19.sh): Minotaur outfit and a worn bull's head, the statue outfit (made
  all grey: tools/build_characters.sh), storage jar, horns of consecration, two fresco images.
  Columns, altars, the shafts and the grass are built in code; the crash's sound is synthesized
  (stone_crash).

## 10b. The Necropolis (Undead lands)

- The Undead lands' own: the **vampires and the Mausoleum belong to the Unholy lands alone**;
  the Undead lands are the necromancers' country (no vampires there, no vampire lords below).
- **Its own look, apart from the Mausoleum's churchyard** (no iron fence, gravestones, gothic
  mausoleums or crosses; inside no wooden coffins): older, pagan, black basalt and bone.
- **Outside: a city of the dead** (`Graveyard._make_necropolis`), as big as the Mausoleum's
  graveyard and as far out, with the **palace of the Undead King** at the back as the entrance
  (`assets/buildings/necro_palace.glb`, game_src/batch26c.sh, image 2605; made matte, then
  finished by tools/pipeline/palace_fix.py: image-to-3D had guessed its back and sides, torn and
  hanging in the air, and left a skull floating before its steps, so its front half is
  mirrored as its back and everything before its facade dropped, and three such stand one
  behind the other, `palace_fix.py … -0.22 3`): a 32 m wide, 38 m deep palace of dark stone
  in three bays of spiked crowns and skull reliefs (at a third of that depth it read as a
  gateway with nothing behind it), its portal black (`_portal_dark`, unlit, the opening's
  pointed shape set back in it: the core showed through as a stone wall shaped like a door;
  the back's mirrored portal likewise), built into the city's back wall (opened for its
  podium) and reaching out behind it to `NECRO_BACK_Z` (clearings there kept free of trees,
  no camps within 60 m; its podium as deep as the ground under it falls). It stands on a **podium of basalt**
  (`PODIUM_H` 1.6 m, a landing before the portal) built in the game with a dark core inside the
  model (its portal and the gaps between its towers showed through it), and **broad steps**
  (12 m wide, 0.2 m risers, cheek walls; as many as reach the ground) up to it, walkable (a
  slope collider over the steps' noses, flush with the podium: a lip either way stopped the
  hero). On the landing five more steps (0.24 m risers) up to the threshold in the portal, a
  block 1.2 m high under the model's slab, as wide as the slab runs (15.2 m, to the outer
  pillars' bases). Either side of the steps' foot a **colossal statue of the king** (5.6 m) on a
  pedestal. The door at `NECRO_DOOR_Z` on the landing (`Graveyard.door_lift`/`door_z` place the
  entrance's mouth there; leaving puts the hero at `NECRO_OUT_Z` before the steps). Round it a
  **low wall of dark basalt** with a skull on every pillar, the gate a wide opening between two
  tall pillars; from it an **avenue of obelisks** 7–8 m high (runes glowing green) and **bronze
  braziers of yellow-green fire** to the palace, two torches at the foot of its steps;
  **stepped tombs** of black stone beside the palace (x ±17) and one at the side; **rows of
  stone sarcophagi** instead of gravestones, some heaped with skulls; skulls and bones in the
  grass, dead trees.
  Skeletons and zombies walk between the sarcophagi. Models: game_src/batch25.sh
  (`necro_tomb`, `props/necropolis/`: obelisk, sarcophagus, sarcophagus_bones; made matte).
  (The first tomb-gate, `necropolis.glb` of batch24, is no longer used.)
- **Inside: the king's residence, not a crypt.** Its own plan (`Dungeon._necro_plan`, KINDS
  "halls"): **straight galleries 6.4 m wide** (box prims, `_box_tunnel`) that turn at right
  angles, **rectangular halls**, a flat floor and **12 m walls** (`NECRO_WALL_H`) under a
  stepped coffered vault (up to 20 m over the halls), no lean, no bumps, a soft light high in
  every hall for the vault; brighter and less green than the catacombs (ambient
  energy 0.22). From the entry a **great hall** (22×20 m: two colonnades, braziers, banners)
  opens, a brazier either side of every way out of it (marking the ways, the floor between
  them free); the **king's way** leaves it first (2–3 legs, the last 16–22 m long) to the **throne
  hall** (18×25 m); two to four side ways lead to the **halls of his servants** (16×14 m), with
  side halls and small treasure vaults on the long legs. A purple carpet edged with gold runs
  from the great hall along the king's way to the dais.
  - Shader style "necro" (cave.gdshader): **polished 2.4 m floor slabs** with pale borders, a
    ring and a bronze dot in each; walls with a pale plinth, **a frieze of skulls** at 4–4.9 m
    whose eyes glow faintly green and one twice as big at 10–11.7 m, drafted 2×1 m blocks; a
    coffered ceiling.
  - Decorations (`NecroDecor`, game_src/batch26.sh/26b.sh, `props/necropolis/`): **statues of
    the king** (stone, crowned, a sword, 4.2 m, the great hall's guardians 6.4 m; along the
    galleries and the king's way), **columns with a skull capital** (10 m on a 2.9 m pedestal
    of basalt with a skull on each face), **bronze cauldron braziers** of green fire (each a light),
    **purple banners** with a gold skull, **heaps of treasure** (gold left shiny, not matte),
    **urns**; pilasters with a skull between the bays; in the galleries the bays cycle torch /
    banner / statue. Monsters: skeleton warriors, zombies and ghouls, all of champion strength.
- **Sub-bosses, in turn** (`Dungeon.boss_kind`, KINDS "boss_cycle": both kinds in every
  Necropolis):
  - **necromancers**, each standing in a **ritual circle** glowing green on the floor (a ring
    and a five-pointed star, a skull at each point); they drain life and raise skeletons round
    the hero (their spells hit with their rank's weight and a quarter more, mana for 30 of them:
    at level 22 about 92 damage a second with the skeletons, a death knight 131; `--cast-sum`; since then **twice the damage** and twice
    the skeletons, four at a time and twelve in all: "boss_damage", "boss_raise", bosses only);
  - **death knights** (their own titles: "the Oathbroken", "Blackshield"...), each before his
    **open tomb** on a low plinth (walked over, `CryptDecor._collide_steps`) (where he rose from), his companions' sarcophagi along the
    walls; a sword and a **black kite shield with a bone-pale skull** (`weapons/
    kite_shield_skull.glb`, game_src/batch27.sh, image 2711; blackened, the skull made pale by
    tools/pipeline/relief_tint.py; every death knight carries it). As bosses they cast **Death
    and Decay** (enemy_data "boss_abilities"; `DeathAndDecay`): the ground round where the hero
    stands rots, a red pentagram in a ring of runes burning on it, dark red mist and faint
    skulls rising; after 1 s, 9 s long, the hero standing in it takes Dark damage every 0.5 s.
    Every 13 s (not at the first blow): step out of it and draw the knight after you.
- **The end boss: the Undead King**, in the throne hall at the end of the king's way, before his
  **throne** (dark stone on a three-step dais, enlarged, nine gold spikes along its top, a
  faded purple cushion, skulls) between columns and braziers. His crowned skull has **long
  crown spikes** (`king_skull.glb`, stretched by tools/pipeline/crown_spikes.py `0.14 2.8
  0.74`: only the crown's oval ring above the brow, not the skull). A giant dead king
  in old plate edged with gilt, a gold belt and a faded purple mantle, a crowned skull for a
  head, a sword (cleave, a ground smash, Dark Pact).
- **His ward:** while any of his servants (the necromancers and death knights) lives he takes
  no harm, a pale green shell round him (`Dungeon._ward_king`); each servant slain weakens it
  ("…'s ward weakens: 1 of his servants still binds it."), and it breaks when the last falls.
  So the way is: his servants first, then the king.
- The quest: "Clear the Necropolis", every boss (the king too) counted.
- Test: `--start undead --dungeon` (`--dungeon-boss N`), `--ward-test` strikes the king, kills
  the other bosses one by one and strikes him again; `--dnd-test` lays a death knight boss's
  Death and Decay under the hero. Views (`--crypt-view K`): great_hall, throne, dais, circle,
  knight, side_hall, vault, statue. `--pos-log` prints the hero's position, floor
  and dungeon every 30 frames (to check the palace steps).

## 11. Technical notes

- Layout: a plan (Dungeon.plan: tunnels as polylines, caves as circles), deterministic from the
  zone's seed (world seed and cell), the dungeon's index and the quest round. The open space is a 2D distance field (capsules
  round the tunnels' segments, circles for the caves, noise on the walls; the Necropolis uses
  boxes instead, `[ax,az,bx,bz,hw,-1]`, a negative radius marking a box from a to b of half
  width hw, and its halls carry "half" and "dir"); the walls come from
  its zero contour (marching squares), extruded upward with a lumpy displacement and leaning in
  toward the top; floor and ceiling are height fields over the same grid (the ceiling vaulted
  by the distance to the walls). Walls and ceiling have trimesh colliders (they also stop the
  camera: besides the spring arm's sphere, a ray along the arm, since the sphere missed rock it
  started inside of when the hero stood against a wall); the floor is a plane.
- The distance field looks only at the shapes near the point asked (Dungeon._bucket_prims: a
  6 m grid of the shapes within 4.5 m of each square; past that, "rock"): the Labyrinth has some
  sixty, and building every dungeon took about half as long after it (0.4-0.5 s; the
  Labyrinth 0.9 s).
- World.dungeon is the dungeon the hero is in; while it is set, World.height_at returns its
  floor, water and lava are absent, World.enemies holds the dungeon's monsters, the zones are
  disabled and hidden, and DayNight leaves the sun, the moon and the clouds off. The camera
  gets the dungeon's own environment (dark, warm ambient, a little fog).
- Saving inside saves the position in front of the entrance. Dying inside wakes the hero at
  his checkpoint outside, like anywhere.
- Test options (main.gd): `--at-lair` starts in front of the start zone's entrance
  (`--lair-dist M`; the pyramid's gateway is 20 m from its middle), `--dungeon` goes in
  (`--dungeon-at X,Z` to a spot inside, `--dungeon-boss N` in front of a boss chamber,
  or `--boss-dist D` m in front of the boss himself, `--no-ward` the king unwarded,
  `--dungeon-bosses` with only the bosses, `--dungeon-empty` none at all, `--dungeon-calm`
  they stand still, `--dungeon-mob K` all monsters of kind K, `--rush-dodge` the hero steps aside
  before each Bull Rush, `--dungeon-log` the hero's health and the nearest monster every 100
  frames, `--cam-yaw` turns the camera inside too), `--crypt-view K` in front of a
  niche of kind K (or the chest, the throne, a lamp...), `--no-hero`,
  `--lair-quest` gives the quest.
- Model tools for the Necropolis (tools/pipeline): `crown_spikes.py` (stretches a crown's
  spikes), `stone_tint.py IN OUT R G B [contrast]` (desaturates a model's texture and tints it,
  for stone statues), `drop_floaters.py` (drops loose fragments above the main part),
  `palace_fix.py IN OUT CUT [REPEAT]` (a building made from one front view: its front half mirrored as
  its back, what stands before its facade dropped and the cut capped), `relief_tint.py IN OUT [RAISE DARK BONE]`
  (a plate's relief bone-pale, the rest blackened: the shield's skull).
