class_name Combatant
extends Node
## Health, stats, rage, buffs and damage over time of a hero or enemy (design/mechanics.md).
## The owning body (Player, Enemy) moves and animates; this node keeps the numbers.

signal died(killer: Combatant)
signal damaged(amount: int, crit: bool, source: Combatant)
signal attacked(source: Combatant)    ## every strike, also when absorbed or immune
signal missed(source: Combatant)
signal healed(amount: int)
signal dot_ended(id: String, source: Combatant)    ## a damage over time ran out (not cleansed, not on death)

const TICK := 3.0                     ## damage/heal over time tick (s)
const MANA_SHIELD_TIME := 1.0e7       ## (a switch: on until pressed again or the mana is gone)
const MANA_SHIELD_SOAK := 0.6         ## the share of the damage Mana Shield absorbs
const MANA_SHIELD_HIT := 10.0         ## damage absorbed for 1 mana
const MANA_SHIELD_PERIODIC := 20.0    ## the same for periodic damage
const COMBAT_LINGER := 5.0            ## in combat for this long after the last hit

var display_name := ""
var level := 1
var tier := "trash"                   ## player, trash, elite
var base := {"hp": 480.0, "attack": 14.0, "defense": 13.0}
var max_hp := 1
var hp := 1
var attack := 1.0
var defense := 1.0
var magic := 1.0
var resistance := 1.0
var types: Array = ["Physical"]      ## defensive types (element chart); heroes are Physical
var affinities: Array = ["Physical"] ## elements that get the 1.5x bonus
var mana := 0.0
var max_mana := 0.0
var mana_mult := 1.0                 ## the max mana times this (Master of the Arcane: 1.5)
var attack_to_magic := 0.0           ## this share of the Attack counts as Magic too (Mental Strength: 0.5)
var damage_bonus := 1.0              ## all damage dealt times this, for good (Arcane Domination: 1.1, Master of the Arcane: 1.15)
var crit_bonus := 0.0                ## + crit chance on every hit (Lone Wolf: 0.15 without a beast)
var crit_dmg := 1.0                  ## crits deal this much more (set round a ranged roll: Master Marksman)
var taken_mult := 1.0                ## all damage taken times this (Beast Master's beast: 0.7)
var uses_mana := false
var text_group := ""                 ## while set, hits taken share one floating number (World.group_text)
var energy := 100.0                   ## rogue resource, 0..100, refills 5 per second
var uses_energy := false
var absorb := 0                       ## damage absorbed before health (Ward of Light)
var absorb_reflect := 0.0             ## the share of what the ward absorbs dealt back to the attacker (Reflective Shield)
var immune_until := 0.0               ## takes no damage until then (Divine Shield)
var warded_until := 0.0               ## nothing harmful takes hold until then: stuns, roots, slows, debuffs (Divine Shield; a warded king is only immune to damage)
var _immune_said := -100.0
const CHEAT_DEATH_DODGE := 3.0
var cheat_death_cd := 0.0             ## > 0: once per this many seconds a lethal hit leaves 10% HP
var _cheat_ready := 0.0
var last_cast := -100.0
var root_until := 0.0
var crit_chance := 0.05
var dodge_chance := 0.0               ## melee hits from the front it dodges (enemies: 5%)
var prey_on_weak := false             ## rogue passive: +10% crit per level above the target
var master_of_arms := false           ## warrior passive: +15% crit, +2% more per level above the target
var poison_resist := false
var deep_wounds := false           ## warrior perk: own crits bleed 30% more over 9 s (add_wound)
var sitting := false                  ## resting at a camp fire: every hit on it is a crit
var tick_dot := ""                    ## which one it is (not set for the wounds, add_wound)
var ticking := false                  ## true while a damage-over-time tick is being applied            ## rogue passive: poison ticks do 75% less
var reflected := false                ## true while thorns or a reflecting ward hurt it: sets off no thorns, no shield orbs in turn
var periodic_hit := false             ## true while a ground effect's tick is being applied (take_periodic)
var base_crit := 0.05                 ## crit chance without gear
var gear := {}                        ## stat bonuses of the equipped items (Items.totals)
var weapon_damage := -1.0              ## the hero's weapon damage (0: fists); -1: none (enemies, x1)
## The hero's physical hits grow with the weapon instead of the level (Rules.weapon_mult).
var weapon_mult := 1.0                 ## physical hits multiplied by this (Rules.weapon_mult)
var swing_time := 2.0
var spell_mult := 1.0                  ## its spells' damage (the necromancer's: Enemy, data "spell_k")
var affinity := 1.5                   ## Physical attacks by Physical-typed units
var rage := 0.0                       ## warrior resource, 0..100
var uses_rage := false
var regen_mult := 1.0                 ## out-of-combat regeneration factor (warriors 2x)
var calm_regen := 1.0                 ## out-of-combat mana regeneration factor (the priest's Calm Mind: 2x)
var dead := false
var last_combat := -100.0
var stun_until := 0.0
var slow_until := 0.0
var wading := false                  # knee-deep in water (ripples, no footprints)
var wade_factor := 1.0               # its pace in water: 0.9 in the shallows to 0.5 a metre deep
var _wade_check := 0.0
var slow_factor := 1.0
var slow_name := "Slowed"             ## shown on the HUD ("Dazed")
var stun_name := "Stunned"            ## what holds it (Mesmerized, Frozen Solid...): the HUD and the hero's warning
var root_name := "Rooted"             ## (Webbed...)
var buffs := {}                       ## name -> {until, attack, damage, attack_speed}
var dots := {}                        ## name -> {until, next, amount, source, heal}
var body: Node3D                      ## the unit this belongs to
var rng := RandomNumberGenerator.new()
var _regen := 0.0


