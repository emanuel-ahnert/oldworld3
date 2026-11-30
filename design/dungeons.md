# Dungeons

> The next big feature after 0.14. Implemented so far: the Grassland's **Goblin Lair** and the
> Unholy lands' **Mausoleum**
> (`game/scripts/world/dungeon.gd`, the entrance in `dungeon_entrance.gd`, the quest in
> `items/quests.gd`).

## 1. What a dungeon is

- A place of its own beside the open world: tunnels, caves and halls, entered through an
  entrance somewhere in a zone (a cave mouth, a crypt door, a ruin's stairs).
- **Each zone has one or two dungeons.** Zone types have their own dungeon types; the first is
  the Goblin Lair of the Grassland. Later ideas: an ice cave with trolls (North), a bandit or
  smugglers' hideout, tombs under the pyramids (Ancient Desert), sea caves (Mediterranean), a
  cultists' crypt (Unholy lands).
- **Larger on the inside than on the outside.** The inside is not under the entrance: walking
  into the entrance teleports the hero (a short fade to black) into the dungeon's own space,
  built far below the zone, and walking out of the daylight at its start brings him back in
  front of the entrance (8 m out, facing away). While inside, the open world is paused and hidden (its enemies,
  villagers, grass and sky); the dungeon has its own enemies, light and minimap.
- The inside is built when the hero enters and freed when he leaves (nothing of it costs
  anything outside).

## 2. Monsters

- **All champion level**: champion strength (2.5× health, +15% attack and defence), shown with
  "(Champion)" and the orange health bar, but no names or modifiers of their own.
- **About two levels above the zone**: the zone's enemies are levels 5d−4 … 5d (d = the zone's
  difficulty), its champion 5d+1; dungeon monsters are 5d … 5d+1.
- **Smaller groups** because of that: 1–2 monsters, rarely 3. Inside a dungeon a pulled
  monster brings along **every monster within 10 m, of any kind**, with open way between them
  (not through the rock of the next tunnel), and they in turn theirs (`Enemy._social_peers`).
  A sapped or polymorphed monster is never pulled along, and calls nobody.
- Idle monsters stroll only to open spots with a clear way there (they used to walk into the
  rock and stick); bosses stay within 2.5 m of their place in the chamber.
- Killed monsters stay dead until the hero leaves the dungeon (no respawns behind him); a new
  visit brings them back (the dungeon is built anew).
- **Bosses**: a named boss (5× health, +25%, a champion modifier, bigger) waits at the end of
  each tunnel, level 5d+2. A killed boss stays dead for the round of the dungeon quest (saved).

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
  Hexers (20%: small, throwing dark bolts), in groups of 1–2 (rarely 3): one in the cave, then
  every 10–13 m along the tunnels, the first about 10 m in. The bosses are goblins or brutes.

## 6. The Mausoleum (Unholy lands)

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
  brazier in the hall; gravestones along the walls. 2–4 corridors from the hall, each ending
  in a tomb chamber.
- Monsters: **zombies** (slow, tough; Infected Bite gives **Disease**: 2.5% of max health
  every 3 s for 15 s, and while it lasts all healing and health regeneration do half), **ghouls** (fast, aggressive, clawing)
  and **vampires**, all of champion strength. **Bosses: vampire lords** (life drain, mesmerize,
  dark pact), one per tomb chamber, his chest behind him.
- The quest: "Clear the Mausoleum", posted with the champion's bounty like the lair's.
- Models: ghoul, zombie and vampire lord outfits and the mausoleum building generated in
  game_src/batch15.sh (the outfits baked onto the base body by tools/pipeline/outfit.py).

## 7. Technical notes

- Layout: a plan (Dungeon.plan: tunnels as polylines, caves as circles), deterministic from the
  zone's seed (world seed and cell), the dungeon's index and the quest round. The open space is a 2D distance field (capsules
  round the tunnels' segments, circles for the caves, noise on the walls); the walls come from
  its zero contour (marching squares), extruded upward with a lumpy displacement and leaning in
  toward the top; floor and ceiling are height fields over the same grid (the ceiling vaulted
  by the distance to the walls). Walls and ceiling have trimesh colliders (they also stop the
  camera: besides the spring arm's sphere, a ray along the arm, since the sphere missed rock it
  started inside of when the hero stood against a wall); the floor is a plane.
- World.dungeon is the dungeon the hero is in; while it is set, World.height_at returns its
  floor, water and lava are absent, World.enemies holds the dungeon's monsters, the zones are
  disabled and hidden, and DayNight leaves the sun, the moon and the clouds off. The camera
  gets the dungeon's own environment (dark, warm ambient, a little fog).
- Saving inside saves the position in front of the entrance. Dying inside wakes the hero at
  his checkpoint outside, like anywhere.
- Test options (main.gd): `--at-lair` starts in front of the start zone's entrance,
  `--dungeon` goes in (`--dungeon-at X,Z` to a spot inside, `--dungeon-boss N` in front of a
  boss chamber, `--dungeon-bosses` with only the bosses), `--lair-quest` gives the quest.
