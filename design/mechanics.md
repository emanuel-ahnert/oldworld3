# Game Mechanics

> Part of the [Oldworld3 design docs](game-design.md). The formulas are in
> `game/scripts/combat/rules.gd` and `combatant.gd`.

## 1. Combat Overview

- Combat happens in the world, in real time. There is no battle screen.
- **Several enemies can fight the hero at once.** Pulling a whole pack is the main risk, as in
  WoW Classic. Enemies in a group help each other (see [Aggro](#7-aggro-and-leash)).
- The hero has a **target**. Abilities and auto-attack act on the target unless they say
  otherwise (self, area around the hero).
- **Facing and range:** melee needs the target within 2.5 m (plus the target's radius) and in
  front of the hero (within ±60°). Ranged and spells need line of sight.
- The hero is **in combat** while any enemy is fighting them and for 5 s after the last hit.
  Some things only work out of combat (resting, eating, Charge).

## 2. Timing

- **Global cooldown (GCD):** 1.5 s after most abilities.
- **Auto-attack** on a swing timer (melee), or a free filler spell (casters).
- Strong abilities have a cooldown of their own, usually 10 s to 2 min.
- Damage and healing over time tick every 3 s.
- Buffs and debuffs run for a set time. One that raises or lowers a stat does so by 25% as a rule.

## 3. Stats

| Stat | Effect |
|------|--------|
| Health (HP) | 0 = dead |
| Resource | Rage (Warrior), Energy (Rogue), Mana (casters). See [Resources](#5-resources) |
| Attack | Physical damage |
| Magic | Spell damage and healing |
| Defense | Reduces physical damage |
| Resistance | Reduces magical damage |
| Crit chance | 5% base; a crit deals 1.5× (abilities) or 2× (auto-attacks) |

- Attack speed comes from the weapon; movement speed is the same for every hero (enemies have their own).
- A level-1 Warrior has 480 HP. Growth per level: HP × (1 + 0.09 × (Level − 1)), other stats
  × (1 + 0.1 × (Level − 1)).

## 4. Damage

Per hit, growing with the attacker's level like health:

```
Base   = ((2.4 × Power × Atk / Def) / 50 + 2) × (1 + 0.09 × (Level − 1))
Damage = max(1, floor(3 × Base × Affinity × Element × Crit × Random × Other))
```

- The level growth matches HP's, so a hit takes the same share of a same-level target's
  health at every level.
- Atk/Def: Attack vs. Defense for physical hits, Magic vs. Resistance for magical ones.
- Affinity 1.5 if the ability's element is one of the attacker's affinities.
- **Weapon (the hero's physical hits):** Other includes 1.2 × weapon Damage / 8 (Rules
  WEAPON_PAR, WEAPON_BASE); hits don't grow with the hero's level, the weapon brings the growth
  (a weapon's Damage: 8 grown 10% per item level, × rarity, two-handers × 1.3). Melee weapons
  (off-hand ones too, Rules.MELEE_DAMAGE) and bows (Rules.RANGED_DAMAGE) have half that Damage; fists count as Damage 2. Enemies: 1. Spells don't
  use it.
- Element: a chart of attack elements against the defender's types (`Rules`; heroes are always
  Physical-typed and take neutral damage). An effective element does ×1.25 (Fire against Nature,
  Nature against Water), a resisted one ×0.75; Nature does nothing against Air. Random 0.85–1.0. Other: buffs, debuffs, Enrage, gear.
- **Enemy rank** (Rules.TIER_DAMAGE, in Other): trash ×0.8, elite ×1.4, champion ×1.54,
  dungeon boss ×1.68. Health: elites ×1.4,
  champions ×3.5, dungeon bosses ×6.5 the kind's own. Spells know no rank (`roll_spell`), except the
  necromancers' (enemy_data "spell_k" 1.25, times the rank's factor). Necromancer dungeon bosses
  deal double damage on top ("boss_damage").
- **No random misses:** hits always land unless a visible mechanic says
  otherwise (Flying dodges 50% of melee; Smoke; evade abilities).
- **Glancing and crushing blows** (classic WoW, 5 weapon skill a level; `Combatant`), so
  farming far stronger monsters doesn't pay. lv = the monster's level − the hero's:
  - the hero's white melee swings on a monster of his level or above **glance**: chance
    10% + 10% × lv (40% three up, at most 60%), for 5% + 10% × lv less (35% three up, at most
    60%), never a crit; "Glancing" over the monster.
  - monsters' white swings on the hero **crush** for 1.5×: chance 10% × lv − 15% (5% two up,
    15% three up, 25% four up, at most 60%); "Crushing" over the hero. Abilities and spells
    never glance or crush.
- **Auto-attack power** = weapon speed × 12 (a 2.6 s two-hander hits with power 31, a 1.8 s
  one-hander with 22), so damage per second doesn't depend on the weapon's speed.
- **Target fight length:** a same-level trash enemy takes a Warrior about 15 s; an elite about
  30 s. A same-level pack of three trash enemies is dangerous but winnable with full health.

## 5. Resources

| Resource | Classes | Rules |
|----------|---------|-------|
| **Rage** 0–100 | Warrior | Starts at 0. Dealing damage gives rage (auto-attack hit: 8, crit: 16, 32 with Rampage); taking damage gives 1 per 2% of max HP lost. Decays by 2/s out of combat |
| Energy 0–100 | Rogue | Refills 5 per second |
| Mana | All others | Most abilities cost ~5–10% of max mana (300, it doesn't grow with level); regenerates 2%/s after 5 s without casting |

## 6. Status Effects

Damage and healing over time tick every 3 s. Most of the heroes' are **fractions of the target's
max HP**, so they matter at every level; some (Rupture, Venom Arrow, Flame Shock) are a set amount
rolled like a hit. Monsters' damage
over time on the hero (poison, bleeding, burning, disease, Life Drain) is a set amount per tick
instead (0.38), rolled once when it lands from the monster's Attack against the hero's Defense
(burning and Life Drain: Magic against Resistance), about two thirds of its swing
(`Enemy.DOT_POWER`): a share of his health hit a plated warrior as hard as a mage.

| Effect | What it does |
|--------|-------------------|
| Bleed, Poison, Burn, other DoTs | Damage every 3 s: 4–5% of max HP a tick, or the rolled amount |
| Drain (Warlock) | The same, and heals the caster as much |
| Regen | Heals a share of max HP every 3 s |
| Stun | Can't act or move |
| Freeze | Like Stun, broken by damage |
| Slow | Movement slower, by 30–70% (Hamstring, frost spells) |
| Root | Can't move, can act |
| Dazed | The hero hit from behind by an enemy's melee attack (no spell, arrow or shot): 30% chance of half speed for 4 s; 10% less of that chance for each level the enemy is below the hero (none 10 levels below) |
| Interrupt | Stone Shock (4 s) and Counterspell (8 s): break off the spell being cast and lock its school (element) for that long, no effect on one not casting; other schools go on (`Enemy.interrupt`). There is no full silence |
| Smoke | Bandit Smoke Screen: a cloud on the ground; attacks from inside it miss 50%. Step out of it. (The rogue's own keeps shots and spells from crossing its edge) |
| Shield | Absorbs damage up to a value, then breaks |

- The same effect doesn't stack; reapplying it refreshes the duration. Different effects stack.
- **Diminishing returns on dungeon bosses and kings** (as in WoW TBC;
  `Combatant.diminish`, `diminishing` set for rank "boss"): crowd control lasts at most 10 s on
  them, and within a category each new effect lasts 100%, then 50%, then 25% of that, then not
  at all ("Immune") until 15 s after the last one ended. Categories: stuns (Mind Blast, Charge),
  roots (Frost Nova, Grasping Roots, Bear Trap), roots from a proc (Frostbite, Raptor Strike),
  incapacitates (Polymorph, Sap, Gouge), Fear, slows (all; the same
  slow renewed while it runs, Mind Flay's every tick, keeps its share). Other monsters: none.
  Test: `--dungeon --dr-test`.

### Enemy spells: mana and cast times

- Casters (kinds that shoot bolts, and those with a spell in `Enemy.SPELLS`) have mana, shown as a
  blue bar under the nameplate's health. Every spell costs 20; the pool holds 5 spells for a normal
  or elite enemy, 10 for a champion, 15 for a boss. It doesn't come back in a fight, only at home
  or when the enemy rises again. Out of mana a bolt caster comes into melee.
- A spell is cast over 1 to 2 s, standing, with its name on the cast bar under the mana bar. Bolts
  take 0.6 of the swing (1.5 s at most) and come as often as before. A stun, fear, Stone Shock or
  Polymorph breaks a cast off ("Interrupted", no mana spent; the spell is tried again after 3 s).
- Bites, blows, roars, breaths and the cobra's spit are no spells: free and at once.
- Test: `--cast-test cultist,cultist:champion,cultist:boss --cast-log` (`--cast-break`).

## 7. Aggro and Leash

| Behavior | Aggro radius | Notes |
|----------|-------------:|-------|
| Defensive | — | Never starts a fight; fights back when attacked |
| Passive | 6 m | Only notices the hero up close |
| Normal | 12 m | |
| Aggressive | 20 m | Spots the hero from afar |

- Radii shrink by 5% per level the hero is above the enemy, down to half (and never under
  4 m): a normal enemy's 12 m is 9.6 m at 4 levels up, 6 m from 10 up. They grow by 1 m per
  level the hero is below it.
- **Social pull:** when an enemy enters combat, members of its group within 10 m join (only the one pulled calls; no chain).
- **Threat:** there is no threat table: every enemy goes for the hero. Struck by a gate guard or one of
  the warlock's imps it may turn on that one, and near a totem on the totem.
- **Leash:** an enemy that is dragged more than 40 m from its spawn point and hasn't taken
  damage for 6 s runs back, heals to full and resets. It ignores the hero on the way back. While
  the hero keeps hurting it, it keeps following, however far (a hunter can kite it).
- **Movement speed:** slow 4 m/s, normal 6 m/s, fast 7.5 m/s (wolves can catch a running hero;
  slow enemies can always be walked away from). The hero runs at 7 m/s.
- **Never held by what he touches:** all walking bodies keep 1 cm (`World.BODY_MARGIN`) off what they touch.
  The engine's 1 mm is as fine as a coordinate gets 9 km out: rounded into a boulder, the hero was refused
  every move, away from it too (test: `--rock-test`).
- **Never stuck in a prop:** an enemy that rode up onto a crate's edge and is set back down onto
  the ground inside it, or that is on its way (chasing, going home) and makes no headway for
  2.5 s while inside a prop (a crate, a tent), steps out to the nearest free spot within 3 m
  (`Enemy._free_spot`; in dungeons the route grid's, dungeons.md).

## 8. Death

- At 0 HP the hero dies: respawn at the last checkpoint with full health, lose 10% of the money
  and the XP toward the next level.
- Enemies that were fighting the hero leash back and reset.

## 9. Regeneration and Resting

- Out of combat, after 5 s: health regenerates 2% of max HP per second (Warriors 4%). None in combat, for the hero or the monsters: the hero is
  in combat as long as a monster is after him (however long since the last blow), a monster
  while it chases. Abilities, potions, Demon Armor and the like still heal.
- **Camp:** press C while standing still out of combat: a fire is lit and health regenerates
  10% per second until the hero moves. One fire a minute (60 s cooldown from
  lighting it, shown by the camp button in the bottom left corner with its clock). A hit on a
  hero sitting by the fire is always a critical hit, and it gets him up.

## 10. XP and Levels

```
KillsNeeded(L) = round(2 + 2 × log2(L))       # same-level trash kills from L to L+1
EnemyXP        = 10 × EnemyLevel × TierMod × LevelMod
(every gain, kills and quests, then × 0.28: Rules.XP_RATE; past hero level 8 × 0.7 more: XP_LATE)
XPToNext(L)    = KillsNeeded(L) × 10 × L
LevelMod       = 1 + 0.1 a level the enemy is above the hero (at most 1.5); 1 down to 5 below,
                 then 0.8, 0.6, 0.4, 0.2, 0.1 at 6 to 10 below, 0.05 beyond
TierMod        = trash 1, elite 2, champion 3, boss 5
```

- Levels are uncapped.
- Zones the hero has outgrown give next to nothing (quests.md).