func setup(p_level: int, p_base: Dictionary) -> void:
	level = p_level
	base = p_base
	recompute()
	mana = max_mana
	hp = max_hp
	rng.randomize()


var test_hp := 0


## Derived stats from the base, the level and the equipped gear (Items.totals). Keeps the
## current health and mana (clamped), so equipping mid-fight doesn't heal.
func recompute() -> void:
	max_hp = roundi(Rules.grow(base.hp, level, true) + float(gear.get("hp", 0)))
	if test_hp > 0:
		max_hp = test_hp                 # test (main.gd --hp): a hero who lasts a long fight
	attack = Rules.grow(base.attack, level) + float(gear.get("attack", 0))
	defense = Rules.grow(base.defense, level) + float(gear.get("defense", 0))
	magic = Rules.grow(float(base.get("magic", 4.0)), level) + float(gear.get("magic", 0)) + attack * attack_to_magic
	resistance = Rules.grow(float(base.get("resistance", base.defense * 0.7)), level) + float(gear.get("resistance", 0))
	max_mana = float(base.get("mana", 0.0))      # mana doesn't grow with level
	if max_mana > 0.0:
		max_mana = (max_mana + float(gear.get("mana", 0))) * mana_mult
	crit_chance = base_crit + float(gear.get("crit", 0)) / 100.0
	weapon_mult = 1.0 if weapon_damage < 0.0 else Rules.weapon_mult(weapon_damage)
	hp = mini(hp, max_hp)
	mana = minf(mana, max_mana)


static func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func in_combat() -> bool:
	return now() - last_combat < COMBAT_LINGER


func mark_combat() -> void:
	last_combat = now()


func stunned() -> bool:
	return now() < stun_until


func move_factor() -> float:
	if now() < root_until:
		return 0.0
	return (slow_factor if now() < slow_until else 1.0) * wade_factor


## Wading slows by how deep it is: a tenth in the shallows (ankle-deep), more the deeper, half
## by a metre (it halved at 0.25 m at once: a step into the river's edge was a wall). `wading`
## (ripples, no footprints) from 0.25 m. Checked 4× a second.
func check_wading(feet: Vector3) -> void:
	if now() < _wade_check:
		return
	_wade_check = now() + 0.25
	var level: float = World.zones.water_level(feet.x, feet.z) if World.zones else NAN
	var depth := (level - feet.y) if not is_nan(level) else 0.0
	wading = depth > 0.25
	wade_factor = 1.0 if depth < 0.03 else lerpf(0.9, 0.5, clampf((depth - 0.03) / 0.97, 0.0, 1.0))


