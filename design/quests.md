# Quests

> Implemented in `game/scripts/items/quests.gd`, `player/player.gd` (`visit_inn`) and the
> tracker in `ui/hud.gd`; the side quests in `world/side_quests.gd`.

- Every zone has a **main story** of five or six quests: see [stories.md](stories.md). This page is about all the others.
- Every village has a **notice board** with at most two (three in a zone without a story) hunting quests open at once for the enemies of its zone
  ("Thin out the Wolves 0/8", "Bounty: Bandits 0/4"). Arriving at the board (within 10 m of it) takes them on, so
  there are no dialogs; the tracker under the minimap shows them.
  The mouse over a quest there shows its level and zone and what its giver said (`Quests.words`, kept with the quest
  by `SideQuests.told`); a board's quest shows its notice.
- **At most five quests from a zone's towns at once** (`Quests.TOWN_LOG`; the main story isn't counted), so a player can keep them in mind: the
  board's and the townsfolk's together, at most two of them the townsfolk's (`GIVEN_LOG`: the pelts, the old
  mine, the lost caravan, the kidnapped child, the pirates). The town settles beforehand which ones it offers
  (`Quests.town_plan`): the easiest first, by about the level they need (`_ease`: common hunts and the pelts, then the
  caravan, the child, the mine and the elites' hunts, then the champion's bounty, last the dungeon quest), and
  only as many as the hero may have with those he has. So everything marked can be taken, and taking
  one never makes another go away; the rest isn't shown, and comes up when something is handed in.
  Nothing more than `REACH` (2) levels over the hero is offered yet, but always at least the easiest there is. *Why:
  a new warrior got wolf packs, bears and an elite bounty, and nothing for the level 1 boars outside the gate.*
  In the hero's first zone the first hunt is always the land's easy beast (`ZoneTypes.EASY`; [world.md](world.md), 4). Quests
  from out in the land (farms, the soldier, the bottle, the golden figure...) don't count and are never held back.
- **Marks over the heads** (`QuestMark`): a yellow "!" over whoever has a quest on offer
  (the town's plan, above), a yellow "?" over whoever a finished one is handed in to:
  the merchant, the wizard, the crafters, the mother, the soldier and his wife, the farmers, and the
  notice board itself. Seen from 60 m; it makes room for a speech bubble.
- **Quests belong to their zone:** leaving it cancels them (books, lamps and the like go along), and they are offered again on return.
- A story has side quests of its own choice (`side`), not all there are. A dungeon's quest is posted only in zones without a story.
- Kills count anywhere. A finished quest says "complete! Ready to turn in".
- Arriving at the notice board of that zone (within 10 m) hands in the finished quests. Reward: XP like five kills of
  the quest's level (at most half a level), `25 × quest level` bronze, and an uncommon item
  (15% rare) for the hero's class. Each visit tops the hunts back up to three, from the zone's
  kinds not yet hunted (each kind once only), the easiest first: common enemies before elites, then
  by the level they stand at there and how hard a fight they are at the same level (`Quests._hardness`, `EnemyData.toughness`: pack size,
  whether they attack by themselves, health and damage: boars before bears before wolf packs); every three handed in make a new round (quest
  level +1 per round). The champion's bounty, the dungeon quest and the farmers' quests don't
  count towards the three.
- Every reward brings an item, so only as many quests are handed in as the bags have room for; the
  rest stay finished (a message says how many places to clear) and are handed in as soon as room
  is made while still at the inn. Nothing is lost.
- Quest level = the zone's lowest enemy level + 2 + round. Elites: 3–5 kills, others 6–10, bears 4 (`Quests.FEW`).
- Saved with the hero (`quests`: active quests and rounds per zone).
- **Outgrown zones** (`ZoneTypes.outgrown`): a hero 8 or more levels above a zone's normal
  monsters (level ≥ 10d + 8, d the zone's difficulty) gets 1% of the XP there (kills, its lair,
  quests handed in at its inn; fractions add up), and its inn posts no new quests (no hunts,
  bounties or lair quest); finished ones can still be handed in. The board says so once.
- Champion bounties come one at a time: while none is open in the zone, the board posts one on
  the champion whose place has seen the fewest bounties (the lower place first), so they go round
  the zone's three champions. Handing one in puts a new champion in its place
  (`Quests.champion_gen` per place: a new name, `Spawner.champion_name`; it rises there as soon as
  the hero is away, not after the usual 5 min) and posts the next bounty. So champion bounties
  never run out. The minimap points to the champion the bounty wants.
- Handing in a champion's bounty (the first one does) in a zone with a dungeon posts its **dungeon quest** (clear
  the Goblin Lair's bosses; the minimap points the way): see dungeons.md, 4.

- **The farmer's quest** (`Farm`, `Quests.take_farm`; once per farm, `farms_done`): coming onto
  the farm (within 15 m of a farmer), the farmer calls the hero over and asks the hero to put down one of their pigs by name ("Our Herbert
  has turned nasty..."), and "Help the farmer: Herbert 0/1" is taken on. Meanwhile the two stand
  at the pen's gate, watching. Herbert killed: "Oh poor Herbert!" (the wife), "Thank you for your
  help." (the farmer), and the quest is handed in right there (within 10 m of the farmer, else on
  coming back to him; never at the inn), rewarded like a hunt. Another of their pigs killed: "Oh
  no, not Hilde! It's Herbert we meant!" (no quest open: "Hey! Those are our pigs!").
- **The sandworm** (`Sandworm`, find type `worm`, once per desert zone): the wizard of a desert town asks for
  a tooth of the zone's sandworm (one of the town's own quests, `GIVEN`; about as hard as the zone's
  champions); the minimap points to its hunting ground. Slain, it leaves its tooth, which goes along to any
  desert's wizard: big XP, money and an epic item. Slain without being asked, the tooth starts the quest by itself.
