# Game Mechanics

> Part of the [Oldworld3 design docs](game-design.md). Starting values, to be tuned by
> playtesting. Based on Oldworld2's `mechanics.md`, converted from turns to real time.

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

## 2. Turns Become Seconds

| Oldworld2 (turn-based) | Oldworld3 (real time) |
|---|---|
| One action per turn | **Global cooldown (GCD)** of 1.5 s after most abilities |
| Fallback attack (Punch, Fire Bolt…) | **Auto-attack** on a swing timer (melee) or a free filler spell (casters, later) |
| Priority +1/+2 | Gone. Instant abilities simply happen at once |
| "N rounds" | N × 3 s (1 round ≈ 3 s) |
| Once per battle | Cooldown (usually 30 s – 2 min) |
| First round only | Only while the target is not in combat yet |
| Stat stage ±1 | Timed buff/debuff ±25% (stacks to ±3 stages, no further) |
| Wait | Gone |
| Grace period between battles | Gone |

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

- Oldworld2's **Speed** stat is dropped: turn order doesn't exist anymore. Attack speed comes
  from the weapon, movement speed is the same for everyone (enemies have their own).
- **Health scale:** real-time fights last longer than two or three turns, so all health values
  (hero and enemies) are **4× Oldworld2's**. A level-1 Warrior has 480 HP.
- Growth per level (from Oldworld2): HP × (1 + 0.09 × (Level − 1)), other stats
  × (1 + 0.1 × (Level − 1)).

## 4. Damage

Oldworld2's formula at level 1, per hit, growing with the attacker's level like health:

```
Base   = ((2.4 × Power × Atk / Def) / 50 + 2) × (1 + 0.09 × (Level − 1))
Damage = max(1, floor(3 × Base × Affinity × Element × Crit × Random × Other))
```

- The level growth matches HP's, so a hit takes the same share of a same-level target's
  health at every level (Oldworld2's factor 2 × Level / 5 + 2 didn't scale the flat + 2, and
  enemies hit a level-12 hero a third less, relative to its health, than a level-1 one).
- Atk/Def: Attack vs. Defense for physical hits, Magic vs. Resistance for magical ones.
- Affinity 1.5 if the ability's element is one of the attacker's affinities.
- **Weapon (the hero's physical hits):** Other includes 1.2 × weapon Damage / 8 (Rules
  WEAPON_PAR, WEAPON_BASE); hits don't grow with the hero's level, the weapon brings the growth
  (a weapon's Damage: 8 grown 10% per item level, × rarity, two-handers × 1.3). Melee weapons
  (off-hand daggers too) have half that Damage since 0.40 (Rules.MELEE_DAMAGE), ranged weapons
  (bows) since 0.54 (Rules.RANGED_DAMAGE); older saves' weapons are halved on loading (save
  versions 2 and 3); fists count as Damage 2. Enemies: 1. Spells don't
  use it.
- Element: the chart from Oldworld2 (8 elements; heroes are always Physical-typed and take
  neutral damage), but fire burns Nature ×2, Nature does ×1 against Fire (Oldworld2 had
  Fire ×0.5 against Nature and Nature ×2 against Fire) and ×2 against Water;
  and every effective element is ×1.25, every resisted one ×0.75 (Oldworld2: ×2 and ×0.5;
  Nature against Air stays ×0). Random 0.85–1.0. Other: buffs, debuffs, Enrage, gear.
- **Enemy rank** (Rules.TIER_DAMAGE, in Other): trash ×0.8, elite ×1.4, champion ×1.54,
  dungeon boss ×1.68 (elites, champions and bosses each +40% since 0.50). Health: elites ×1.4,
  champions ×3.5, dungeon bosses ×6.5 the kind's own. Spells know no rank (`roll_spell`), except the
  necromancers' (enemy_data "spell_k" 1.25, times the rank's factor). Necromancer dungeon bosses
  deal double damage on top ("boss_damage").
- **No random misses**, as in Oldworld2: hits always land unless a visible mechanic says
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
| Energy 0–100 | Rogue (later) | Refills 10 per 2 s |
| Mana | Casters (later) | Abilities cost ~5–10% of max mana; regenerates 2%/s after 5 s without casting |

## 6. Status Effects