## Diminishing returns on crowd control (dungeon bosses and kings: `diminishing`; WoW TBC's):
## within a category ("stun", "root", "random_root" (roots from a proc), "incap" (Polymorph,
## Sap, Gouge), "fear", "snare") each new effect lasts 100%, then 50%, then 25% of
## its time (DR_CAP s at most to begin with), then none ("Immune") until DR_RESET s after the
## last one ended. The same slow renewed while it runs (Mind Flay's every tick) is no new step:
## it keeps its share. Returns the time to use (0: immune).
const DR_RESET := 15.0
const DR_CAP := 10.0
const DR_STEPS := [1.0, 0.5, 0.25, 0.0]
var diminishing := false
var _dr := {}                         ## category -> {n, mult, name, until, free_at}


func diminish(cat: String, duration: float, name := "") -> float:
	if not diminishing:
		return duration
	var t := now()
	var d: Dictionary = _dr.get(cat, {})
	var dur: float
	if cat == "snare" and not d.is_empty() and name != "" and name == String(d.name) and t < float(d.until) and float(d.mult) > 0.0:
		dur = minf(duration, DR_CAP) * float(d.mult)          # (renewed: its share kept)
	else:
		if d.is_empty() or t >= float(d.free_at):
			d = {"n": 0}
		var mult: float = DR_STEPS[mini(int(d.n), DR_STEPS.size() - 1)]
		dur = minf(duration, DR_CAP) * mult
		if mult <= 0.0:
			if body:
				World.float_text(World.text_point(body), "Immune", Color(1, 0.95, 0.6), 36, body)
			return 0.0                     # (immune: the timer runs on from the last one)
		d.n = int(d.n) + 1
		d.mult = mult
		d.name = name
	d.until = maxf(float(d.get("until", 0.0)), t + dur)
	d.free_at = float(d.until) + DR_RESET
	_dr[cat] = d
	return dur


## Whether nothing harmful can take hold of it now (Divine Shield).
func warded() -> bool:
	return now() < warded_until


## "Immune" over its head, once for a blow and the stun that comes with it.
func _say_immune() -> void:
	if body and now() - _immune_said > 0.3:
		_immune_said = now()
		World.float_text(World.text_point(body), "Immune", Color(1, 0.95, 0.6), 36, body)


## Slowed to `factor` of the speed for `duration` s (a later slow replaces it).
## Stunned (or rooted) for `duration` s, under that name (the hero's warning, the HUD).
func stun(duration: float, name := "Stunned") -> void:
	if warded():
		_say_immune()
		return
	duration = diminish("stun", duration, name)
	if duration <= 0.0:
		return
	if now() + duration >= stun_until:          # (the one that holds it longest gives the name)
		stun_until = now() + duration
		stun_name = name


## `cat` "random_root": a root from a proc (Frostbite, Raptor Strike's), its own category.
func root(duration: float, name := "Rooted", cat := "root") -> void:
	if warded():
		_say_immune()
		return
	duration = diminish(cat, duration, name)
	if duration <= 0.0:
		return
	if now() + duration >= root_until:
		root_until = now() + duration
		root_name = name


func slow(duration: float, factor: float, name := "Slowed") -> void:
	if warded():
		return
	duration = diminish("snare", duration, name)
	if duration <= 0.0:
		return
	slow_until = now() + duration
	slow_factor = factor
	slow_name = name


func buff_mult(key: String) -> float:
	var m := damage_bonus if key == "damage" else 1.0
	for b in buffs.values():
		m *= float(b.get(key, 1.0))
	return m


func add_buff(name: String, duration: float, data: Dictionary) -> void:
	if warded() and _harmful(data):
		return
	var b := data.duplicate()
	b["until"] = now() + duration
	buffs[name] = b


## Whether a buff is a debuff: it lowers something, or raises the damage taken.
static func _harmful(b: Dictionary) -> bool:
	for key: String in b:
		if b[key] is float and b[key] < 1.0 and key != "until" and key != "dmg_taken":
			return true
	return float(b.get("dmg_taken", 1.0)) > 1.0 or bool(b.get("debuff", false))     # ("debuff": one that changes no number, Dark Command)


