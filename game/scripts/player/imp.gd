class_name Imp
extends Node3D
## Demonic Mastery (warlock, level 12): a small fire imp, a third of the warlock's height (a
## generated model, MODELS), its hands burning like a flame-enchanted weapon (EnchantFx). It keeps
## near the warlock (a spot of its own round him), and throws Hex Bolts at the enemies fighting
## him; after LIFE s (or out of combat) it goes up in a puff of fire.

const LIFE := 20.0
const SPEED := 6.5
const BOLT_EVERY := 2.5
const BOLT_POWER := 40.0           ## Hex Bolt's
const REACH := 30.0

var owner_player: Player
var _born := 0.0
var _spot := Vector3.ZERO           ## its place round the warlock (offset)
var _next_bolt := 0.0
var _step := 0.0


static func summon(p: Player) -> Imp:
	var imp := Imp.new()
	imp.owner_player = p
	var a := randf() * TAU
	imp._spot = Vector3(cos(a), 0, sin(a)) * randf_range(1.5, 2.6)
	World.root.add_child(imp)
	var at := p.global_position + imp._spot
	imp.global_position = Vector3(at.x, World.height_at(at.x, at.z), at.z)
	SpellFx.impact(imp.global_position + Vector3(0, 0.3, 0), "Fire", 0.6)
	return imp


## The imp models (gen3d: SDXL + TRELLIS), one picked per imp. Static meshes: the walk is a
## waddle and a hop of the whole body, the throw a lunge.
const MODELS := ["res://assets/creatures/imp_a.glb", "res://assets/creatures/imp_b.glb", "res://assets/creatures/imp_c.glb"]
const HEIGHT := 0.66               ## m: a third of the warlock
static var _hands := {}            ## model path -> [left, right] hand points (model space, scaled)

var _body: Node3D


func _ready() -> void:
	_born = Combatant.now()
	_next_bolt = _born + 0.8
	var path: String = MODELS[randi() % MODELS.size()]
	var model: Node3D = load(path).instantiate()
	_body = Node3D.new()
	add_child(_body)
	_body.add_child(model)
	# Scaled to HEIGHT, feet on the ground, centred; matte like the other creatures.
	var box := _aabb(model)
	var k := HEIGHT / maxf(box.size.y, 0.01)
	model.scale = Vector3.ONE * k
	model.position = Vector3(-box.get_center().x * k, -box.position.y * k, -box.get_center().z * k)
	Enemy._matte(model, path)
	# The burning hands where its claws are: the outermost points left and right at arm height.
	if not _hands.has(path):
		_hands[path] = _find_hands(model, box)
	for hp: Vector3 in _hands[path]:
		var hand := Node3D.new()
		hand.position = model.position + hp * k
		_body.add_child(hand)
		hand.add_child(EnchantFx.make("flame", Vector3(0, -0.03, 0), Vector3(0, 0.09, 0)))


func _aabb(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var b := mi.transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## The model's hands: of the vertices between a third and three quarters of its height, the
## farthest out to each side (model space).
static func _find_hands(n: Node3D, box: AABB) -> Array:
	var best := [Vector3.ZERO, Vector3.ZERO]
	var bx := [INF, -INF]
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for si in mi.mesh.get_surface_count():
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for v0 in verts:
				var v: Vector3 = mi.transform * v0
				var h := (v.y - box.position.y) / box.size.y
				if h < 0.3 or h > 0.75:
					continue
				if v.x < bx[0]:
					bx[0] = v.x
					best[0] = v
				if v.x > bx[1]:
					bx[1] = v.x
					best[1] = v
	return best


func _process(dt: float) -> void:
	var t := Combatant.now()
	var p := owner_player
	if p == null or not is_instance_valid(p) or p.stats.dead or t - _born > LIFE or not p.stats.in_combat():
		vanish()
		return
	# Keep to its spot by the warlock.
	var goal := p.global_position + _spot
	var d := goal - global_position
	d.y = 0.0
	var moving := d.length() > 0.4
	if moving:
		var step := d.normalized() * minf(d.length(), SPEED * dt)
		global_position += step
		rotation.y = lerp_angle(rotation.y, atan2(step.x, step.z), 1.0 - exp(-10.0 * dt))
	global_position.y = World.height_at(global_position.x, global_position.z)
	# A waddle and a hop while it walks, breathing while it stands.
	_step += dt * (11.0 if moving else 2.0)
	if moving:
		_body.rotation.z = sin(_step) * 0.14
		_body.position.y = absf(sin(_step)) * 0.06
		_body.scale = Vector3.ONE
	else:
		_body.rotation.z = lerpf(_body.rotation.z, 0.0, 1.0 - exp(-8.0 * dt))
		_body.position.y = 0.0
		_body.scale = Vector3(1.0, 1.0 + 0.03 * sin(_step), 1.0)
	# Hex Bolts at an enemy fighting the warlock (his target first).
	if t >= _next_bolt:
		var e := _foe()
		if e:
			_next_bolt = t + BOLT_EVERY
			rotation.y = atan2(e.global_position.x - global_position.x, e.global_position.z - global_position.z)
			# The throw: a lunge forward and back.
			var tw := create_tween()
			tw.tween_property(_body, "rotation:x", 0.45, 0.12)
			tw.tween_property(_body, "rotation:x", 0.0, 0.25)
			var from := global_position + Vector3(0, 0.5, 0)
			Projectile.spell(from, e, "Dark", func():
				if is_instance_valid(e) and not e.stats.dead and is_instance_valid(p):
					p._spell_hit(e, BOLT_POWER, "Dark", false)
					e.engage(), 0.6)
			Audio.sfx("magic", -10.0)


## An enemy fighting the warlock (chasing him) within reach and in sight: his target first,
## else the nearest.
func _foe() -> Enemy:
	var p := owner_player
	var ok := func(e: Enemy) -> bool:
		return is_instance_valid(e) and not e.stats.dead and e.state == Enemy.State.CHASE and e.visible \
			and e.global_position.distance_to(global_position) < REACH and p.in_sight(global_position + Vector3(0, 0.5, 0), e)
	if p.target and ok.call(p.target):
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
