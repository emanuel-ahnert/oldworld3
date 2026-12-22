class_name Totem
extends Node3D
## A shaman's totem (AbilityText.TOTEMS). There is a slot for each school (SCHOOLS); every slotted one rises
## from the ground by itself when a fight starts, at a random spot within SPOT m of him
## (Player._totem_process), and stays until the fight ends; destroyed, it rises again BACK s later (it has HP_SHARE
## of his health; an enemy near it, or struck by its fire, may turn on it: Enemy.guard_foe).
## So at most four stand at a time, one of each school.

const SCHOOLS := ["earth", "air", "fire", "water"]     ## the totem slots, in this order
const HP_SHARE := 0.1              ## of the shaman's max health
const BACK := 5.0                  ## s after it was destroyed it rises again (while the fight lasts)
const SPOT := 5.0                  ## m from him at most
const TICK := 2.0                  ## s between fire bolts, and between ticks of health and mana
const BOLT_POWER := 30.0
const BOLT_REACH := 30.0
const RESTORE := 0.02              ## of max health or mana a tick
const BIND_REACH := 20.0
const BIND_SLOW := 0.5             ## their speed
const BIND_SWING := 0.8            ## their attack speed
const BIND_NAME := "Earthbind Totem"
const DRAW_NEAR := 6.0             ## an enemy this near may turn on it...
const DRAW := 0.05                 ## ... with this chance a tick
const DRAW_HIT := 0.1              ## ... and one its fire bolt strikes with this
const HEIGHT := 0.69               ## m, 3 cm of it in the ground
const RISE := 0.35                 ## s it takes to come up

## name -> school, model, the look's element (SpellFx) and what it gives the shaman while it
## stands (a buff under its icon's name; empty: only shown).
const KINDS := {
	"Strength of Earth Totem": {"school": "earth", "model": "strength_of_earth", "tall": 0.61, "element": "Physical", "color": Color(0.8, 0.55, 0.28), "buff": {"melee": 1.2}},
	"Earthbind Totem": {"school": "earth", "model": "earthbind", "tall": 0.61, "element": "Nature", "color": Color(0.45, 0.6, 0.25), "buff": {}},
	"Grace of Air Totem": {"school": "air", "model": "grace_of_air", "element": "Air", "color": Color(0.75, 0.9, 1.0), "buff": {"attack_speed": 1.25}},
	"Wrath of Air Totem": {"school": "air", "model": "wrath_of_air", "element": "Air", "color": Color(0.65, 0.5, 1.0), "buff": {"spell": 1.2}},
	"Flame Totem": {"school": "fire", "model": "wrath", "element": "Fire", "color": Color(1.0, 0.45, 0.12), "buff": {}},
	"Mana Spring Totem": {"school": "water", "model": "mana_spring", "element": "Water", "color": Color(0.25, 0.55, 1.0), "buff": {}},
	"Healing Stream Totem": {"school": "water", "model": "healing", "element": "Water", "color": Color(0.3, 0.95, 0.6), "buff": {}},
}

var kind := ""
var owner_player: Player
var stats: Combatant
var _foe: Enemy                     ## the enemy fighting it (Enemy.guard_foe: it must point back)
var _next := 0.0
var _bind_at := 0.0
var _model: Node3D


## The school of a totem ("" not one), and the slot that is its school's (-1).
static func school(totem: String) -> String:
	return String(KINDS[totem].school) if KINDS.has(totem) else ""


static func slot_of(totem: String) -> int:
	return SCHOOLS.find(school(totem))


static func place(p: Player, p_kind: String, at: Vector3) -> Totem:
	var n := Totem.new()
	n.kind = p_kind
	n.owner_player = p
	World.root.add_child(n)
	n.global_position = at
	n.rotation.y = atan2(p.global_position.x - at.x, p.global_position.z - at.z)      # facing him
	if OS.get_cmdline_user_args().has("--totem-log"):
		print("TOTEM %s up t=%.1f, %.1f m off, hp %d (his %d)" % [p_kind, Combatant.now(), at.distance_to(p.global_position), n.stats.max_hp, p.stats.max_hp])     # test
	return n


func _ready() -> void:
	var look: Dictionary = KINDS[kind]
	var ps := owner_player.stats
	stats = Combatant.new()
	stats.body = self
	stats.level = ps.level
	stats.max_hp = maxi(1, roundi(ps.max_hp * HP_SHARE))
	stats.hp = stats.max_hp
	stats.defense = ps.defense
	stats.resistance = ps.resistance
	add_child(stats)
	stats.damaged.connect(func(amount: int, _crit: bool, _src: Combatant):
		World.float_text(global_position + Vector3(0, HEIGHT + 0.3, 0), str(amount), Color(1, 0.4, 0.3), 32, self))
	stats.died.connect(func(_k: Combatant):
		if is_instance_valid(owner_player):
			owner_player._totem_back[kind] = Combatant.now() + BACK
		vanish())
	var path := "res://assets/props/totem_%s.glb" % look.model
	_model = load(path).instantiate()
	var box := Placement._aabb(_model)
	var k := float(look.get("tall", HEIGHT)) / maxf(box.size.y, 0.01)      # (the stout ones lower)
	_model.scale = Vector3.ONE * k
	add_child(_model)
	var foot := -box.position.y * k - 0.03            # (its foot a little in the ground)
	_model.position.y = foot - HEIGHT
	create_tween().tween_property(_model, "position:y", foot, RISE).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	# Its school: a rune on the ground and a few motes rising round it; the fire totem burns.
	var c: Color = look.color
	add_child(SpellFx.rune(c, 0.38, 0.1, 0.4))
	if look.school == "fire":
		add_child(EnchantFx.make("flame", Vector3(0, HEIGHT * 0.8, 0), Vector3(0, HEIGHT + 0.1, 0)))
	else:
		var motes := SpellFx.particles(14, 1.5, 0.045, c, c, true, 25.0, Vector2(0.15, 0.35), Vector3.ZERO, 0.18)
		motes.position.y = 0.1
		add_child(motes)
	_next = Combatant.now() + (0.8 if look.school == "fire" else TICK)
	ps.add_buff(Icons.id_of(kind), 3600.0, look.buff)


