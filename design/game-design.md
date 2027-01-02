# Game Design Document — Oldworld3

> What the game is and how it plays; the other documents go into the details. Items marked `TODO`
> need a decision; items marked `IDEA` are suggestions, not commitments.

Oldworld3 is a **third-person 3D fantasy RPG with real-time combat** in the spirit of World of
Warcraft Classic, in a **procedurally generated, seeded world**.

| Document | Contents |
|----------|----------|
| [mechanics.md](mechanics.md) | Combat in real time, stats, damage, resources, status effects, aggro, death, XP |
| [classes.md](classes.md) | The nine classes: abilities, passives and perks |
| [items.md](items.md) | Items, loot, merchants, crafters, enchantments, mail |
| [quests.md](quests.md) | The notice board, dungeon quests, side quests |
| [world.md](world.md) | World generation, zones, towns, enemies, placement, weather |
| [dungeons.md](dungeons.md) | The dungeons, one kind per land |
| [tech-stack.md](tech-stack.md) | Godot, project layout, running, testing, saving |
| [asset-pipeline.md](asset-pipeline.md) | How characters, gear and other 3D assets are made |
| [gen3D-server.md](gen3D-server.md) | The generation server (SDXL, ControlNet, TRELLIS.2) |
| [stories.md](stories.md) | The zones' main stories, their steps, levels and settlements |
| [nightlog.md](nightlog.md) | History: what was built in November 2026, in order (not kept up since) |
| [prompts/](prompts/template.md) | Briefs for larger pieces of work: a template, and the one for the first version |

## 1. Vision

- **Pitch:** explore an endless generated fantasy world from behind your hero's shoulder, fight
  visible enemies in real time with WoW-Classic-style abilities, level up, and push into harder
  zones.
- **Inspirations:** World of Warcraft Classic (classes, abilities, combat feel, itemization),
  roguelikes and procedural exploration games (endless seeded world).
- **Target player:** a fairly experienced player; the game starts easy and gets harder outward.
- **Platform:** Linux and Windows desktop (x86-64). The target is 60 FPS on integrated graphics
  (the development laptop's Vega 8).
- **Playtime:** endless; the world grows as you explore.
- **One hero**, no party or companions. Single player.

## 2. Core Loop

1. Explore the generated world on foot (zones, roads, settlements, points of interest).
2. Spot enemies and choose fights; aggressive enemies notice you and attack.
3. Fight in real time: auto-attack, abilities on cooldowns, positioning, pulling one enemy
   from a pack instead of all of them.
4. Earn XP, money and items; learn abilities with levels; take quests in the towns; clear dungeons.
5. Push outward into zones of higher difficulty.

## 3. What is in the Game

- **Nine classes**, eight of them open to new heroes ([classes.md](classes.md)).
- **Eight kinds of zone** on an endless grid: the Grassland, the North, the Desert, the Ancient Desert,
  the Mediterranean, the Unholy lands, the Undead lands, and the sea ([world.md](world.md)).
- **A story in every zone,** three for each land, with a villain and a castle ([stories.md](stories.md)).
- **Villages, towns and castles** with an inn, a merchant, crafters, a tanner, a gambler, a wizard, a mailbox and a notice
  board; farms, shrines, camps, ruins and harbours between them.
- **A dungeon in every land**, each of its own kind, with bosses ([dungeons.md](dungeons.md)).
- **Quests:** hunts, bounties on champions, dungeon quests, and side quests ([quests.md](quests.md)).
- **Items** that show on the hero, enchantments, dyes and reforging ([items.md](items.md)).
- **Day and night, wind and weather.**

## 4. The Hero

- One class chosen at the start, of eight; the ninth, the Druid, isn't offered yet (see
  [classes.md](classes.md)). Also chosen: his name, the start land and the world's seed.
- Heroes are men for now. What he wears shows on him, piece by piece (see
  [asset-pipeline.md](asset-pipeline.md)). Customization of the face and hair: TODO.

## 5. Camera and Controls

WoW Classic style, keyboard and mouse. Gamepad: later (IDEA).

| Input | Action |
|-------|--------|
| W / S | Move forward / backward (backward at 64%) |
| A / D | Turn left / right; strafe while the right mouse button is held |
| Q / E | Strafe left / right |
| Space | Jump |
| Left mouse drag | Orbit the camera around the hero |
| Right mouse drag | Orbit the camera and turn the hero with it |
| Left + right mouse | Run forward |
| Mouse wheel, - / . | Zoom (2–15 m) |
| Tab | Target the nearest enemy: those fighting you first (up to 40 m, any direction), then others in front within 37.5 m (12.5 m while you are in combat); repeat to cycle |
| Left click on enemy | Target it |
| Right click on enemy | Attack it |
| 1–6 (F, R: 5, 6) | Main action bar |
| Shift+1–4, F1, F2 / Alt+1–6 | Upper / third action bar |
| T | Toggle auto-attack on the target |
| G | Healing potion |
| B or I / M / N | Bags / world map / abilities menu |
| C | Camp |
| Num Lock, mouse 4, middle mouse | Autorun |
| H | Hide the controls |
| Escape | Clear target, then open the menu |
| Shift (hold) | Sprint: 1.5× running speed (10.5 m/s) while stamina lasts (10 s, refills in 20 s, twice as fast standing still) |

