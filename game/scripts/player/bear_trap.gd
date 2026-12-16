class_name BearTrap
extends Node3D
## Bear Trap (hunter, level 4): steel jaws set on the ground at the hunter's feet. Armed after
## ARM s, it waits LIFE s for the first enemy to step in: rooted for Player.BEAR_TRAP_TIME s,
## bleeding the while (two ticks of a Physical hit of the ability's power, rolled when it
## springs), and in the fight. One trap at a time: a new one takes the old one's place.

const ARM := 0.5
const LIFE := 60.0
const REACH := 1.5             ## m from the trap's middle (plus the enemy's own radius) that springs it

var hunter: Player
var power := 60.0
var _set_at := 0.0
var _teeth: Array = []


static func place(p: Player, at: Vector3, strength: float) -> BearTrap:
	var t := BearTrap.new()
	t.hunter = p
	t.power = strength
	p.get_parent().add_child(t)
	t.global_position = at
	t.rotation.y = randf() * TAU
	return t


func _ready() -> void:
	_set_at = Combatant.now()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.5, 0.5, 0.53)
	steel.metallic = 0.6
	steel.roughness = 0.4
	var r := 0.4
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.035
	tm.outer_radius = r + 0.035
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = steel
	ring.position.y = 0.04
	add_child(ring)
	# The pressure plate in the middle and the chain staked beside it.
	var plate := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.18
	cm.height = 0.03
	cm.radial_segments = 12
	plate.mesh = cm
	plate.material_override = steel
	plate.position.y = 0.03
	add_child(plate)
	for side: float in [-1.0, 1.0]:
		for i in 7:
			var a := (PI * (i + 0.5) / 7.0) * side
			var out := Vector3(cos(a), 0, sin(a))
			var tooth := SpellFx.shard(Color(0.6, 0.6, 0.62), 0.3, 0.045, 4, 0.2, 1.0)
			for mi: MeshInstance3D in tooth.find_children("*", "MeshInstance3D", true, false):
				mi.material_override = steel
			tooth.position = out * r + Vector3(0, 0.04, 0)
			tooth.basis = Basis.looking_at(out, Vector3.UP)        # lying open, pointing out
			add_child(tooth)
			_teeth.append(tooth)
	# Set down: a quick drop into place.
	scale = Vector3.ONE * 0.6
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _physics_process(_dt: float) -> void:
	var t := Combatant.now()
	if not is_instance_valid(hunter) or t - _set_at > LIFE:
		_fade()
		return
	if t - _set_at < ARM:
		return
	for e: Enemy in World.enemies:
		if not is_instance_valid(e) or e.stats.dead or not e.visible or e.controller != null or e.is_sheep():
			continue
		var d := e.global_position - global_position
		if absf(d.y) > 1.5:
			continue
		d.y = 0.0
		if d.length() <= REACH + float(e.data.get("radius", 0.5)):
			_spring(e)
			return


## Snaps shut on `e`: its legs held, its blood let, and it turns on the hunter.
func _spring(e: Enemy) -> void:
	var bt := hunter.stats.roll_damage(e.stats, power, false)
	e.stats.root(Player.BEAR_TRAP_TIME, "Bear Trap")
	e.stats.add_dot_amount("bear_trap", int(Player.BEAR_TRAP_TIME / Combatant.TICK), bt.amount, hunter.stats)
	SpellFx.bind_feet(e, Player.BEAR_TRAP_TIME, "trap", e.foot_size())
	Audio.hit("arrow", true, 0.0, e.surface())
	e.engage()
	queue_free()


func _fade() -> void:
	set_physics_process(false)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.3)
	tw.tween_callback(queue_free)
