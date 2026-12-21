# Quests (v1)

> Implemented in `game/scripts/items/quests.gd`, `player/player.gd` (`visit_inn`) and the
> tracker in `ui/hud.gd`. A first, simple version of the "quests" item in game-design.md, 10.

- Every inn has a **notice board** with three hunting quests for the enemies of its zone
  ("Thin out the Wolves 0/8", "Bounty: Bandits 0/4"). Arriving at the board (within 10 m of it) takes them on, so
  there are no dialogs; the tracker under the minimap shows them.
- Kills count anywhere. A finished quest says "complete! Ready to turn in".
- Arriving at the notice board of that zone (within 10 m) hands in the finished quests. Reward: XP like five kills of
  the quest's level (at most half a level), `25 × quest level` bronze, and an uncommon item
  (15% rare) for the hero's class. When all three are handed in, the board posts the next round
  (quest level +1 per round).
- Every reward brings an item, so only as many quests are handed in as the bags have room for; the
  rest stay finished (a message says how many places to clear) and are handed in as soon as room
  is made while still at the inn. Nothing is lost.
- Quest level = the zone's lowest enemy level + 2 + round. Elites: 3–5 kills, others 6–10.
- Saved with the hero (`quests`: active quests and rounds per zone).
- **Outgrown zones** (`ZoneTypes.outgrown`): a hero 8 or more levels above a zone's normal
  monsters (level ≥ 5d + 8, d the zone's difficulty) gets 1% of the XP there (kills, its lair,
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

Later: story quests with an NPC and text (Oldworld2's plots), delivery and exploration quests,
quest markers on the minimap.
