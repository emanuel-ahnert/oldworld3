# The Zones' Stories

> Part of the [Oldworld3 design docs](game-design.md). What is played: `Stories` (`game/scripts/world/stories.gd`, the
> other lands' in `world/tales/`), what plays it: `StoryWorks` (`world/story_works.gd`, one per zone).
> Written from a brief of January 2027.

## 1. What a story is

Every land zone has one main story: five or six main quests in a row, given by one person in the zone's first
settlement, each in another part of the zone, and at the end a villain and a lasting change. It takes the hero
through the zone's **ten levels** (section 3) in about an hour.

- **Three stories for every land.** The first is the land's frontier story: no villain with a name, one village, the
  old dungeon at its end. It belongs to the starter zone. The other two have a villain the zone is named after, whose
  castle stands at its far end.
- **Which zone has which** (`Stories.number`): from the world's seed and the zone's place only, so it never depends
  on the order the hero visits them in. Along a row and along a column the number changes by one or two of three at
  every step, so **neighbours that share a border never have the same story**, without looking at each other.
  *Why not draw at random and check the neighbours: the answer would depend on which zone was asked first.*
- The zone, its castle and its villain share the name ("Barony of Harold", Harold's castle, Baron Harold). A zone
  named after a person always has that person in it.

| Land | 1, the frontier | 2 | 3 |
|---|---|---|---|
| Grassland | The Frontier (Goblin Lair) | The Baron's War | The Outlaw Village |
| North | The Frontier (Frozen Halls) | The Blood Feud | The Endless Winter |
| Desert | The Frontier (Sunken Palace) | The Emir's Water | The Master of the Djinn |
| Ancient Desert | The Frontier (Pyramid Tomb) | The Pharaoh Wakes | The Serpent's Temple |
| Mediterranean | The Frontier (Labyrinth) | The Corsair Prince | The Tyrant's Statues |
| Unholy lands | The Frontier (Mausoleum) | The Blood Count | The Demon King |
| Undead lands | The Frontier (Necropolis) | The Siege | The Bone Cathedral |

## 2. Steps

Kinds (`do`): `kill` (so many of one kind, anywhere in the zone), `slay` (certain ones at a place), `fetch`, `find`
(a person), `free` (captives), `talk`, `scout`, `burn` (things to burn, break, close, light or wake: stores, siege engines,
and `StoryMark`'s beacons, graves, carts, circles, rifts, coffins, ice stones, people in ice, statues ...), `defend` (waves against the gate,
a farm, a caravan, a burial) and `boss` (the dungeon's king, or the villain before his keep with his guards).

- No kind twice in a row, kill quests aside; each step in another part of the zone than the one before.
- **The giver starts a step by himself** when the hero comes up to him: no window to accept it in.
  *Why: nobody turns the main story down, and the other quests work that way too.*
- The step is in the tracker and on the maps with its place. It doesn't count towards the town's five quests.
- **Things to gather are marked on the minimap,** each with a diamond (`StoryWorks.pieces`); the arrow goes to the nearest, the
  tracker says they lie on the ground, and their guards are plain enemies there. *Why: a hero slew the guards, marked in the quest's colour
  as if they counted, got two pages of four by chance, and looked for another place. A shaft of light on each was too much.*
- **Leaving the zone** cancels the open step, and it is offered again on return. Finished steps stay finished.
- **No step can get stuck:** what a step needs is put there when it starts (people, things, guards), at places checked for
  water, slopes and settlements; what is left of it goes when it ends. `tools/` and the test flags below play it
  through on many seeds.
- **The end** (`ending`): the villain's people are gone for good, living and to come; his garrison too, his gate stands open, and friendly banners hang there;
  a new house in the village, lanterns, lit beacons, clear air, a fountain running again, a burning castle, the serpent's bones on the steps, the tyrant in marble, both clans' shields over one gate, as the story says. The townspeople talk
  about it (`after`), the map marks the zone as completed, and it is all in the save. The reward is an epic item.

## 3. Levels and experience

- A zone of difficulty d holds the levels **10d−9 to 10d** (`ZoneTypes.LEVELS`), its first step at the lowest, its villain at the
  highest. Regions have a narrow range of their own: lowest round the friendly settlements and along the roads from the
  crossings, highest round the villain's seat.
- **Where a zone's experience comes from:** 40% main story (`MAIN_SHARE`, shared out by each step's level),
  20% side quests, 40% kills. *Why: with half from the story, side quests and the country itself were not worth
  a detour; with less, one would have to grind between two steps.*
- The hero's time in each zone is counted (`played` in the save), to compare with the hour a zone should take.
  Before: 6.2 levels for every visited zone, over eight heroes.

## 4. Settlements

- **Village** (radius 46 m): an inn and about six simple houses of what the land has, dirt roads, a palisade.
- **Town** (112 m; `TownWorks`): 50 to 60 houses in rows along two rings of cobbled streets and the roads' own, a market, a
  church, a town hall, a stone wall with towers and a gatehouse on every road, and people on the streets.
  No house on a road or alley; the steps up the walls end on a landing clear of the towers (`tools/wall_steps_test.gd` walks up them all).
- **Castle** (64 m; `Castle`): from its seed, made in code. It differs in outline (seven), place (hill, moat, plain),
  walls and towers, spires, the keep (four kinds), an inner wall, and the buildings in its yard; every land has its own stone. A
  story can ask for more: the frost witch's is of ice, the sorcerer's of brass, the demon king's black, the lich's of
  bones, each with a light of its own. Friendly castles are settlements like the others.
- **Every friendly settlement has all the merchants and crafters and an inn**, and is a checkpoint (the last one
  visited counts). *Why: no one should have to cross a zone to sell something.*
- Hunting quests are posted in villages only, at most two at once. All the boards of a zone share its quests.
- **No name twice in a zone** (`Zone.free_name`): traders, story people, farmers and side quests all draw from it.
  The leaders (`StoryWorks.LEADERS`) are always men, the tailor is a man or a woman.
- The inn stays at the north side of every plaza. *Why: everything that stands or walks in a settlement is laid out round
  it; settlements lie turned and moved as a whole (`TerrainAt`) instead.*
- The friendly settlements of the Unholy and the Undead lands are people's, and look it; only the enemy's are not.

## 5. Decisions

- **The villain's castle stands in the open world,** with a garrison and a gate that opens for the last step. It isn't a
  dungeon with a space of its own. *Why: it is the landmark the whole zone is about; one sees it from far off, walks round
  it, and after the end walks in with no loading.* The old dungeons remain as side content, and as the frontier's end.
- **Castles, walls and streets are made in code, houses are models.** *Why: no castle looks like the next for the price
  of no file at all; a house is seen from close by and often.*
- **Duels and allies are `slay` steps.** The clan's champion, the free djinn and the cyclops are beaten and keep their word.
  *Why: an ally that fights along is a system of its own; it may come later.*
- **The Corsair Prince's castle doesn't need a coast.** *Why: most Mediterranean zones have none, and the
  story would have been as good as never seen; his ships are told of.*
- **Saves from before** (version 4 and older, `Game._reworld`): the hero, his things, money and abilities stay; the world is new. He wakes in the
  nearest zone of his land that fits his level. Open quests end, but for those that don't depend on a place; quest items are paid for.
  *Why: no place of the old world is where it was.*
- **Roads keep each land's own surface,** in the villages too: dirt in the grassland and the North, paving in the warm lands. *Why: a paved
  high road that turns to dirt at a village's gate would look like a mistake.*
- **No two lords of one name near each other:** a zone's person is picked by its place in the grid
  (`Stories.person`), a name comes back three zones away at the earliest.
- **Frame rate** (laptop, Medium, a hero running out of the settlement, 2027-01-02): village 29, town 27, castle 20 to 23 frames a second; the old
  towns 27. The castle's cost is the open hills round it, not its walls (no faster without any buildings).
- **People and monsters get their figures as the hero comes near,** one a frame (`Villager.build_some`, `Enemy.look_near`).
  *Why: a town's people all made as its zone came in held the game at 7 to 10 frames a second for seconds. `--load-log` shows it.*
- **Something new to learn after level 20:** wanted, in a later brief.

## 6. Writing a new one

An entry in one of `world/tales/`, its id in `Stories.LANDS`. What an entry holds is at the top of `stories.gd`, what a step can
do at the top of `story_works.gd`, new villains in `EnemyData.TALES`. Texts are short, spoken, and have somebody in them.

Trying it out (`game/scripts/story_test.gd`): `--start LAND --story ID` starts there; `--story-log` prints every step's
place and level; `--story-at N` begins at step N; `--story-test` plays it to the end by itself, and says `STORYTEST DONE` or
`STUCK`; with `--story-drop` it also leaves the zone in the middle and comes back. Castles side by side:
`tools/castle_look.sh out.png 1,2,3 [land] [hostile]`.