## Everything on this unit for the HUD: [{name, left (s, < 0: no timer), debuff}]. Buffs that
## lower a stat, damage over time and stun, root and slow are debuffs.
## Buffs, debuffs and states for the HUD: {name, id (Icons), left (s, -1 = lasting), debuff}.
func auras() -> Array:
	var t := now()
	var out: Array = []
	for k: String in buffs:
		var b: Dictionary = buffs[k]
		var debuff := _harmful(b)
		var left := float(b.until) - t
		var nm := k.capitalize() + (" (%d)" % int(b.charges) if b.has("charges") else "")     # (Inner Fire's charges left)
		var entry := {"name": nm, "id": k, "left": left if left < 590.0 else -1.0, "debuff": debuff}
		if b.has("charges"):
			entry["count"] = int(b.charges)        # shown on its icon instead of a time
		out.append(entry)
	for k: String in dots:
		var d: Dictionary = dots[k]
		var st := int(d.get("stacks", 0))
		out.append({"name": k.capitalize() + (" (%d)" % st if st > 1 else ""), "id": k, "left": float(d.until) - t, "debuff": not d.heal, "stacks": st,
			"tick": int(d.get("amount", 0))})          # (a set amount a tick: shown in its tooltip)
	if t < stun_until and not buffs.has("gouge") and not buffs.has("sap"):    # (they show as themselves)
		out.append({"name": stun_name, "id": _icon_or(stun_name, "stunned"), "left": stun_until - t, "debuff": true, "cc": true})
	if t < root_until:
		out.append({"name": root_name, "id": _icon_or(root_name, "rooted"), "left": root_until - t, "debuff": true})
	if t < slow_until and not buffs.has(Icons.id_of(slow_name)):      # (Earthbind Totem: shown once, as its buff)
		# A snare shows the icon of what put it on (Hamstring, Mind Flay, Concussive Shots...);
		# a plain slow or a daze the generic one.
		out.append({"name": slow_name, "id": _icon_or(slow_name, "slowed"), "left": slow_until - t, "debuff": true})
	if t < immune_until:
		out.append({"name": "Immune", "id": "immune", "left": immune_until - t, "debuff": false})
	if absorb > 0:
		out.append({"name": "Absorb %d" % absorb, "id": "absorb", "left": -1.0, "debuff": false})
	# "total": the whole duration, for the icons' clock sweep. Kept here per aura: when its end
	# moves later (applied anew, refreshed) the clock starts over.
	var seen := {}
	for a: Dictionary in out:
		var id := String(a.id)
		var left := float(a.left)
		if left < 0.0:
			a["total"] = -1.0
			continue
		var end := t + left
		var was: Array = _aura_clock.get(id, [])
		if was.is_empty() or end > float(was[0]) + 0.05:
			was = [end, left]
		else:
			was[0] = end
		seen[id] = was
		a["total"] = maxf(float(was[1]), left)
	_aura_clock = seen
	return out


## The icon of the ability `name` (what stunned, rooted or slowed it), else the generic one.
static func _icon_or(name: String, generic: String) -> String:
	var id := Icons.id_of(name)
	return id if Icons.get_icon(id) != null else generic


var _aura_clock := {}                 ## aura id -> [end time, duration] (auras())


func has_buff(name: String) -> bool:
	return buffs.has(name)


## Damage over time (or heal over time with heal = true): fraction of the target's max HP per tick.
## drain: the source heals by the damage dealt (Drain Life).
func add_dot(name: String, duration: float, fraction: float, source: Combatant, heal := false, drain := false) -> void:
	if warded() and not heal:
		return
	dots[name] = {"until": now() + duration, "next": now() + TICK, "amount": maxi(1, roundi(max_hp * fraction)), "source": source, "heal": heal, "drain": drain}


## A damage over time of a set amount per tick (Rupture: rolled from the rogue's own hit),
## `ticks` ticks of TICK s.
func add_dot_amount(name: String, ticks: int, amount: int, source: Combatant, drain := false, heal := false) -> void:
	if warded() and not heal:
		return
	dots[name] = {"until": now() + ticks * TICK, "next": now() + TICK, "amount": maxi(1, amount), "source": source, "heal": heal, "drain": drain}