- The camera never clips into terrain, trees or buildings: it pulls in toward the hero.
  Closer to his head than 1.15 m he turns see-through, at 0.7 m he is gone (`Player._camera_fade`), so it never looks into him.
- With Shift held (the sprint) a slot's key works too, unless Shift with that key has a slot of its own (`KeyBinds.slot_for`).
- Running speed 7 m/s, backward 4.5 m/s, turning 180°/s with the keys.
- Jump: about 1.5 m high, 0.8 s in the air; the way and speed of the take-off are kept in the air
  (he can turn, and from standing drift 2.5 m/s). A jump pressed up to 0.12 s before landing counts.
- Low things (steps, kerbs, flat stones up to 30 cm: `Player.STEP_UP`) he walks onto without a jump. Broad steps like
  the Necropolis throne's are one slope to walk on, for monsters too (`CryptDecor._collide_steps`).
- After looking round with the left button the camera swings back behind the hero once he moves.
- Blows land 0.33–0.36 s after the key (`CharAnimator.SHOT_RATE`).

## 6. UI

- Hero frame (health, and rage, mana or energy), target frame (name, level, health, elite marker), three action bars
  (main 1–6, upper Shift+1–4, F1 and F2, third Alt+1–6 by default, all filled in the abilities menu, N, where "Set keys" binds any key with Shift, Ctrl or Alt to a slot: KeyBinds) with cooldown sweeps, cast bar, XP bar, money, floating combat text, zone name on entering. NPCs speak in cartoon speech bubbles over their names (white words on black: `ui/speech_bubble.gd`, `Villager.say`; nobody of that name about: as a message), shown 1.3 × their reading time (2.5 s + 0.06 s a letter, 3–9 s). The townsfolk with a trade greet the hero once a visit, only on coming within 3 m (`Settlement.GREET_REACH`; trading works from their 4.5–5 m reach).
- Title screen: Continue, New game (class, name, start land, seed), Load game, Options, Quit; made for the keyboard.
- Minimap (top right: roads, lakes, the sea, settlement, shrines, crossings, enemies, champion;
  off the map, an arrow at its rim points to the zone's town) and a world map (M) of the zones
  visited and seen.

## 7. Death and Checkpoints

On death the hero respawns at his checkpoint, the inn of the last town he came into, fully
healed, and loses 10% of the money and the XP toward the next level (never the level itself).
The death banner (who slew him, what he lost) shows on the spot; he lies there 9 s, then wakes
at the checkpoint, quietly. Coming into a town makes its inn the checkpoint by itself. Road shrines
are none: resting by one restores him like a camp fire.

## 8. Save System

An autosave per hero, any number of them, several of a class too (`user://save/<id>.json`: the class for
its first hero, then `priest-2`, `priest-3`…); a new game never replaces one. The hero has a name, given
on the new-game page (a made-up one filled in: type over it, Left/Right another), shown in the
HUD's hero frame and over the paper doll. The title's Continue picks up the hero played last;
Load game lists every hero (the list scrolls); Delete there takes one away, asking first. The one save of 0.20 and before (`hero.json`) moves to its class's
file. Events save at once (level-up, death, checkpoint, opened chests, quest steps, trades), the
position at most every 30 s while he moves, and everything on quit. Format: see [tech-stack.md](tech-stack.md).

## 9. Art and Audio

- **Look:** stylized fantasy, hand-painted textures, readable silhouettes, WoW Classic as the
  mood reference. All 3D models and textures are generated (see
  [asset-pipeline.md](asset-pipeline.md)); nothing third-party.
- **Lighting:** sun with shadows, sky; fog only with the weather and in the misty lands. **Day and night** (`world/day_night.gd`):
  a day lasts 40 minutes; the sun arcs east to west, sunrise and sunset tint sky and light
  orange, at night a bluish moon lights the world at a third of the strength (nights stay
  playable). The zone type sets the daytime colors. The menu switches it off (fixed morning).
- **Audio:** our own: sound effects synthesized (`tools/audio/makeaudio.py`), music generated or
  synthesized from written tunes. Each land has its own music, in its towns and in battle too (see
  [asset-pipeline.md](asset-pipeline.md), 6.8).

## 10. Later

- Making the Druid playable from the start.
- Something new to learn at higher levels, factions, allies who fight along, trainers, mounts for long distances (IDEA).
- Female heroes.
- Gamepad (IDEA).

## 11. Open Questions

- Long-term goals beyond exploring: TODO
