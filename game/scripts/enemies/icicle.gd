class_name Icicle
extends Node3D
## The Frost Giant Jarl's Avalanche (design/dungeons.md): a frosted ring grows on the floor where
## an icicle will fall, then it drops from the vault and shatters; the hero under it (1.3 m) takes
## a heavy Ice hit and is frozen solid (stunned) for FREEZE s: the ring is the warning, step out.

const RADIUS := 1.3
const FALL := 0.22
const FREEZE := 2.0

var source: Enemy
var _warn := 1.6
var _t := 0.0
var _mark: MeshInstance3D
var _ice: MeshInstance3D
var _hit := false

static var _mark_mat: StandardMaterial3D
static var _ice_mat: StandardMaterial3D


static func drop(p_source: Enemy, at: Vector3, warn: float) -> void:
	var n := Icicle.new()
	n.source = p_source
	n._warn = warn
	World.root.add_child(n)
	n.global_position = at
	n._make()


func _make() -> void:
	if _mark_mat == null:
		_mark_mat = StandardMaterial3D.new()
		_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mark_mat.albedo_color = Color(0.6, 0.85, 1.0, 0.35)
		_ice_mat = StandardMaterial3D.new()
		_ice_mat.albedo_color = Color(0.75, 0.9, 1.0)
		_ice_mat.roughness = 0.08
		_ice_mat.emission_enabled = true
		_ice_mat.emission = Color(0.25, 0.45, 0.7)
	_mark = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = RADIUS
	cm.bottom_radius = RADIUS
	cm.height = 0.02
	cm.radial_segments = 24
	cm.rings = 1
	_mark.mesh = cm
	_mark.material_override = _mark_mat
	_mark.position.y = 0.06
	_mark.scale = Vector3(0.2, 1, 0.2)
	add_child(_mark)
	_ice = MeshInstance3D.new()
	var ic := CylinderMesh.new()
	ic.top_radius = 0.32
	ic.bottom_radius = 0.0
	ic.height = 1.6
	ic.radial_segments = 6
	ic.rings = 1
	_ice.mesh = ic
	_ice.material_override = _ice_mat
	_ice.position.y = 5.0
	_ice.visible = false
	add_child(_ice)


func _process(dt: float) -> void:
	_t += dt
	var k := clampf(_t / _warn, 0.0, 1.0)
	_mark.scale = Vector3(0.2 + 0.8 * k, 1, 0.2 + 0.8 * k)
	if _t < _warn - FALL:
		return
	_ice.visible = true
	var f := clampf((_t - (_warn - FALL)) / FALL, 0.0, 1.0)
	_ice.position.y = lerpf(5.0, 0.8, f * f)
	if f >= 1.0 and not _hit:
		_hit = true
		_shatter()
		var p := World.player
		if p and not p.stats.dead and source and is_instance_valid(source) and not source.stats.dead:
			var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
			if d < RADIUS and absf(p.global_position.y - global_position.y) < 2.5:
				var r := source.stats.roll_damage_elem(p.stats, 60.0, "Ice")
				p.stats.take_damage(r.amount, r.crit, source.stats)
				p.stats.stun(FREEZE, "Frozen Solid")
		_ice.visible = false
		_mark.visible = false
		get_tree().create_timer(0.8, false).timeout.connect(queue_free)


func _shatter() -> void:
	var s := CPUParticles3D.new()
	s.one_shot = true
	s.amount = 26
	s.lifetime = 0.7
	s.explosiveness = 1.0
	s.direction = Vector3.UP
	s.spread = 70.0
	s.initial_velocity_min = 2.0
	s.initial_velocity_max = 4.5
	s.gravity = Vector3(0, -14, 0)
	s.scale_amount_min = 0.5
	s.scale_amount_max = 1.2
	var b := BoxMesh.new()
	b.size = Vector3(0.08, 0.12, 0.06)
	b.material = _ice_mat
	s.mesh = b
	s.position.y = 0.3
	add_child(s)
	s.emitting = true
	Audio.sfx("crit", -8.0)