## A set amount grown with Magic (the priest's heals and ward): `base` at SCALE_MAGIC Magic (a
## level 1 priest's), in proportion above it, so it grows with level and gear, not with health.
const SCALE_MAGIC := 13.0
func scaled(base: float) -> int:
	return maxi(1, roundi(base * magic * buff_mult("magic") / SCALE_MAGIC))


## A stacking damage over time (the Poison Orb's venom): each application adds a stack (up to
## `max_stacks`, `per_stack` damage per tick each) and renews the duration; the ticks keep
## their rhythm.
func add_stack_dot(name: String, duration: float, per_stack: int, source: Combatant, max_stacks: int) -> int:
	if warded():
		return 0
	var old: Dictionary = dots.get(name, {})
	var stacks := mini(max_stacks, int(old.get("stacks", 0)) + 1)
	dots[name] = {"until": now() + duration, "next": float(old.get("next", now() + TICK)), "amount": maxi(1, per_stack * stacks),
		"source": source, "heal": false, "drain": false, "stacks": stacks}
	return stacks


## Deep Wounds (warrior perk): a crit of `dealt` bleeds 30% more over DEEP_TICKS ticks. Every
## proc is a stack of its own, with its own clock and its own ticks: a new crit adds one and
## renews none (nothing of the earlier ones is lost). One aura, "Deep Wounds (n)".
const DEEP_SHARE := 0.3
const DEEP_TICKS := 3
## The priest's Holy Fire is the same with its own name and share: add_wound(total, source,
## "holy_fire", 2), `dealt` then the whole amount to burn.
func add_wound(dealt: int, source: Combatant, name := "deep_wounds", ticks := DEEP_TICKS) -> void:
	var total := roundi(dealt * DEEP_SHARE) if name == "deep_wounds" else dealt
	if total <= 0 or warded():
		return
	var t := now()
	var d: Dictionary = dots.get(name, {})
	if d.is_empty():
		d = {"until": t, "next": INF, "amount": 0, "source": source, "heal": false, "drain": false, "parts": []}
		dots[name] = d
	# The whole amount over the ticks: the remainder on the last one.
	(d.parts as Array).append({"next": t + TICK, "left": ticks, "ticks": ticks, "total": total, "dealt": 0})
	d.source = source
	d.until = maxf(float(d.until), t + ticks * TICK)
	d["stacks"] = (d.parts as Array).size()


## A physical hit with an element (Judgment Hammer's light, Holy Seal): Attack vs. Defense, but the
## element chart and the element's affinity apply.
## Crit chance against `target` (Prey on the Weak adds 10% per level above it; Master of Arms
## 15% and 2% per level above it; up to 100%).
## A hero sitting at a camp fire is always struck critically (and gets up: Player).
func _crit_vs(target: Combatant) -> float:
	if target and target.sitting:
		return 1.0
	var c := crit_chance + crit_bonus
	if master_of_arms:
		c += 0.15 + (0.02 * maxi(0, level - target.level) if target else 0.0)
	if prey_on_weak and target:
		c += 0.05 * maxi(0, level - target.level)
	return minf(1.0, c)


func roll_damage_elem(target: Combatant, power: float, element: String) -> Dictionary:
	var crit := rng.randf() < _crit_vs(target)
	var aff := 1.5 if element in affinities else 1.0
	var other: float = buff_mult("damage") * Rules.element_mult(element, target.types) * (buff_mult("dark") if element == "Dark" else 1.0) * float(Rules.TIER_DAMAGE.get(tier, 1.0)) * weapon_mult
	var amount := Rules.damage(_hit_level(), power, attack * buff_mult("attack"), target.defense * target.buff_mult("defense"), aff, Rules.CRIT_ABILITY * crit_dmg if crit else 1.0, other, rng)
	return {"amount": amount, "crit": crit}


## The level a physical hit grows with: the hero's weapon brings the growth (level 1 here),
## everyone else's hits grow with their level.
func _hit_level() -> int:
	return 1 if weapon_damage >= 0.0 else level