- **A book for the wizard** (`BookShelf`, `Quests.take_book`): now and then a dungeon has a
  little library; its book taken, the quest is on, and any town's wizard takes it in (see
  dungeons.md, 4).
- **The golden figure** (`GoldenFigure`, `Quests.take_figure`; once per zone, `figures`): in
  one of each zone's camps (bandits, goblins, nomads, corsairs, cultists...; drawn from the
  zone's seed) a little man of solid gold, 30 cm, lies on his back a few metres from the fire
  (the grass round him short, a glint now and then). Coming close (1.8 m), the hero picks it up:
  "Golden Figure" goes into the bags (a quest item: it can't be worn, sold or thrown away; with
  full bags it stays where it lies until there is room) and he says "This must be worth a
  fortune. I should return it to somebody who knows its value." The quest "The golden figure"
  goes along everywhere and ends at **the merchant of that zone's town**, on walking up to him
  ("Thieves took it from my stall last spring!"): the figure out of the bags, a hunt's XP, a
  little more than three hunts' money, a rare item.
- **The golden lamp** (`GoldenLamp`, `Quests.take_lamp`; once per Desert zone, `lamps`): out in
  the open sand, well away from the town, the roads and the camps, an old oil lamp of gold lies
  in the sand (40 cm, a glint now and then). Coming within 6 m wakes its **djinn** (`djinn`, an
  elite a level over the zone's: a blue spirit with a dark beard and topknot and a gold sash,
  hovering, a wisp of blue smoke for legs; he whirls up a sandstorm) out of it in blue smoke.
  Beaten, he comes apart in blue shards and the lamp goes into the bags ("Golden Lamp", a quest
  item; with full bags it stays where it lies until there is room): "Solid gold, and old. A
  merchant in town would pay a fortune for this." The quest "The golden lamp" goes along
  everywhere and ends at **any merchant**, on walking up to him (or selling it from the bags by
  him): he pays `300 × quest level` bronze (a dozen hunts' money) and a hunt's XP, no item. The
  djinn stays beaten once slain (`lamps` "freed"); fled from, he waits by his lamp.

## Side quests (`SideQuests`, `world/side_quests.gd`)

Each once per zone (`Quests.finds`, "type@x,z"; "done" once handed in). Their pieces are placed
with the zone (`SideQuests.place`, from `Spawner.generate`); quests with an item in the bags go
along everywhere (`carry`), the others drop on leaving the zone and start over there. The
minimap points to a quest's place (`goal`: a cyan diamond, an arrow at the rim) and marks its
own enemies (`Enemy.quest_tag`). They don't count towards the board's three hunts.

- **A message in a bottle**: a green bottle with a scroll on a river bank or lake shore.
  Picked up: a treasure map; at the place it shows (a little cairn), a rich chest rises out of
  the ground (`Treasure`; "dug": it stays). Money and XP; the chest has the rest.
- **The soldier's sword**: most zones have a dying soldier in mail by a road, in his blood.
  Coming within 3 m, he asks the hero to take his sword to his wife in the town ("Soldier's
  Sword" into the bags) and dies. His wife (named, "Soldier's wife") stands on the plaza while
  the sword is on its way; walking up to her hands it in: a rare item.
- **The cursed idol** (the Unholy and Undead lands' ruins): a stone idol with green eyes on a
  plinth. Picked up, four skeletons rise round it; in the bags it drains 2% health every 4 s
  (never below 30%) until any town's wizard destroys it: a rare item, a champion's XP.
- **The scarab amulet** (Ancient Desert): wrappings on an altar by the pyramids. Taking them
  wakes a "Cursed Servant" (a champion mummy) out of the sand; slain, he leaves a scarab amulet,
  which any wizard buys (`120 × level`, no item).
- **The leatherworker's pelts**: the leatherworker asks for 6 pelts (4 of an elite beast) of the zone's
  first beast (wolves, bears, boars, snakes, scorpions, crabs...); while it is open, 60% of those
  killed leave one (counted, not carried). Handed in to him: an uncommon item.
- **The old mine**: the blacksmith's ore stopped coming; raiders (the land's own) hold the old
  mine: a timbered entrance in a mountainside, boarded up, with rails, an ore cart and a heap of
  ore before it (`SideQuests.Mine`, `tools/pipeline/mine.py`; its place at a slope's foot is found
  with the zone's terrain, `Zone.mine`). They have a foreman, "<Name> the Foreman" (a champion). With them slain the hero takes a
  sack of ore from the heap; the blacksmith forges him an epic piece for his class.
- **The lost caravan**: the merchant's caravan was waylaid: his wagon slumped on its broken axle on a road (`tools/pipeline/wagon.py`),
  four crates strewn round it, three raiders still there. The crates (walked onto) back to him:
  a rare item.
- **Defend the farm**: the first time the hero comes onto a farm (at half of them, taking turns within a zone, the pig quest comes first and the raid on a later visit), three
  raiders come running at it from the far side, following the hero much farther than wild
  enemies before they give up (130 m, and 20 s without a hit); the farmers run into the house and shut
  the door behind them. The raiders slain, they come out again and the farmer pays (a rare item); the pig quest comes on a later visit.
- **Ransom for the child**: in a town with a camp of people near, a mother stands on the
  plaza: raiders took her daughter or her son for a ransom. The camp's people slain, the child (by the fire, calling for help) follows the hero home, running to keep up and waiting
  if he goes too far ahead; by her mother it is done: a rare item, a champion's XP.
- **Pirates on the beach** (`PirateShip`, `tools/pipeline/pirate_ship.py`): in a zone with a beach at the sea a
  pirate ship lies aground, heeled over, with a camp beside it: a captain with a name (a champion with
  a pistol) and five pirates. Not in the Unholy and Undead lands (`BLEAK`). A fisherman on the plaza asks for the
  whole crew's death, because they fall upon the villagers; then back to him: a rare item. The crew doesn't come
  back by itself; it is made up to full strength when the quest is taken.

Later: story quests with a plot.

Every open quest has a colour (`Quests.color_of`): its title in the tracker (with a ► when there is a
way to it), its arrow and mark on the minimap and its enemies' dots there. A champion's bounty is
always cyan and a dungeon's quest always orange; all others, the hunts too, each get another colour.