From Oldworld2, with rounds replaced by ticks every 3 s. The heroes' damage and healing over
time stay **fractions of the target's max HP**, so they matter at every level. Monsters' damage
over time on the hero (poison, bleeding, burning, disease, Life Drain) is a set amount per tick
instead (0.38), rolled once when it lands from the monster's Attack against the hero's Defense
(burning and Life Drain: Magic against Resistance), about two thirds of its swing
(`Enemy.DOT_POWER`): a share of his health hit a plated warrior as hard as a mage.

| Effect | Real-time version |
|--------|-------------------|
| Bleed, Poison, Burn, other DoTs | 1/32 of max HP per 3 s tick (half the old per-round value, since fights have more ticks) |
| Drain (Warlock) | 1/16 per tick, heals the caster as much |
| Regen | Heals 1/32 of max HP per tick |
| Stun | Can't act or move |
| Freeze | Like Stun, broken by damage |
| Slow | Movement −50% (new in real time, e.g. Hamstring, Frost) |
| Root | Can't move, can act (new) |
| Dazed | The hero hit from behind by an enemy (direct hits): 30% chance of half speed for 4 s; 10% less of that chance for each level the enemy is below the hero (none 10 levels below) |
| Interrupt | Stone Shock (4 s) and Counterspell (8 s): break off the spell being cast and lock its school (element) for that long, no effect on one not casting; other schools go on (`Enemy.interrupt`). There is no full silence |
| Smoke | Bandit Smoke Screen: a cloud on the ground; attacks from inside it miss 50%. Step out of it |
| Shield | Absorbs damage up to a value, then breaks |

- The same effect doesn't stack; reapplying it refreshes the duration. Different effects stack.
- No damage over time deals more than 1/16 of max HP per tick.
- **Diminishing returns on dungeon bosses and kings** (since 0.59.1, as in WoW TBC;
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
- **Threat:** v1 is single-player with one hero, so every enemy simply attacks the hero.
- **Leash:** an enemy that is dragged more than 40 m from its spawn point and hasn't taken
  damage for 6 s runs back, heals to full and resets. It ignores the hero on the way back. While
  the hero keeps hurting it, it keeps following, however far (a hunter can kite it).
- **Movement speed:** slow 4 m/s, normal 6 m/s, fast 7.5 m/s (wolves can catch a running hero;
  slow enemies can always be walked away from). The hero runs at 7 m/s.
- **Never stuck in a prop:** an enemy that rode up onto a crate's edge and is set back down onto
  the ground inside it, or that is on its way (chasing, going home) and makes no headway for
  2.5 s while inside a prop (a crate, a tent), steps out to the nearest free spot within 3 m
  (`Enemy._free_spot`; in dungeons the route grid's, dungeons.md).

## 8. Death

- At 0 HP the hero dies: respawn at the last checkpoint with full health, lose 10% of the money
  and the XP toward the next level.
- Enemies that were fighting the hero leash back and reset.

## 9. Regeneration and Resting

- Out of combat, after 5 s: health regenerates 2% of max HP per second (Warriors 4%, from
  Oldworld2's double regeneration). None in combat, for the hero or the monsters: the hero is
  in combat as long as a monster is after him (however long since the last blow), a monster
  while it chases. Abilities, potions, Demon Armor and the like still heal.
- **Camp:** press C while standing still out of combat: a fire is lit and health regenerates
  10% per second until the hero moves (from Oldworld2). One fire a minute (60 s cooldown from
  lighting it, shown by the camp button in the bottom left corner with its clock). A hit on a
  hero sitting by the fire is always a critical hit, and it gets him up.
- Food (later, with items): heals over 20 s while sitting.

## 10. XP and Levels

Oldworld2's curve, unchanged:

```
KillsNeeded(L) = round(2 + 2 × log2(L))       # same-level trash kills from L to L+1
EnemyXP        = 10 × EnemyLevel × TierMod × LevelMod
(every gain, kills and quests, then × 0.28: Rules.XP_RATE; 0.5 from 0.17 to 0.62, 0.4 in 0.63 and 0.64)
XPToNext(L)    = KillsNeeded(L) × 10 × L
LevelMod       = clamp(1 + 0.1 × (EnemyLevel − PlayerLevel), 0.1, 1.5)
TierMod        = trash 1, elite 2, champion 3, boss 5
```

- Levels are uncapped in the long run; v1 ends at level 10.
- Real-time fights with packs are faster to chain than turn-based fights, so the curve may need
  more kills per level. TODO: check by playtesting (target: level 10 after about 1.5 hours).