## Glancing and crushing blows (as in classic WoW, 5 weapon skill a level): against monsters
## above him a hero's white melee swings glance more often and for less, and their white swings
## on him can crush (1.5x), from two levels up on. Farming far stronger monsters doesn't pay.
## lv = the monster's level minus the hero's.
static func glance_chance(lv: int) -> float:
	return 0.0 if lv < 0 else minf(0.6, 0.1 + 0.1 * lv)        # 10% at his level, 40% three up


static func glance_mult(lv: int) -> float:
	return 1.0 - clampf(0.05 + 0.1 * lv, 0.05, 0.6)            # 5% less at his level, 35% three up


static func crush_chance(lv: int) -> float:
	return clampf(0.1 * lv - 0.15, 0.0, 0.6)                   # 5% two up, 15% three up, 25% four
const CRUSH_MULT := 1.5


## One hit from this unit on `target`. power: ability power; auto: auto-attack (2x crit).
## Returns {amount, crit}; the caller applies it with target.take_damage.
func roll_damage(target: Combatant, power: float, auto := false, extra := 1.0) -> Dictionary:
	var crit := rng.randf() < _crit_vs(target)
	var cm := (Rules.CRIT_AUTO if auto else Rules.CRIT_ABILITY) * crit_dmg if crit else 1.0
	var other: float = buff_mult("damage") * float(Rules.TIER_DAMAGE.get(tier, 1.0)) * extra * weapon_mult
	var amount := Rules.damage(_hit_level(), power, attack * buff_mult("attack"), target.defense * target.buff_mult("defense"), affinity, cm, other, rng)
	return {"amount": amount, "crit": crit}


## A spell hit: Magic vs. Resistance, element chart against the target's types.
func roll_spell(target: Combatant, power: float, element: String, mult := 1.0, more_crit := 0.0) -> Dictionary:
	var crit := rng.randf() < _crit_vs(target) + more_crit + (0.25 if element == "Dark" and has_buff("shadowform") else 0.0)     # Shadow Form (Player.SHADOWFORM_CRIT)
	var aff := 1.5 if element in affinities else 1.0
	var em := Rules.element_mult(element, target.types)
	var res := target.resistance
	if element == "Dark" and has_buff("shadowform"):               # Shadow Form: no resisting its shadow,
		em = Rules.element_mult(element, target.types, true)           # not by element (undead, demons...)
		res = minf(res, Rules.grow(Rules.PLAIN_RESISTANCE, target.level))    # nor with more Resistance than an ordinary monster's
	var other: float = buff_mult("damage") * buff_mult("spell") * em * (buff_mult("dark") * target.buff_mult("dark_taken") if element == "Dark" else 1.0) * mult * spell_mult      # (dark_taken: the priest's Mind Rot)
	var amount := Rules.damage(level, power, magic * buff_mult("magic"), res, aff, Rules.CRIT_ABILITY if crit else 1.0, other, rng)
	return {"amount": amount, "crit": crit, "mult": em}


## True while this combatant lands an auto-attack (a swing, an Auto Shot): its damage numbers
## are white; everything else (abilities, their damage over time) shows yellow, WoW style.
var auto_hit := false
## True while an enemy lands a melee blow (a swing, a bite, a charge): only those daze the hero.
var melee_hit := false
## Whether the last hit taken was an auto-attack (read by the damage number).
var last_hit_auto := false


## Health before the last hit taken (Sudden Death: only a target already low dies at once).
var hp_before_hit := 0


## A tick of a ground effect or a breath (Death and Decay and its kin, a ring of fire, a dragon's
## breath): damage like a hit's, but periodic, like a damage over time's (Mana Shield pays half as much for both).
func take_periodic(amount: int, crit: bool, source: Combatant) -> void:
	periodic_hit = true
	take_damage(amount, crit, source)
	periodic_hit = false


## Damage thrown back at it (thorns, a reflecting ward). Never answered by thorns or shield orbs
## of its own: a Thorned champion and a Lightning Shield set each other off until no orb was left.
func reflect(amount: int, source: Combatant) -> void:
	var was := reflected
	reflected = true
	take_damage(amount, false, source)
	reflected = was


