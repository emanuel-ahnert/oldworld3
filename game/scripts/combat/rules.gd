class_name Rules
extends RefCounted
## Combat and progression formulas (design/mechanics.md). Pure functions, no nodes.

const CRIT_ABILITY := 1.5
const CRIT_AUTO := 2.0
const TIER_DAMAGE := {"player": 1.0, "trash": 0.8, "elite": 1.4, "champion": 1.54, "boss": 1.68}   ## (elites 1.0, champions 1.1, dungeon bosses 1.2: each +40%)
const TIER_XP := {"trash": 1.0, "elite": 2.0, "champion": 3.0, "boss": 5.0}


## Damage per hit (always as at level 1). power: ability power; atk/def: the attacker's
## Attack and the defender's Defense (or Magic/Resistance); affinity 1.5 when the element matches.
## It grows with the attacker's level like health does (9% per level), so a hit takes the same
## share of a same-level target's health at every level. (A level factor of 2L/5+2 left
## the flat +2 behind: by level 12 enemies hit a third less, measured in the hero's health.)
static func damage(level: int, power: float, atk: float, def: float, affinity: float, crit_mult: float, other: float, rng: RandomNumberGenerator) -> int:
	var base := grow((2.4 * power * atk / maxf(def, 1.0)) / 50.0 + 2.0, level, true)
	var rnd := rng.randf_range(0.85, 1.0)
	return maxi(1, int(floor(3.0 * base * affinity * crit_mult * rnd * other)))


## How much less a hit does against `def` than against `bare` (the hero without gear), for the
## character sheet: from a same-level foe of the reference Attack (or Magic) REF_ATTACK, hitting
## with REF_POWER (a 2 s swing). The armour's kind is in its numbers already (Items.ARMOR_STATS:
## plate brings more Defense, all of them the same Resistance), so this is what Defense is worth.
const REF_ATTACK := 13.0
const REF_POWER := 24.0


static func damage_cut(level: int, bare: float, def: float) -> float:
	var a := grow(REF_ATTACK, level)
	var with_gear := (2.4 * REF_POWER * a / maxf(def, 1.0)) / 50.0 + 2.0
	var without := (2.4 * REF_POWER * a / maxf(bare, 1.0)) / 50.0 + 2.0
	return 1.0 - with_gear / without


## The Resistance of an ordinary monster at level 1: what the tooltips' estimates reckon with, and the
## most that counts against the Dark of a priest in Shadow Form (Combatant.roll_spell).
const PLAIN_RESISTANCE := 8.0


## The range of damage() without a crit (its random 85–100%), for the tooltips' estimates.
static func damage_range(level: int, power: float, atk: float, def: float, affinity: float, other: float) -> Vector2i:
	var base := grow((2.4 * power * atk / maxf(def, 1.0)) / 50.0 + 2.0, level, true)
	var top := 3.0 * base * affinity * other
	return Vector2i(maxi(1, int(floor(top * 0.85))), maxi(1, int(floor(top))))

## Weapon damage (Items.weapon_damage): a common one-handed weapon of item level L has
## WEAPON_BASE grown 10% per level; two-handed ones TWO_HANDED times that. The hero's physical
## hits don't grow with the hero's level (Combatant.roll_damage): the weapon brings the growth,
## WEAPON_PAR * damage / WEAPON_BASE. A same-level common one-hander hits as hard as the level
## growth did (plus WEAPON_PAR, what its Attack bonus used to add); levelling up never lowers it,
## a better weapon raises it. Fists: FIST of an item-level-1 weapon.
const WEAPON_BASE := 8.0
const TWO_HANDED := 1.3
const WEAPON_PAR := 1.2
## Melee weapons (all but the bow) have half the Damage they had up to 0.39 (they hit too hard);
## saves from before have theirs halved on loading (Game._rescale). Fists halved with them.
const MELEE_DAMAGE := 0.5
const RANGED_DAMAGE := 0.5          ## ranged weapons (bows) the same, since 0.54 (save version 3)
const FIST := 0.25


static func weapon_ref(item_level: int) -> float:
	return grow(WEAPON_BASE, item_level)


static func weapon_mult(weapon_damage: float) -> float:
	return WEAPON_PAR * maxf(weapon_damage, FIST * WEAPON_BASE) / WEAPON_BASE


## Stat at a level: HP grows 9% per level, other stats 10%.
static func grow(base: float, level: int, is_hp := false) -> float:
	return base * (1.0 + (0.09 if is_hp else 0.1) * (level - 1))


## Every XP gain (kills, quests, lairs) is scaled by this: halved in 0.17 (leveling was too fast),
## another 20% off in 0.63, another 30% after 0.64 (0.4 before).
const XP_RATE := 0.28
## Past level XP_LATE_LEVEL every gain is cut by another 30% (the later levels took too little).
const XP_LATE_LEVEL := 8
const XP_LATE := 0.7


static func xp_to_next(level: int) -> int:
	var kills := roundi(2.0 + 2.0 * log(float(level)) / log(2.0))
	return kills * 10 * level


## XP share for an enemy this many levels below the hero: full up to 5 levels, then quickly
## less (farming far weaker monsters is barely worth it).
const LOW_XP := {6: 0.8, 7: 0.6, 8: 0.4, 9: 0.2, 10: 0.1}


static func enemy_xp(enemy_level: int, player_level: int, tier: String) -> int:
	var below := player_level - enemy_level
	var level_mod: float
	if below > 10:
		level_mod = 0.05
	elif below > 5:
		level_mod = LOW_XP[below]
	elif below >= 0:
		level_mod = 1.0
	else:
		level_mod = minf(1.0 + 0.1 * -below, 1.5)     # higher enemies: 10% more per level
	return maxi(1, roundi(10.0 * enemy_level * TIER_XP.get(tier, 1.0) * level_mod))


## Auto-attack power from the weapon's swing time, so damage per second doesn't depend on it.
static func swing_power(swing_time: float) -> float:
	return swing_time * 12.0


## The element chart (design/mechanics.md): attack element against defender types.
## Fire burns nature (beasts, plants, insects), and nature does no more than normal against
## fire; nature drinks up water.
const STRONG := 1.25        ## an effective element
const RESISTED := 0.75      ## a resisted one
const CHART := {
	"Fire": {"Fire": RESISTED, "Water": RESISTED, "Ice": STRONG, "Nature": STRONG, "Dark": STRONG},
	"Water": {"Fire": STRONG, "Water": RESISTED, "Nature": STRONG},
	"Ice": {"Fire": RESISTED, "Water": RESISTED, "Ice": RESISTED, "Nature": STRONG, "Air": STRONG},
	"Nature": {"Water": STRONG, "Ice": STRONG, "Air": 0.0},
	"Air": {"Water": STRONG, "Nature": RESISTED, "Air": RESISTED},
	"Holy": {"Holy": RESISTED, "Dark": STRONG},
	"Dark": {"Holy": STRONG, "Dark": RESISTED},
}


## `unresisted`: none of its types lowers it (a Dark and Holy one's Dark took from what its Holy adds).
static func element_mult(element: String, types: Array, unresisted := false) -> float:
	var m := 1.0
	var row: Dictionary = CHART.get(element, {})
	for t in types:
		var k := float(row.get(t, 1.0))
		m *= maxf(k, 1.0) if unresisted else k
	return m
