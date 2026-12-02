# Quests (v1)

> Implemented in `game/scripts/items/quests.gd`, `player/player.gd` (`visit_inn`) and the
> tracker in `ui/hud.gd`. A first, simple version of the "quests" item in game-design.md, 10.

- Every inn has a **notice board** with three hunting quests for the enemies of its zone
  ("Thin out the Wolves 0/8", "Bounty: Bandits 0/4"). Arriving at the board (within 10 m of it) takes them on, so
  there are no dialogs; the tracker under the minimap shows them.
- Kills count anywhere. A finished quest says "complete! Return to the inn".
- Arriving at the notice board of that zone (within 10 m) hands in the finished quests. Reward: XP like five kills of
  the quest's level (at most half a level), `25 × quest level` bronze, and an uncommon item
  (15% rare) for the hero's class. When all three are handed in, the board posts the next round
  (quest level +1 per round).
- Quest level = the zone's lowest enemy level + 2 + round. Elites: 3–5 kills, others 6–10.
- Saved with the hero (`quests`: active quests and rounds per zone).
- **Outgrown zones** (`ZoneTypes.outgrown`): a hero 8 or more levels above a zone's normal
  monsters (level ≥ 5d + 8, d the zone's difficulty) gets 1% of the XP there (kills, its lair,
  quests handed in at its inn; fractions add up), and its inn posts no new quests (no hunts,
  bounties or lair quest); finished ones can still be handed in. The board says so once.
- A champion's bounty is posted once: handed in, the board remembers the champion's name and
  where it stood (`Quests.champions_slain`), and the same champion at the same place (the zone
  built again) gets no new bounty. The minimap points to a champion a bounty wants.
- Handing in a champion's bounty in a zone with a dungeon posts its **dungeon quest** (clear
  the Goblin Lair's bosses; the minimap points the way): see dungeons.md, 4.

Later: story quests with an NPC and text (Oldworld2's plots), delivery and exploration quests,
quest markers on the minimap.