func take_damage(amount: int, crit: bool, source: Combatant) -> void:
	if dead:
		return
	if source and body and body.get("controller") != null and source == body.controller.stats:
		return                         # under the priest's Mind Control: his blows and spells pass it by
	hp_before_hit = hp
	# More damage taken from everything while a vulnerability lasts (Shadow Bolt: "dmg_taken").
	var vul := buff_mult("dmg_taken") * taken_mult
	if vul != 1.0 and amount > 0:
		amount = maxi(1, roundi(amount * vul))
	if buffs.has("inner_fire") and amount > 0 and not ticking and source:
		# Inner Fire (priest): every hit taken spends a charge; the last one ends it.
		buffs.inner_fire.charges = int(buffs.inner_fire.charges) - 1
		if int(buffs.inner_fire.charges) <= 0:
			buffs.erase("inner_fire")
	last_hit_auto = source != null and source.auto_hit
	if source:
		attacked.emit(source)
	if has_buff("cheat_death") and source and not ticking:
		# After Cheat Death: every direct hit dodged (damage over time still ticks).
		if body:
			World.float_text(World.text_point(body), "Dodge", Color(0.8, 0.8, 0.8), 36, body)
		return
	if now() < immune_until:
		_say_immune()
		return
	if absorb > 0:
		var soaked := mini(absorb, amount)
		absorb -= soaked
		amount -= soaked
		var dark := has_buff("ward_of_darkness")
		if dark and absorb <= 0:
			buffs.erase("ward_of_darkness")          # (used up: its guard ends with it)
		if absorb_reflect > 0.0 and not reflected and source and source != self and not source.dead and (dark or not ticking):
			# Reflective Shield (priest): a share of the blow goes back to who struck it. Ward of Darkness: all
			# of it, damage over time too, as Dark damage: more with Mind Rot, and it heals him in Shadow Form.
			var back := roundi(soaked * absorb_reflect * (source.buff_mult("dark_taken") if dark else 1.0))
			if back > 0:
				var had := source.hp
				source.reflect(back, self)
				if dark and body is Player:
					body._shadow_heal(had - maxi(source.hp, 0))
				if source.body:
					SpellFx.light_rays(source.body.aim_point() if source.body.has_method("aim_point") else source.body.global_position + Vector3(0, 1.2, 0), 0.6, SpellFx.SHADOW if dark else Color(1.0, 0.82, 0.35))
		if amount <= 0:
			if body:
				World.float_text(World.text_point(body), "Absorbed", Color(0.9, 0.9, 1.0), 32, body)
			return
	if has_buff("mana_shield") and uses_mana:
		# Mana Shield: MANA_SHIELD_SOAK of the damage is absorbed, 1 mana for every MANA_SHIELD_HIT
		# absorbed; of periodic damage (a damage over time's tick, a ground effect's) for every
		# MANA_SHIELD_PERIODIC. With too little mana left it absorbs what that pays for, and ends.
		var soak := roundi(amount * MANA_SHIELD_SOAK)
		var cost := soak / (MANA_SHIELD_PERIODIC if ticking or periodic_hit else MANA_SHIELD_HIT)
		if cost > mana:
			soak = int(soak * mana / cost) if cost > 0.0 else 0
			cost = mana
		mana -= cost
		amount -= soak
		if mana < 1.0:
			buffs.erase("mana_shield")
	hp = maxi(0, hp - amount)
	if crit and source and source.deep_wounds and not ticking and amount > 0:
		add_wound(amount, source)
	if not ticking or in_combat():
		mark_combat()                  # (a lingering damage-over-time tick doesn't start a fight)
	if uses_rage:
		rage = minf(100.0, rage + 50.0 * amount / max_hp)   # 1 rage per 2% of max HP lost
	if hp == 0 and cheat_death_cd > 0.0 and now() >= _cheat_ready:
		# Cheat Death (rogue): survive with 10% health instead, every debuff gone.
		_cheat_ready = now() + cheat_death_cd
		hp = maxi(1, max_hp / 10)
		clear_debuffs()
		add_buff("cheat_death", CHEAT_DEATH_DODGE, {})       # every hit dodged for 3 s
	damaged.emit(amount, crit, source)
	if hp == 0:
		dead = true
		died.emit(source)