func _process(_dt: float) -> void:
	var p := owner_player
	if not is_instance_valid(p) or p.stats.dead:
		vanish()
		return
	var t := Combatant.now()
	if kind == BIND_NAME and t >= _bind_at:
		_bind_at = t + 0.5
		_bind()
	if t < _next:
		return
	_next = t + TICK
	match kind:
		"Flame Totem":
			_bolt()
		"Mana Spring Totem":
			p.stats.mana = minf(p.stats.max_mana, p.stats.mana + p.stats.max_mana * RESTORE)
		"Healing Stream Totem":
			p.stats.heal(maxi(1, roundi(p.stats.max_hp * RESTORE)))
	for e: Enemy in World.enemies:
		if _in_fight(e, DRAW_NEAR) and randf() < DRAW:
			_draw(e)
			break


## Living, fighting on the other side and within `reach` m.
func _in_fight(e: Enemy, reach: float) -> bool:
	return is_instance_valid(e) and not e.stats.dead and e.visible and e.controller == null and e.state == Enemy.State.CHASE \
		and e.global_position.distance_to(global_position) < reach


## Now and then an enemy turns on the totem instead (never a boss: it goes for him himself).
func _draw(e: Enemy) -> void:
	if stats.dead or e.rank == "boss" or e.guard_foe != null or is_instance_valid(_foe) and _foe.guard_foe == self:
		return
	_foe = e
	e.turn_on_guard(self)
	if OS.get_cmdline_user_args().has("--totem-log"):
		print("TOTEM %s drew %s" % [kind, e.kind])     # test


## Earthbind: every enemy within BIND_REACH m (not the beasts minding their own business) slowed
## and swinging slower, renewed twice a second. A slow as strong from elsewhere (Frost Shock)
## keeps its own time.
func _bind() -> void:
	var t := Combatant.now()
	for e: Enemy in World.enemies:
		if not is_instance_valid(e) or e.stats.dead or not e.visible or e.controller != null \
				or (e.state != Enemy.State.CHASE and e.data.behavior == "defensive") \
				or e.global_position.distance_to(global_position) > BIND_REACH:
			continue
		var s := e.stats
		s.add_buff("earthbind_totem", 1.5, {"attack_speed": BIND_SWING})
		if t >= s.slow_until or s.slow_name == BIND_NAME or s.slow_factor > BIND_SLOW:
			s.slow(1.5, BIND_SLOW, BIND_NAME)


## The fire totem: a bolt at his target if that one fights him, else at the nearest that does.
func _bolt() -> void:
	var p := owner_player
	var from := global_position + Vector3(0, HEIGHT, 0)
	var best: Enemy = null
	for e: Enemy in World.enemies:
		if not _in_fight(e, BOLT_REACH) or e.is_sheep() or not p.in_sight(global_position + Vector3(0, 0.3, 0), e) \
				or World.smoke_blocks(global_position, e.global_position):
			continue
		if e == p.target:
			best = e
			break
		if best == null or e.global_position.distance_to(global_position) < best.global_position.distance_to(global_position):
			best = e
	if best == null:
		return
	Projectile.spell(from, best, "Fire", func():
		if is_instance_valid(best) and not best.stats.dead and is_instance_valid(p):
			p._spell_hit(best, BOLT_POWER, "Fire", false)
			if OS.get_cmdline_user_args().has("--totem-log"):
				print("TOTEM fire bolt hit %s for %d t=%.1f" % [best.kind, best.stats.hp_before_hit - best.stats.hp, Combatant.now()])     # test
			if is_instance_valid(self) and randf() < DRAW_HIT:
				_draw(best), 0.7)
	Audio.sfx("magic", -10.0, randf_range(1.1, 1.2))


## Destroyed, or the fight over: what it gave goes with it.
func vanish() -> void:
	if is_queued_for_deletion():
		return
	if is_instance_valid(owner_player):
		owner_player.stats.buffs.erase(Icons.id_of(kind))
	SpellFx.puff(global_position + Vector3(0, 0.3, 0), KINDS[kind].color)
	if OS.get_cmdline_user_args().has("--totem-log"):
		print("TOTEM %s gone t=%.1f, hp %d" % [kind, Combatant.now(), stats.hp])     # test
	queue_free()
