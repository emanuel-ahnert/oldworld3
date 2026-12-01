class_name MazePillar
extends Node3D
## A column in a Minotaur's chamber (MazeDecor; design/dungeons.md): when his Bull Rush ends in
## one (Enemy._rush_impact) it cracks, and he stands dazed; at the third blow it comes down,
## falling the way he ran, and whoever stands where it lands is hurt.

const HITS := 3
const FALL_TIME := 0.9

var height := 5.0
var hits := 0
var fallen := false
var _body: StaticBody3D
var _cracks: Array[MeshInstance3D] = []


static func make(h: float, yaw: float) -> MazePillar:
	var p := MazePillar.new()
	p.height = h
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MazeDecor.column(st, Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO), h)
	st.set_material(CryptDecor.prop_material())
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	p.add_child(mi)
	# Cracks, shown one by one: dark jagged lines down the shaft.
	for k in HITS - 1:
		var cs := SurfaceTool.new()
		cs.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a := yaw + k * 2.2 + 0.6
		var y := h * (0.35 + 0.2 * k)
		for s in 7:
			var a2 := a + (0.25 if s % 2 == 0 else -0.25) * 0.6
			var r := 0.24 + 0.08 * (y / h) + 0.012
			var xf := Transform3D(Basis(Vector3.UP, -a2), Vector3(cos(a2) * r, y, sin(a2) * r))
			CryptDecor.box(cs, xf, Vector3.ZERO, Vector3(0.03, 0.28, 0.025), Color(0.04, 0.02, 0.02))
			y -= 0.24
			a += 0.12
		cs.set_material(CryptDecor.prop_material())
		var cm := MeshInstance3D.new()
		cm.mesh = cs.commit()
		cm.visible = false
		p.add_child(cm)
		p._cracks.append(cm)
	p._body = StaticBody3D.new()
	p._body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 0.42
	cy.height = h
	shape.shape = cy
	shape.position.y = h * 0.5
	p._body.add_child(shape)
	p._body.set_meta("pillar", p)
	p.add_child(p._body)
	return p


## Struck by a charging Minotaur (`by`), running along `dir`.
func crash(by: Enemy, dir: Vector3) -> void:
	if fallen:
		return
	hits += 1
	_dust(1.2)
	Audio.sfx("stone_crash", 2.0)
	if hits < HITS:
		_cracks[hits - 1].visible = true
		var tw := create_tween()
		var tilt := Basis(Vector3.UP.cross(dir).normalized(), -0.035 * hits)
		tw.tween_property(self, "basis", tilt, 0.12)
		return
	_fall(by, dir)


func _fall(by: Enemy, dir: Vector3) -> void:
	fallen = true
	_body.queue_free()
	var axis := Vector3.UP.cross(dir).normalized()
	var start := basis
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void: basis = Basis(axis, -t * PI * 0.5 * 0.97) * start, 0.0, 1.0, FALL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: _landed(by, dir))


## Down: dust, and the hero hurt if he stood where it fell.
func _landed(by: Enemy, dir: Vector3) -> void:
	Audio.sfx("stone_crash", 4.0)
	var base := global_position
	var top := base + dir * height
	var at := base.lerp(top, 0.6)
	_dust(2.4, to_local(at))
	var p := World.player
	if p == null or p.stats.dead:
		return
	var q := p.global_position
	var ab := top - base
	var t := clampf((q - base).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var near := base + ab * t
	if Vector2(q.x - near.x, q.z - near.z).length() < 0.9 and t > 0.12:
		var src: Combatant = by.stats if by and is_instance_valid(by) else null
		if src:
			var r := src.roll_damage(p.stats, 70.0)
			p.stats.take_damage(r.amount, r.crit, src)
		World.float_text(q + Vector3(0, 2.2, 0), "Crushed", Color(0.9, 0.8, 0.65), 40, p)


static var _puff_tex: GradientTexture2D


## A soft round puff (white in the middle, clear at the rim).
static func _puff() -> GradientTexture2D:
	if _puff_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_puff_tex = GradientTexture2D.new()
		_puff_tex.gradient = g
		_puff_tex.fill = GradientTexture2D.FILL_RADIAL
		_puff_tex.fill_from = Vector2(0.5, 0.5)
		_puff_tex.fill_to = Vector2(0.5, 0.0)
		_puff_tex.width = 64
		_puff_tex.height = 64
	return _puff_tex


func _dust(size: float, at := Vector3.ZERO) -> void:
	var d := CPUParticles3D.new()
	d.one_shot = true
	d.emitting = true
	d.amount = 40
	d.lifetime = 1.4
	d.explosiveness = 0.9
	d.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	d.emission_sphere_radius = 0.5 * size
	d.direction = Vector3.UP
	d.spread = 80.0
	d.initial_velocity_min = 0.6
	d.initial_velocity_max = 2.2 * size
	d.gravity = Vector3(0, -1.5, 0)
	d.scale_amount_min = 0.5
	d.scale_amount_max = 1.4
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.7)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.56, 0.47, 0.5)
	m.albedo_texture = _puff()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	d.mesh = q
	get_parent().add_child(d)
	d.global_position = global_position + global_basis * at + Vector3(0, 1.0, 0)
	get_tree().create_timer(2.0, false).timeout.connect(d.queue_free)
