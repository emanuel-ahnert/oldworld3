# Classes and Abilities

> Part of the [Oldworld3 design docs](game-design.md). The abilities are in
> `game/scripts/player/player.gd` (`ABILITIES_<CLASS>`); the tooltips in `player/ability_text.gd` are kept by
> hand: change a number in both, and here.

## 1. Classes

Nine classes: Warrior, Rogue, Hunter, Mage, Warlock, Priest, Paladin, Shaman, Druid. A new game can start
with all but the Druid (`PLAYABLE` in title.gd), whose abilities end at level 6 so far.

- Heroes are Physical-typed; class elements are affinities (1.5× on matching abilities).
- A class sets its resource (rage, energy or mana), armor type, weapons and ability pool.

## 2. Warrior

High health, Attack and Defense, Physical affinity, plate armor, swords, axes, maces
and shields, or two weapons (an off-hand weapon in the off hand). Resource: **rage**. Double
out-of-combat health regeneration.

### 2.1 Base Stats (level 1)

| HP | Attack | Magic | Defense | Resistance |
|---:|-------:|------:|--------:|-----------:|
| 480 | 14 | 4 | 12 | 8 |

Growth per level: [mechanics.md](mechanics.md#3-stats).

### 2.2 Abilities

| Level | Ability | What it does | Cost | Cooldown |
|---:|---|---|---|---|
| 1 | **Auto-attack** | Swing timer from the weapon (2H 2.6 s, 1H 1.8 s); hits give rage | — | — |
| 1 | **Heavy Strike** | Instant strong hit, power 50 | 15 rage | GCD |
| 1 | **Battle Horn** | 20 rage at once, and for 5 s enemies notice him from 50% further off; usable out of combat and off the global cooldown, so a fight can open with a Heavy Strike | 0, gives 20 rage | 30 s |
| 2 | **Overwhelm** | Usable for 5 s after the target dodges; power 100, can't be dodged, always a critical hit | 5 rage | GCD |
| 2 | **Rend** | Bleed: 5% of max HP every 3 s for 30 s | 10 rage | GCD |
| 2 | **Charge** | Rush to the target from 8–25 m, stun 1.5 s, +15 rage; out of combat only | 0, gives 15 rage | 15 s |
| 3 | **Enrage** (perk: always on) | Taking a crit (or 30% on any hit) gives +25% damage for 12 s | — | — |
| 4 | **Superior Specimen** (perk) | 20% faster movement; sprinting drains stamina at 20% of the normal rate | — | — |
| 4 | **Juggernaut** (passive) | Charge has no cooldown and works in combat (no rage from it there); 1 rage per second while fighting; every kill gives 15 rage | — | — |
| 5 | **Deep Wounds** (perk) | Your crits bleed another 30% of their damage over 9 s (3 ticks, every 3 s); every crit adds its own stack with its own clock, the earlier ones not refreshed, so no damage is lost | — | — |
| 5 | **Victory Rush** | Usable after a kill (until used): an instant blow, power 50, restoring 5% of max HP | 0 | GCD |
| 4 | **Thunder Clap** | Area: power 25 to all enemies within 8 m, slows their attacks by 20% for 10 s. Answer to packs | 20 rage | 6 s |
| 6 | **Hamstring** | Melee: the target moves 60% slower for 15 s | 10 rage | GCD |
| 8 | **Second Wind** (perk: always on) | 30% chance when hit (always on a crit taken): heals 3% of max HP every 3 s for 9 s; refreshes, doesn't stack; 5 rage a second while stunned, rooted or slowed | — | — |
| 9 | **Master of Arms** (passive) | +15% crit chance, +2% more per level the enemy is below you; 10% of auto-attacks bring an extra attack 0.3 s after ("Extra attack") | — | — |
| 12 | **Whirlwind** | Spin with the blade out: power 40 to every enemy within 4 m once a second, 10 rage a second until rage runs out or pressed again; every kill by it takes 5 s off its cooldown; moving allowed, can't be dazed meanwhile, no other abilities (but Battle Horn) and no auto-attack meanwhile. Not on the bar by default (abilities menu, N) | 10 rage per second | 1 min |
| 12 | **Sudden Death** (passive) | Any hit on a target already below 20% of its health (champions and bosses: 10%) kills it at once; against ordinary enemies 30% of hits also deal 30% of the target's max health on top, against elites, champions and bosses 10% deal 10% (melee hits and Whirlwind) | — | — |
| 16 | **Rampage** (passive) | 35% of attacks also strike the nearest other enemy within 6 m; every kill makes Charge ready again and strikes the nearest other enemy at once (an auto-attack's blow; a kill by it strikes on); critical strikes give twice the rage (32 instead of 16) | — | — |

- **Thunder Clap** is the answer to packs: with single-target blows alone they were too punishing.
- Ideas for later: Shield Slam, Armor Break, Finishing Blow (Execute), Berserk.

### 2.3 Rotation Sketch (for balance checks)

Open with Charge (15 rage, stun) → Heavy Strike → auto-attacks build rage → Heavy Strike
whenever there are 15 rage → Rend on long fights → Overwhelm when it lights up → Thunder Clap
against two or more enemies. Battle Horn before pulling.

### 2.4 Action Bar

- Abilities sit on three action bars of 6 slots each; a new ability goes into its own slot, or the first free one
  of the main bar, unless its table says it isn't put on the bar by itself.
- Three kinds, and the shaman's **totems** (4 slots of their own, one a school) (abilities menu, N): **actives** on the action bars, **passives** that
  work only in one of the 3 passive slots, and **perks** (`AbilityText.PERKS`): smaller passives
  gained at their level and kept for good, always on, no slot, so they aren't crowded out of the
  passive slots by the strong ones. Perks are listed after the passives.

## 3. Mage

Highest Magic, low health, Ice/Water/Fire/Arcane affinities, cloth.
Resource: **mana** (300, doesn't grow with level; regenerates 2% per second starting 5 s after
the last spell that cost mana). Spells with a cast time show a cast bar; moving or jumping
interrupts them. Magic damage uses Magic vs. Resistance and the element chart.

| HP | Attack | Magic | Defense | Resistance |
|---:|-------:|------:|--------:|-----------:|
| 340 | 4 | 16 | 7 | 12 |

| Level | Spell | What it does | Mana | Cooldown |
|---:|---|---|---:|---|
| 1 | Fire Bolt | Cast 1.6 s, power 40, Fire projectile (filler) | 0 | GCD |
| 1 | Ice Bolt | Cast 2.0 s, power 65, Ice; slows the target 40% for 6 s | 24 | GCD |
| 2 | Frost Ring | Instant, all enemies within 8 m: power 22 Ice, rooted 8 s | 30 | 20 s |
| 3 | Mana Shield | A switch, on until used again (off: free, at any time): 60% of the damage taken is absorbed for mana, 1 for every 10 absorbed, 1 for every 20 of periodic damage (damage over time, ground effects such as Death and Decay, a ring of fire, a breath, a sandstorm: `Combatant.take_periodic`); ends when the mana is gone; a blue bubble round the mage, dimmer as the mana runs down, bursting when the mana is gone | 30 | - |
| 4 | Ignite | Instant, Fire burn: 5% of max HP every 3 s for 24 s | 24 | GCD |
| 5 | Polymorph | Cast 1.5 s, 30 m: the target is a sheep for 50 s, healing 20% of its health a second; any damage turns it back; one sheep at a time | 30 | GCD |
| 6 | Blink | Teleport 15 m forward (stops at walls), breaks stuns, roots and slows; usable while stunned | 15 | 15 s |
| 8 | Blizzard | Channelled 6 s: snow and ice on an 8 m circle at the target, Ice damage (power 30) every second to each enemy in it and a 50% slow for 2 s; moving or a stun breaks it. Not on the bar by default (abilities menu, N) | 45 | — |
| 3 | Evocation | Channelled 8 s: 80% of the max mana back, 10% with each of its 8 ticks; moving or a stun breaks it | 0 | 60 s |
| 12 | Blastwave | Instant, all enemies within 7 m (in sight): power 63 Fire, and a 70% slow for 3 s | 35 | 12 s |
| 4 | Arcane Missiles | Channelled 5 s, 30 m: 5 Arcane missiles, one a second, power 55 each; costs 40% of the max mana; moving, a stun or losing the target breaks it. Not on the bar by default | 40% | GCD |
| 14 | Arcane Power | Instant, self: all damage dealt +30% for 20 s, with lightning crackling round the mage (`SpellFx.ArcanePower`) | 0 | 60 s |
| 18 | Counterspell | Instant, off the global cooldown, 30 m: breaks off the spell the target is casting and locks its school for 8 s (`Enemy.interrupt`); refused (nothing spent) on a target that isn't casting; ends the mage's own cast; a blue circle closing on the target and bursting like glass (`SpellFx.Counterspell`) | 15 | 15 s |
| 7 | Town Teleport | Cast 10 s, self, only out of combat (being attacked breaks the cast): a column of arcane light, and the mage comes out of another at his checkpoint (the inn of the last town he came into), out of a dungeon too | 0 | — |
| 10 | Fireball | Cast 2.0 s, power 80, a big Fire projectile; ignites the target (Ignite's burn, 24 s). Not on the bar by default (abilities menu, N) | 25 | GCD |

Passives: **Frostbite** (6): an Ice spell's slow (Ice Bolt, Blizzard) roots the target for 3 s
too, 30% of the time. **Firestarter** (12): every enemy a fire spell hits burns (Ignite's burn); every kill
takes 5 s off Blastwave's remaining cooldown.
**Arcane Domination** (14): all damage dealt +10% (`Combatant.damage_bonus`),
and every killing blow lengthens Arcane Power by 5 s; in a fight, also a 10% chance
(while Arcane Power is on 40% for each enemy in range, rolled separately) every second of a bolt of arcane lightning from the mage (Arcane Power's violet and white, not
from the sky: `SpellFx.arcane_strike`) into a random enemy fighting him within 15 m, in sight and
not a sheep: power 30 Arcane, no mana, no global cooldown.

Perks (always on, `AbilityText.PERKS`): **Master of the Arcane** (2): 50% more max mana; all damage dealt +15% (times Arcane Domination's); every killing blow gives back 10% of the mana and
resets Blink's cooldown. **Clearcasting** (4): any spell has a 10% chance to make the next one
free (a 15 s buff); rolled when a spell is paid for, so a channel (Blizzard, Arcane Missiles)
rolls as it begins and never on its ticks. **Improved Blink** (8): a hit taken has a 20%
chance to make Blink ready again; out of combat Blink has no cooldown (only the global one), and
the global cooldown after Blink is 0.5 s instead of 1.5 s.
Arcane is one of the mage's affinities (×1.5), and neutral on the element chart.

Ideas for later: Arcane Explosion, Frostfire Bolt, Ice Block, Time Warp, Meteor.

## 4. Rogue

High crit chance (12%), daggers in both hands (swing 1.8 s),
leather, Physical/Dark affinities. Resource: **energy** (0–100, +5 per second).

| HP | Attack | Defense | Resistance |
|---:|-------:|--------:|-----------:|
| 380 | 14 | 9 | 8 |

| Level | Ability | What it does | Energy | Cooldown |
|---:|---|---|---:|---|
| 1 | Quick Stab | Power 45, +25% crit chance | 40 | GCD |
| 1 | Stealth | Out of combat: enemies don't notice him, 70% speed; the first hit out of stealth always crits and deals +50%; any action or damage breaks it | 0 | 6 s |
| 2 | Eviscerate | Finisher: spends all combo points, power 27 for each | 15 | GCD |
| 3 | Poisoned Blade | Power 20, then poison (power 120 over 15 s) and half speed for as long | 30 | GCD |
| 4 | Knife Throw | Ranged 5–25 m, power 45 | 30 | 4 s |
| 5 | Ambush | Only in stealth: power 150, always crits, can't be dodged | 50 | GCD |
| 5 | Gouge | Takes the target out for 6 s (any damage wakes it) | 15 | 10 s |
| 5 | Vanish | In combat, even stunned: clears every debuff, the enemies lose the rogue and go back, the fight ends, into stealth | 20 | 60 s |
| 6 | Evasion | For 15 s he dodges 70% of all melee attacks | 0 | 30 s |
| 7 | Smoke Screen | A cloud round him for 8 s: no shot or spell crosses its edge | 20 | 20 s |
| 8 | Gut Slash | Takes Quick Stab's place: power 60 | 30 | GCD |
| 8 | Sap | Only in stealth, and he stays hidden: the target is out for 25 s (any damage wakes it) | 40 | GCD |
| 10 | Cheap Shot | Power 10, stuns 3 s | 25 | 20 s |
| 10 | Rupture | Finisher: a bleed over 15 s (below) | 15 | GCD |

The strikes that aren't finishers give a combo point each.

**Rupture** (level 10, 15 energy): a finisher like Eviscerate, spending all combo points: it
rolls Eviscerate's hit for those points and bleeds the target for twice that over 15 s
(5 ticks, `Combatant.add_dot_amount`).

An ability pressed in stealth starts the auto-attack only when it goes off: started on the press
a step out of reach, the first white swing broke the stealth before the Ambush could land.

Perks (always on, `AbilityText.PERKS`): **Improved Sprint** (2), **Poison Resistance** (3),
**Slow Fall** (6: no falling damage up to 18 m instead of 6, half of it beyond).

Passives (the levels and texts in `AbilityText.PASSIVES`): **Master of Subtlety** (6; each killing blow takes 10 s off Vanish's cooldown; Sap costs no energy), **Combat Specialization** (2), **Prey on the Weak**, and:
- **Cheat Death** (10): once every 2 minutes, a lethal hit leaves 10% health instead and
  clears every debuff; then every direct hit is dodged for 3 s (the `cheat_death` aura).
- **Killing Spree** (12): a kill fills the energy, gives back 5% of health and gives +50% speed and +30% damage for 5 s.
- **Blade Flurry** (14): a melee hit has a 50% chance to strike the nearest other enemy within
  6 m too (its own roll; never a sapped, gouged or polymorphed one).

## 5. Priest, Paladin, Warlock, Hunter, Shaman, Druid

All of them use mana (300).

| Class | Weapon | Abilities (level) |
|---|---|---|
| Priest | mace | Smite (Holy light striking the target at once, free filler), Mend (cast 2 s, heal of 95 health at 13 Magic, grown with Magic), Holy Burst (2, Holy area), Ward of Light (3, 30 s cooldown, absorbs 95 damage at 13 Magic, grown with Magic), Ward of Darkness (12, only in Shadow Form, 60 mana, not halved by it, one cooldown with Ward of Light: absorbs as much, deals all it absorbs back as Dark damage, damage over time too, more with Mind Rot; 10% less damage taken while it holds; ends with Shadow Form; Suffering's darkness round him, a little larger), Renewal (4, heals 15 every 3 s for 24 s at 13 Magic, grown with Magic), Mind Pain (1, Dark damage over time, power 43 a tick, damage ×1.3), Mind Blast (2, cast 1.5 s, power 135 Dark ×0.975, stuns 2 s, 15 s cooldown: no missile), Mind Flay (6, channelled 6 s like Drain Life without the healing: power 47 Dark a second ×0.975, the target 70% slower; one blue ray), Suffering (10: instant, 30 m, power 100 Dark, double below 30% health, 15 mana, 20 s cooldown, ready again with every kill; no missile: purple darkness closes over the target for a second), Shadow Form (6, a stance until pressed again, 30 mana: +10% Dark damage, 15% less damage taken, 25% of the Dark damage dealt heals him, shadow spells at half the mana and +25% crit chance, no element resisting its Dark and no Resistance above an ordinary monster's (8 at level 1) counting against it, a Holy spell, heal or ward cast in it ends it (not in the tooltip); saved with the game: loading, he is in it again, entering it ends his Ward of Light and Renewal; black all over in dark smoke and dark flames); perk Calm Mind (2, out of combat mana regenerates 100% faster), Levitate (4, out of combat only: 30% faster; sprinting he floats upright a little over the ground, as the warlock's wings bear him, using no stamina; a hit drops him; floating, never in the combat stance), Spirit Tap (8: a kill worth XP gives 3% of max mana at once and 10% over 10 s); passives Reflective Shield (4: Ward of Light deals 25% of the damage it absorbs back to the attacker), Mass Psychosis (10: every kill makes Mind Control ready again, an enemy dying under Dark Command that one; Mind Control instant; Mind Blast also hits all within 5 m of its target), Mind Rot (12: Mind Blast, Suffering, every hit of Mind Flay and every cast of Mind Pain add a stack, up to 99, for 15 s: each +3% Dark damage taken, Mind Pain's ticks included), Dark Command (20: instant, 10 s cooldown, an enemy within 30 m attacks a random one within 10 m of it, hostile or mind controlled, for up to 20 s; asked every second it breaks free with 0% before 5 s, 10% to 8 s, 20% to 12 s, 30% to 15 s, 50% after; what it kills is his kill; bosses are immune: `Enemy.dark_command`), Dark Domain (14: in Shadow Form every enemy within 15 m that is in combat with him gets Mind Pain, once each time it comes in or joins the fight, none pulled by it; Mind Pain running out on an enemy still fighting him comes back on it; every kill makes Mind Blast ready again), Inner Fire (6: entering combat, +10% damage dealt (all of it) and 10% less damage taken for the next 20 hits taken or till the fight ends, holy flames round him, black in Shadow Form; its icon counts the charges) |
| Paladin | sword or mace (one- or two-handed, no axes), shield | Righteous Strike (Physical melee, 15 mana), Holy Seal (every hit adds a Holy hit, 30 s), Seal of Wisdom (2, free, 30 s: 5% of max mana every 2 s and 6% with every melee hit; only one seal at a time, abilities marked `seal`; cast with the weapon brought up before the chest, the seal's light welling up round his body and thinning into its lasting glow, `SealClip` "vow", `SpellFx.SealCast`; while it lasts faint golden sparks or blue motes rise round him, `SpellFx.SealGlow`), Judgment Hammer (2, power 10 Holy damage plus half an auto-attack's Physical damage, stun 6 s, 15 m: always a thrown hammer of light, up close too, can't be dodged, `Projectile.hammer`, 10 mana, 25 s cooldown), Flash of Light (3, cast 1.5 s, heals 15%, 10 mana), Holy Strength (2, perk: 50% of Attack as Magic), Commanding Presence (6, passive slot: Righteous Strike 50% to bring a free one at another random fighting enemy within 4 m; every kill brings one for sure, kills by them too; whom any of them hits attacks 15% slower for 10 s), Judgment of Justice (8, passive slot: a kill, and 10% of the auto-attacks that hit, end Judgment Hammer's cooldown), Righteous Crusade (10, passive slot: 10% of the Holy damage dealt heals him, all of it: Judgment Hammer, Exorcism, Consecration, Holy Seal, Holy Shield, Retribution Aura; and it casts Absolution by itself, free, at the weakest fighting enemy below 20% health within 10 m, every 10 s at most, ready again with every kill, his own Absolution's cooldown left alone), Envoy of Light (12, passive slot: Exorcism is instant, Seal of Wisdom gives 8% of max mana a melee hit instead of 6%), Pursuit of Justice (6, perk: 10% faster at all times, sprinting uses 30% less stamina), Holy Shield (3, 10 mana, no cooldown, 20 s, needs a shield: 20% of every melee blow blocked, power 10 Holy back at the attacker; the shield glows, `Player.holy_block`), Devotion Aura (4, 15% less damage taken), Retribution Aura (5, auto-attacks, Righteous Strike and Judgment Hammer deal another 10% of their Physical damage as Holy damage, a direct hit taken is answered with 20% of an auto-attack as Holy damage; all its damage to one enemy within a second in one floating number, "54 (3)", then counted anew); Vigor Aura (6, 30% faster on top of other bonuses, sprinting uses 70% less stamina); the active one surrounds his body as ghostly light that follows his limbs and trails behind him when he runs (`BodyAura`: Retribution a wobbling yellow-orange fire, Devotion calm silver-white, Vigor blue-green, mostly round his feet); the auras are free and last for good, through death and saves, one at a time (`aura`, `Player.AURAS`), Holy Light (6, cast 2.5 s, heals 30%, 30 mana), Exorcism (7, cast 2 s, 20 m, power 40 Holy at once, 40 mana, no cooldown), Absolution (10, at once, 10 m, only on a target below 20% health, power 200 Holy, 20 mana, 15 s cooldown; a survivor deals 20% less damage, attacks 20% slower and takes 20% more damage for 20 s; any killing blow of his makes it ready again; `SpellFx.Engulf`; what it kills gives up its soul, a pale blue see-through copy that rises from the body for about 2 s, not in the tooltip: `RisingSoul`), Consecration (12, 50 mana, 15 s cooldown: for 10 s the ground within 7 m of where he cast it deals power 10 Holy a second to every enemy on it and heals him and what fights under his control as much; peaceful beasts are spared; `Consecration`, on the terrain's own triangles; its light only moves upward: a sheet of it lifts off the whole figure with every tick), Divine Shield (8, free, 2 min cooldown, 8 s immune to all damage, stuns, roots, slows, knockbacks and debuffs (`Combatant.warded`), castable while stunned: it ends every hold and takes off every debuff already on him, `SpellFx.WardBubble.start_divine`), Holy Wrath (16, free, 2 min cooldown, 20 s: 20% more damage dealt, and every Righteous Strike that lands, Commanding Presence's free ones too, casts a free Exorcism at a random enemy within 5 m of him; every kill makes it last 5 s longer and takes 5 s off its cooldown; wings made of rays of light on his back, `LightWings`, he himself glowing golden; sprinting he flies over the ground as the warlock does, `Player._hovers`, for no stamina, and no fall hurts him) |
| Warlock | staff | Hex Bolt (Dark bolt, free filler), Siphon Life (drain over time, power 12 a tick, heals you), Drain Life (5, channelled 6 s: power 12 Dark a second, healing as much; he keeps turned to the target while it runs, feared or not), Wither (Dark damage over time; it and Siphon Life need no facing: cast on enemies behind, like every pure damage-over-time ability: Mind Pain, Ignite, Insect Swarm, Rend, Rupture), Shadow Bolt (8, cast 2 s, power 105, the target takes +20% damage for 12 s), Hellfire Rain (2, Fire area at the target), Curse of Weakness (3, target Attack −25%, 10 s cooldown), Dread (6, target attacks half as often), Curse of Exhaustion (10: the target 50% slower for 8 s, 10 s cooldown; one of his curses on a target at a time, a new one replacing the other, and Dark Ward's Curse of Weakness never replacing a Curse of Exhaustion); perks Fel Stamina (3, 20% more stamina, a full sprint 12 s; sprinting on past the stamina: 2% health for 5% stamina, not below 10% health), Demon Armor (4, 1% health every 3 s, in combat or out), Demonic Mastery (16, demon wings: 20% faster; sprinting, he flies and climbs slopes up to 60° instead of 45°); passives Plaguebringer (6: an enemy dying with Wither or Siphon Life on it passes each to up to 2 enemies within 10 m, full duration), Imp Swarm (12: imps in combat; a struck enemy may turn on its imp, a boss never: it goes for the warlock), Apocalypse (14: a fight starting brings Hellfire Rain down on the nearest enemy, free, its cooldown applying), Soulreaper (16: a kill gives 5% health and +15% damage for 10 s; Shadow Bolt brings Wither) |
| Hunter | bow (ranged slot), a melee weapon (one-handed, a greatsword, or dual wield with an off-hand weapon) | no automatic shot (every arrow is an ability, 5–30 m); a target in melee reach: the melee weapons drawn and the auto-attack on by itself, Steady Shot (instant arrow, power 50, 5–30 m, no mana), Venom Arrow (poison: power 60 of Nature damage over 15 s, rolled like a hit), Mark Prey (2, target Defense −25%), Raptor Strike (2, 15 mana, 6 s cooldown, F1: a main-hand blow, a swing ×1.2, +10% crit chance, crits ×1.3, the target rooted 2 s), Mongoose Bite (4, 20 mana, 10 s cooldown, F2: main and off hand strike at once, then melee swings 20% faster for 5 s; Bear Trap F3, Aimed Shot F4), Concussive Shots (perk, 2: every arrow slows its target by 60% for 4 s; more arrows add 4 s each to the time left, up to 12 s, the slow staying at 60%), Multishot (3, 3 charges, one back every 6 s: three arrows at once, power 40 each, at the target and the two enemies nearest it within 10 m), perk Thrill of the Hunt (5: a melee hit taken gives +40% movement speed for 15 s, sprinting at 20% of the stamina; every kill gives back 15% of max mana), Bear Trap (4, 30 s cooldown: a trap set at his feet, armed after 0.5 s, waiting 60 s, one at a time; the first enemy to step in is rooted 6 s and bleeds, two ticks of a Physical hit of power 60), Aimed Shot (6, cast 2 s, 12 s cooldown: power 100, twice Steady Shot), Aspect of the Cheetah (6, no mana, a toggle: until used again +40% movement speed and sprinting at 10% of the stamina, but every melee hit taken dazes him, half speed 4 s; a big cheetah face at the top of the screen while on), Tame Beast (6, cast 5 s: a wild wolf, boar, bear, spider, scorpion, scarab, snake, crab or gryphon of his level or below becomes his beast: an enemy under his control for good, following him everywhere (dungeons too; at heel, beside him on a side picked at random after each fight, at his pace, setting off 0.15–0.6 s after he does), attacking the enemies in his fight (his target first, else the one nearest him; once at one it stays on it when he targets another, unless that one is within its reach) at +5% damage, +50% attack speed and +50% movement speed, at his level with his gear's stats; one at a time, saved with the hero), Pet Attack (6, off the global cooldown: sends the beast at his target, in the fight or not, until it dies or gets out of reach), Call Beast, Dismiss Beast (cast 5 s), Revive Beast (cast 2 s, out of combat only, half health; out of combat the beast heals 10% of its max health a second) and Abandon Beast (6; the third action bar (Alt+1–4) Pet Attack, Call, Dismiss, Revive; Tame and Abandon only in the abilities book), Volley (6, channelled 12 s, 1 min cooldown: every second an arrow at the target and every enemy within 8 m of it, 40% of a bow swing each, Physical), First Aid (8, channelled 3 s: 10% of max health a second, 30% in all); level 10 passives, for the three passive slots: Beast Master (the beast takes 30% less damage; each of its hits has a 30% chance to enrage it for 12 s: ×2 damage and ×1.5 attack speed, multiplied on top of everything; while enraged the beast is red and 15% bigger, a grim black-and-red mask bursting up over its head as it flares), Master Marksman (bow shots and Mark Prey +8 m range and a 1 s global cooldown; arrows +20% crit chance, crits +30% damage; every killing blow makes Aimed Shot ready again), Survivalist (Bear Trap and First Aid 10 s cooldown, trap damage doubled, 1% of max health every 3 s, melee +30% damage and +20% crit chance; every killing blow makes Raptor Strike and Mongoose Bite ready again), Lone Wolf (with no beast out: +20% damage, +15% crit chance) |
| Shaman | mace and shield, or an axe or mace and a hand axe or cudgel in the off hand | Storm Bolt (Air bolt, free filler), Flame Shock (Fire + burn: power 28 over 15 s, about 5 a tick at level 4; the shocks' own hit is power 25; 6 s cooldown; the three shocks share one cooldown, as long as the used one's: Flame 6, Frost 8, Stone 8), Chain Lightning (2, up to 3 targets), Healing Wave (3, cast heal 25%), Stone Shock (4, 8 s cooldown, interrupts a cast and locks that spell's school for 4 s; no effect but the hit on one that isn't casting), Rain Dance (8, only out of combat: channelled until he stops (moving, the key again, Esc or a fight), also at full health and mana, 10% of max health and 20% of max mana a second under a rain cloud 40 m round, no cost or cooldown), Frost Shock (5, as strong, far and dear as Stone Shock, 60% slower for 8 s), Stormstrike (1, 15 mana, no cooldown: both weapons strike at once), Water Shield (3, no mana: 3 globes; a hit taken spends one for 5% of max mana, at most every 3 s; 2% of max mana every 2 s and spells +15% while it holds), Lightning Shield (7, 20 mana: 3 orbs; a hit taken spends one, lightning of power 20 on the attacker; 20% of his melee hits spend one on the enemy struck; only one shield at a time, a new one replaces the other, future shields too: `"shield": true`; 10 min), Windfury Weapon (14, 20 mana, no cooldown, lasts until he casts the other, through death and saves: 20% of his melee hits bring an extra attack with the weapon that struck, which sets off no further one, no weapon enchantment and no lightning orb, spent or made), Flametongue Weapon (16, 20 mana, no cooldown, lasts the same way: spells +10%, 20% of the spells cast at an enemy send a fire bolt of power 20 after it; only one weapon enchant at a time, future ones too: `"weapon_enchant": true`), Ancestral Recall (10, no mana, 10 s cast out of combat: home to his checkpoint, the inn of the last town he came into, out of a dungeon too; the mage's Town Teleport in the colour of Air); totems, a kind of their own beside abilities, passives and perks (`AbilityText.TOTEMS`), with 4 slots in the abilities menu, one for each school (earth, air, fire, water), so up to four stand at once and the passive slots stay free (`Totem`, `Player.totem_loadout`): Grace of Air (2, air: melee attacks 25% faster), Wrath of Air (2, air: spell damage +20%), Mana Spring (2, water: 2% of max mana every 2 s), Healing Stream (2, water: 2% of max health every 2 s), Strength of Earth (4, earth: melee damage +20%), Earthbind (4, earth: enemies within 20 m 50% slower and attacking 20% slower), Flame (6, fire: a fire bolt of power 30 every 2 s); they rise by themselves at random spots within 5 m, each at a random moment in the first second of a fight and stand until it ends; one destroyed rises again after 5 s (10% of his health; an enemy near one may turn on it, never a boss); dual wield (a Hand Axe or Cudgel in the off hand, `Items.OFF_WEAPONS`: it strikes at half power, as for the rogue); perks Mental Strength (4: half his Attack counts as Magic too), Bloodlust (10, no mana, 2 min cooldown: 30 s of melee swings 25% and casts 30% faster; every kill makes it last 5 s longer and takes 5 s off the cooldown; he is tinted red meanwhile), Elemental Focus (9, passive slot: +15% crit with shocks, +25% with cast offensive spells, 10% max mana back a crit), Elemental Overload (14, passive slot: a shock cast 10%, an offensive spell with a cast time over 1 s 30% to bring a free Chain Lightning at the target; a kill by one of them, Flame Shock's burn too, sends one from the dead at a random fighting enemy within 10 m; free ones jump only to fighting enemies and bring no more; any kill ends the shocks' cooldown), Lord of Thunder (12, passive slot: one lightning orb every 5 s, and 30% of his melee hits make one, up to 3, beside any other shield; 20% of them with Lightning Shield up send a Chain Lightning (its full power, up to 3 targets, only fighting ones) at a random fighting enemy within 10 m, no orb spent), Stormbringer (16, passive slot: 30% of his melee hits with Windfury Weapon on strike another random fighting enemy in melee reach, never the one struck, with Windfury, no chains; every kill strikes a random one for sure, with or without Windfury Weapon, a kill by it too), Spirit Wolf (4: sprinting he is a see-through blue ghost wolf, `SpiritWolf`: 50% faster than a sprint on foot, 30% of its stamina; only out of combat, and no abilities as a wolf; himself again as soon as the sprint ends or a fight starts) |
| Druid | mace (no staffs) | Thorn Lash (Nature bolt, free filler), Rejuvenate (heal over time), Insect Swarm (2, damage over time + Attack −25%), Grasping Roots (3, root 6 s), Moonbeam (4, Holy cast), Bear Form (6): the druid becomes a bear (melee with Magic as Attack, Defense ×2, heals 25% on shifting; spells unavailable until shifting back) |
