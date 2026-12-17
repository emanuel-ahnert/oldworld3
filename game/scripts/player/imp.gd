class_name Imp
extends Node3D
## Imp Swarm (warlock, level 12): a small fire imp, a third of the warlock's height (a
## generated model, MODELS), its hands burning like a flame-enchanted weapon (EnchantFx). It keeps
## near the warlock (a spot of its own round him), and throws Hex Bolts at the enemies fighting
## him (one may turn on it: it has 10% of his health); after LIFE s it goes up in a puff of fire.

const LIFE := 20.0
const SPEED := 6.5
const BOLT_EVERY := 2.5
const BOLT_POWER := 40.0           ## Hex Bolt's
const REACH := 30.0
const TRAIL := 9.0                 ## m from the warlock before it follows (it lags behind)
const HP_SHARE := 0.1              ## of the warlock's max health
const DRAW := 0.3                  ## chance an enemy it hits turns on it

var owner_player: Player
var stats: Combatant
var _foe: Enemy                     ## the enemy fighting it (Enemy.guard_foe: it must point back)
var _following := false
var _born := 0.0
var _spot := Vector3.ZERO           ## its place round the warlock (offset)
var _next_bolt := 0.0


static func summon(p: Player) -> Imp:
	var imp := Imp.new()
	imp.owner_player = p
	var a := randf() * TAU
	imp._spot = Vector3(cos(a), 0, sin(a)) * randf_range(1.5, 2.6)
	World.root.add_child(imp)
	var at := p.global_position + imp._spot
	imp.global_position = Vector3(at.x, World.height_at(at.x, at.z), at.z)
	SpellFx.impact(imp.global_position + Vector3(0, 0.3, 0), "Fire", 0.6)
	if OS.get_cmdline_user_args().has("--imp-log"):
		print("IMP summoned t=%.1f, warlock hp %d/%d, in combat %s" % [Combatant.now(), p.stats.hp, p.stats.max_hp, p.stats.in_combat()])     # test
	return imp


## The imp models (gen3d: SDXL + TRELLIS), one picked per imp, rigged and animated by
## tools/build_creatures.sh (creature_rig.py "biped": idle, walk, run, attack (the cast), hit).
const MODELS := ["res://assets/creatures/imp_a_rig.glb", "res://assets/creatures/imp_b_rig.glb", "res://assets/creatures/imp_c_rig.glb"]
static var _bag: Array = []          ## the models still to come this round (shuffled)
const HEIGHT := 0.66               ## m: a third of the warlock
const CAST_TIME := 0.9             ## s the cast clip plays; the bolt leaves at CAST_RELEASE
const CAST_RELEASE := 0.42

var _anim: AnimationPlayer
var _run_speed := 1.0              ## m/s of the run clip at this size
var _cast_until := 0.0
var _last := Vector3.ZERO
var _model: Node3D
var _bob := 0.0


func _ready() -> void:
	_born = Combatant.now()
	_next_bolt = _born + 0.8
	# Its own health, 10% of the warlock's; at none it goes up in smoke.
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
	stats.died.connect(func(_k: Combatant): vanish())
	if OS.get_cmdline_user_args().has("--imp-log"):
		stats.damaged.connect(func(amount: int, _c: bool, _s: Combatant): print("IMP hit %d, hp %d/%d" % [amount, stats.hp, stats.max_hp]))     # test
	# Dealt from a shuffled bag (all three before any comes again): picked at random, the same
	# model often came two or three times in a row and the others seemed gone.
	if _bag.is_empty():
		_bag = MODELS.duplicate()
		_bag.shuffle()
	var path: String = _bag.pop_back()
	if OS.get_cmdline_user_args().has("--imp-log"):
		print("IMP model ", path.get_file())     # test
	var model: Node3D = load(path).instantiate()
	add_child(model)
	_model = model
	# Scaled to HEIGHT (the rig stands on the origin, its middle over it); matte like the other
	# creatures.
	var box := _aabb(model)
	var k := HEIGHT / maxf(box.size.y, 0.01)
	model.scale = Vector3.ONE * k
	Enemy._matte(model, path)
	var js := FileAccess.get_file_as_string(path.get_basename() + ".json")
	var sp = JSON.parse_string(js) if js != "" else null
	_run_speed = float(sp.get("run", 1.7)) * k if sp is Dictionary else 1.1
	_anim = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for n in ["idle", "walk", "run"]:
		if _anim.has_animation(n):
			_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_anim.play("idle")
	# The burning hands: flames on the hand bones (they go where the hands go).
	var skel := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for bn in ["HandL", "HandR"]:
		if skel.find_bone(bn) < 0:
			continue
		var att := BoneAttachment3D.new()
		att.bone_name = bn
		skel.add_child(att)
		var fx := EnchantFx.make("flame", Vector3(0, -0.03, 0), Vector3(0, 0.09, 0))
		fx.scale = Vector3.ONE / k                    # (meters, not the model's units)
		att.add_child(fx)
	_last = global_position