## Takes off everything harmful: damage over time, weakening buffs (_harmful), stun, root and
## slow, and what held the feet (SpellFx.bind_feet).
func clear_debuffs() -> void:
	for k in dots.keys():
		if not dots[k].heal:
			dots.erase(k)
	for k in buffs.keys():
		if _harmful(buffs[k]):
			buffs.erase(k)
	stun_until = 0.0
	root_until = 0.0
	slow_until = 0.0
	if body and is_instance_valid(body):
		for c in body.get_children():
			if c.is_in_group("bound_feet"):
				c.queue_free()


## Disease (a zombie's Infected Bite): a slow rot over DISEASE_TIME; while it lasts all healing
## and health coming back by itself do half.
const DISEASE_TIME := 15.0


func heal(amount: int) -> void:
	if dead or amount <= 0:
		return
	if dots.has("disease"):
		amount = maxi(1, amount / 2)
	var before := hp
	hp = mini(max_hp, hp + amount)
	if hp > before:
		healed.emit(hp - before)


func revive() -> void:
	dead = false
	hp = max_hp
	rage = 0.0
	absorb = 0
	energy = 100.0
	mana = max_mana
	buffs.clear()
	dots.clear()


func _process(dt: float) -> void:
	if dead:
		return
	var t := now()
	for k in buffs.keys():
		if t > float(buffs[k].until):
			buffs.erase(k)
	for k in dots.keys():
		var d: Dictionary = dots[k]
		if d.has("parts"):
			# Stacks with their own clocks (Deep Wounds): every one ticks its share when due.
			var due := 0
			var parts: Array = d.parts
			for pt: Dictionary in parts:
				if t >= float(pt.next):
					pt.next = float(pt.next) + TICK
					var n := int(pt.total) / int(pt.get("ticks", DEEP_TICKS))
					if int(pt.left) == 1:
						n = int(pt.total) - int(pt.dealt)            # the last tick: what is left
					pt.dealt = int(pt.dealt) + n
					pt.left = int(pt.left) - 1
					due += n
			d.parts = parts.filter(func(pt): return int(pt.left) > 0)
			d.stacks = (d.parts as Array).size()
			if due > 0:
				if not is_instance_valid(d.source):
					d.source = null
				ticking = true
				take_damage(due, false, d.source)
				ticking = false
				if dead:
					return
			if (d.parts as Array).is_empty():
				dots.erase(k)
			continue
		if t >= float(d.next):
			d.next = float(d.next) + TICK
			if d.heal:
				heal(d.amount)
			else:
				var amt: int = d.amount
				if poison_resist and k == "poison":
					amt = maxi(1, amt / 4)
				if d.get("dark", false):
					amt = maxi(1, roundi(amt * buff_mult("dark_taken")))      # (Mind Rot, as it is at this tick)
				ticking = true
				tick_dot = k
				if not is_instance_valid(d.source):
					d.source = null              # (its caster gone: a dungeon left, a zone unloaded)
				take_damage(amt, false, d.source)
				ticking = false
				tick_dot = ""
				if d.get("drain", false) and d.source and not d.source.dead:
					d.source.heal(d.amount)
				if d.get("dark", false) and d.source and not d.source.dead and d.source.has_buff("shadowform"):
					d.source.heal(maxi(1, roundi(amt * Player.SHADOWFORM_HEAL)))      # Shadow Form: a Dark tick heals its priest
				if dead:
					return
		if t > float(d.until):
			dots.erase(k)
			dot_ended.emit(k, d.source)
	if not in_combat():
		# Out of combat only: health regenerates 2% per second (warriors 4%), rage decays. In a
		# fight none comes back by itself, for the hero (in combat while anything is after him:
		# Player._combat_end_check) or a monster (while it chases: Enemy).
		if hp < max_hp:
			_regen += max_hp * 0.02 * regen_mult * (0.5 if dots.has("disease") else 1.0) * dt
			if _regen >= 1.0:
				hp = mini(max_hp, hp + int(_regen))
				_regen -= int(_regen)
		rage = maxf(0.0, rage - 2.0 * dt)
	if uses_energy:
		energy = minf(100.0, energy + 5.0 * dt)
	if uses_mana and t - last_cast > 5.0 and mana < max_mana:
		mana = minf(max_mana, mana + max_mana * 0.02 * (calm_regen if not in_combat() else 1.0) * dt)