func _aabb(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var b := mi.transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _process(dt: float) -> void:
	var t := Combatant.now()
	var p := owner_player
	# Its time is its own: it stays its LIFE s (a fight's end doesn't send it away).
	if p == null or not is_instance_valid(p) or p.stats.dead or t - _born > LIFE:
		vanish()
		return
	# Trailing the warlock: it stays where it is until he is TRAIL m off, then catches up to
	# its spot by him (standing still while it casts).
	var goal := p.global_position + _spot
	var d := goal - global_position
	d.y = 0.0
	var far := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
	if far > TRAIL:
		_following = true
	elif d.length() < 0.6:
		_following = false
	var casting := t < _cast_until
	var moving := _following and d.length() > 0.4 and not casting
	if moving:
		var step := d.normalized() * minf(d.length(), SPEED * (1.3 if far > TRAIL * 1.6 else 1.0) * dt)
		global_position += step
		rotation.y = lerp_angle(rotation.y, atan2(step.x, step.z), 1.0 - exp(-10.0 * dt))
	global_position.y = World.height_at(global_position.x, global_position.z)
	var v := Vector2(global_position.x - _last.x, global_position.z - _last.z).length() / maxf(dt, 1e-4)
	_last = global_position
	# Running, a light bob up and down with the steps (the rig keeps the feet planted: without it
	# they glided along, wooden).
	if v > 0.2 and not casting:
		_bob += dt * clampf(v * 4.0, 6.0, 16.0)
		_model.position.y = absf(sin(_bob)) * 0.035
	else:
		_model.position.y = lerpf(_model.position.y, 0.0, 1.0 - exp(-10.0 * dt))
	if not casting:
		if v > 0.2:
			# Walk when slow, run when fast; the clip's pace matches the ground covered.
			var clip := "run" if v > _run_speed * 0.8 else "walk"
			if _anim.current_animation != clip:
				_anim.play(clip, 0.15)
			_anim.speed_scale = clampf(v / (_run_speed if clip == "run" else _run_speed * 0.55), 0.6, 2.5)
		elif _anim.current_animation != "idle":
			_anim.speed_scale = 1.0
			_anim.play("idle", 0.2)
	# Hex Bolts at an enemy fighting the warlock (his target first): the cast clip, the bolt
	# leaving its hands as they thrust forward.
	if t >= _next_bolt and not casting:
		var e := _pick_foe()
		if e:
			_next_bolt = t + BOLT_EVERY
			_cast_until = t + CAST_TIME
			rotation.y = atan2(e.global_position.x - global_position.x, e.global_position.z - global_position.z)
			_anim.speed_scale = 1.0
			_anim.play("attack", 0.08)
			get_tree().create_timer(CAST_RELEASE).timeout.connect(func():
				if not is_instance_valid(self) or not is_instance_valid(e) or e.stats.dead:
					return
				var from := global_position + Vector3(0, HEIGHT * 0.6, 0) + global_basis.z * 0.25
				Projectile.spell(from, e, "Dark", func():
					if is_instance_valid(e) and not e.stats.dead and is_instance_valid(p):
						p._spell_hit(e, BOLT_POWER, "Dark", false)
						e.engage()
						# Now and then the struck enemy turns on the imp instead (never a boss: it
						# goes for the warlock himself).
						if is_instance_valid(self) and not stats.dead and e.rank != "boss" and e.guard_foe == null and _foe == null and randf() < DRAW:
							_foe = e
							e.turn_on_guard(self), 0.6)
				Audio.sfx("magic", -3.0, randf_range(1.3, 1.45)))   # (an imp's smaller, higher voice; at -10 it was lost under the fight)


## The enemy it has chosen: it keeps at it (whatever the warlock targets next) until that one
## dies, leaves the fight or gets out of reach; meanwhile, out of sight, it waits.
var _mark: Enemy


## Its enemy: the one it chose while that stays in the fight; else a new pick (one the warlock
## is casting at or targets in a fight first, else the nearest one after him), kept from then.
func _pick_foe() -> Enemy:
	var p := owner_player
	if is_instance_valid(_mark) and not _mark.stats.dead and _mark.visible \
			and _mark.state == Enemy.State.CHASE \
			and _mark.global_position.distance_to(global_position) < REACH:
		return _mark if p.in_sight(global_position + Vector3(0, 0.5, 0), _mark) and not World.smoke_blocks(global_position, _mark.global_position) else null
	_mark = _choose()
	return _mark


func _choose() -> Enemy:
	var p := owner_player
	var near := func(e: Enemy) -> bool:
		return is_instance_valid(e) and not e.stats.dead and e.visible \
			and e.global_position.distance_to(global_position) < REACH and p.in_sight(global_position + Vector3(0, 0.5, 0), e) \
			and not World.smoke_blocks(global_position, e.global_position)     # (Smoke Screen between: no bolt)
	var ok := func(e: Enemy) -> bool:
		return near.call(e) and e.state == Enemy.State.CHASE
	if p.target and near.call(p.target) and p.target.state == Enemy.State.CHASE:
		return p.target
	var best: Enemy = null
	for e in World.enemies:
		if ok.call(e) and (best == null or e.global_position.distance_to(global_position) < best.global_position.distance_to(global_position)):
			best = e
	return best


func vanish() -> void:
	if is_queued_for_deletion():
		return
	SpellFx.puff(global_position + Vector3(0, 0.3, 0), Color(1.0, 0.45, 0.1))
	queue_free()
