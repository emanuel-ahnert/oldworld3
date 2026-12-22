class_name EnchantFx
extends Node3D
## An enchanted weapon's look (Items.ENCHANTS, Humanoid.set_enchant), along its blade from
## `base` to `tip` (in the weapon's attachment space):
## - flame: small flames burning evenly along the blade, and a warm glow;
## - lightning: jagged sparks crawling along the blade, flickering, with a pale blue light;
## - poison: green drops bead on the blade, now and then one falls (subtle);
## - wind (Windfury Weapon): pale streaks of wind racing round the blade;
## - drain (Life Steal): a dark crimson haze clinging to the blade, red motes in it.

var kind := ""
var base := Vector3.ZERO
var tip := Vector3(0, 0.8, 0)
var _arcs: MeshInstance3D
var _light: OmniLight3D
var _winds: Array[ShaderMaterial] = []
var _next := 0.0
var glow := 1.0                    ## its light's strength (one in each hand: dimmer, they coloured the whole hero)
var _fall: CPUParticles3D          ## poison: the falling drops (hidden while the blade moves)
var _last := Vector3.INF
var _speed := 0.0                  ## m/s the blade moves, smoothed
var _still := 0.0                  ## s it has been still
static var _arc_mat: StandardMaterial3D


## The caster enchantments look like their melee kin (the Frost Orb has its own).
const LOOK := {"storm": "lightning", "ember": "flame", "shadow": "drain"}


static func make(p_kind: String, p_base: Vector3, p_tip: Vector3) -> EnchantFx:
	var fx := EnchantFx.new()
	fx.kind = LOOK.get(p_kind, p_kind)
	fx.base = p_base
	fx.tip = p_tip
	fx.name = "Enchant"
	fx._build()
	return fx


## n points along the blade, strayed up to `jit` m off its line (so the tongues wrap round it).
func _blade_points(n: int, jit := 0.0) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in n:
		var j := Vector3(randf_range(-jit, jit), randf_range(-jit, jit), randf_range(-jit, jit))
		pts.append(base.lerp(tip, (i + 0.5) / n) + j)
	return pts


func _build() -> void:
	var mid := base.lerp(tip, 0.55)
	match kind:
		"flame":
			# The flame stays on the blade (local: it moves with it), each tongue living long
			# enough to swell and die away softly, so standing still it burns evenly. (Tongues
			# left behind in the air, even short-lived ones, flew about like sparks when running
			# or swinging.)
			var core := DungeonEntrance.flames(0.25)
			core.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
			core.emission_points = _blade_points(28, 0.018)
			core.amount = 64
			core.lifetime = 0.42
			core.local_coords = true
			core.direction = Vector3.ZERO
			core.spread = 180.0
			core.gravity = Vector3.ZERO
			core.initial_velocity_min = 0.0
			core.initial_velocity_max = 0.06
			core.scale_amount_min = 0.85
			core.scale_amount_max = 1.15
			var swell := Curve.new()                # grows in, holds, shrinks: no popping
			swell.add_point(Vector2(0.0, 0.35))
			swell.add_point(Vector2(0.3, 1.0))
			swell.add_point(Vector2(1.0, 0.25))
			core.scale_amount_curve = swell
			core.color_ramp = _flame_ramp(0.5)
			add_child(core)
			_light = _glow(Color(1.0, 0.35, 0.15), 0.9, 3.0, mid)
		"wind":
			var along := tip - base
			for k in 3:
				# (sheaths of streaks as Whirlwind's, small, the outer ones fainter)
				var cyl := CylinderMesh.new()
				cyl.bottom_radius = 0.05 + 0.035 * k
				cyl.top_radius = 0.07 + 0.05 * k
				cyl.height = along.length() * (1.15 - 0.1 * k)
				cyl.cap_top = false
				cyl.cap_bottom = false
				cyl.radial_segments = 20
				cyl.rings = 3
				var wm := ShaderMaterial.new()
				wm.shader = load("res://shaders/whirl.gdshader")
				wm.set_shader_parameter("tint", Color(0.8, 0.96, 1.0, 1.0 - 0.2 * k))
				wm.set_shader_parameter("strength", 1.0)
				wm.set_shader_parameter("bands", 3.0)
				wm.set_shader_parameter("tilt", 1.3)
				wm.set_shader_parameter("seed", randf() * 100.0)
				cyl.material = wm
				var wi := MeshInstance3D.new()
				wi.mesh = cyl
				wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				wi.transform = Transform3D(Basis(Quaternion(Vector3.UP, along.normalized())), base.lerp(tip, 0.55))
				add_child(wi)
				_winds.append(wm)
			_light = _glow(Color(0.7, 0.92, 1.0), 0.4, 2.2, mid)
		"lightning":
			_arcs = MeshInstance3D.new()
			_arcs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_arcs.material_override = arc_material()
			add_child(_arcs)
			_light = _glow(Color(0.6, 0.8, 1.0), 0.7, 2.6, mid)
		"drain", "frost":
			# Frost (the Frost Orb): the same, a pale icy haze with white glints and a cold light.
			var frost := kind == "frost"
			# A dark crimson haze clinging to the blade (it moves with it), slowly curling and
			# fading, with a few brighter red motes in it, and a dim red light.
			var haze := CPUParticles3D.new()
			haze.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
			haze.emission_points = _blade_points(20, 0.02)
			haze.amount = 28
			haze.lifetime = 0.9
			haze.local_coords = true
			haze.direction = Vector3.ZERO
			haze.spread = 180.0
			haze.gravity = Vector3.ZERO
			haze.initial_velocity_min = 0.02
			haze.initial_velocity_max = 0.08
			haze.angular_velocity_min = -60.0
			haze.angular_velocity_max = 60.0
			haze.scale_amount_min = 0.7
			haze.scale_amount_max = 1.2
			var swell := Curve.new()
			swell.add_point(Vector2(0.0, 0.4))
			swell.add_point(Vector2(0.4, 1.0))
			swell.add_point(Vector2(1.0, 0.7))
			haze.scale_amount_curve = swell
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
			g.colors = PackedColorArray([Color(0.35, 0.02, 0.08, 0.0), Color(0.3, 0.02, 0.07, 0.55), Color(0.12, 0.0, 0.05, 0.0)]) if not frost \
				else PackedColorArray([Color(0.75, 0.9, 1.0, 0.0), Color(0.7, 0.88, 1.0, 0.4), Color(0.55, 0.75, 1.0, 0.0)])
			haze.color_ramp = g
			var q := QuadMesh.new()
			q.size = Vector2(0.09, 0.09)
			var hm := StandardMaterial3D.new()
			hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			hm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			hm.vertex_color_use_as_albedo = true
			hm.albedo_texture = SpellFx.glow_tex()
			q.material = hm
			haze.mesh = q
			add_child(haze)
			var motes := CPUParticles3D.new()
			motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
			motes.emission_points = _blade_points(16, 0.015)
			motes.amount = 12
			motes.lifetime = 0.7
			motes.local_coords = true
			motes.direction = Vector3.ZERO
			motes.spread = 180.0
			motes.gravity = Vector3.ZERO
			motes.initial_velocity_min = 0.0
			motes.initial_velocity_max = 0.05
			var mg := Gradient.new()
			mg.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
			mg.colors = PackedColorArray([Color(1.0, 0.15, 0.2, 0.0), Color(1.0, 0.12, 0.18, 0.9), Color(0.6, 0.0, 0.1, 0.0)]) if not frost \
				else PackedColorArray([Color(1, 1, 1, 0.0), Color(0.9, 0.97, 1.0, 0.95), Color(0.7, 0.85, 1.0, 0.0)])
			motes.color_ramp = mg
			var mq := QuadMesh.new()
			mq.size = Vector2(0.03, 0.03)
			var mm := StandardMaterial3D.new()
			mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			mm.vertex_color_use_as_albedo = true
			mm.albedo_texture = SpellFx.glow_tex()
			mq.material = mm
			motes.mesh = mq
			add_child(motes)
			_light = _glow(Color(0.8, 0.1, 0.2) if not frost else Color(0.6, 0.8, 1.0), 0.45, 2.2, mid)
		"poison":
			# Drops bead on the blade and swell there (local: they move with it), and now and
			# then one falls, gone again within half a second, so running or swinging leaves no
			# drops hanging about in the air behind.
			var cling := _drops(4, 1.8, true)
			var swell := Curve.new()
			swell.add_point(Vector2(0, 0.2))
			swell.add_point(Vector2(0.7, 1.0))
			swell.add_point(Vector2(1, 1.0))
			cling.scale_amount_curve = swell
			cling.color_ramp = _drop_ramp([0.0, 0.2, 0.85, 1.0], [0.0, 0.95, 0.95, 0.0])
			add_child(cling)
			var fall := _drops(2, 0.5, false)
			_fall = fall
			fall.direction = Vector3.DOWN
			fall.spread = 8.0
			fall.gravity = Vector3(0, -1.8, 0)
			fall.color_ramp = _drop_ramp([0.0, 0.6, 1.0], [0.95, 0.8, 0.0])
			add_child(fall)              # (no light: a green one tinted the whole body in the dark)


## Red-orange flame colours (the camp fire's came out white-yellow on a blade): fading in,
## then out, at most `alpha`.
static func _flame_ramp(alpha: float) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.4, 0.1, 0.0), Color(1.0, 0.3, 0.07, alpha), Color(0.65, 0.04, 0.0, 0.0)])
	return g


## Poison drops along the blade: `amount` alive over `life` s, local (on the blade) or not.
func _drops(amount: int, life: float, local: bool) -> CPUParticles3D:
	var d := CPUParticles3D.new()
	d.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	d.emission_points = _blade_points(6)
	d.amount = amount
	d.lifetime = life
	d.randomness = 1.0
	d.local_coords = local
	d.direction = Vector3.DOWN
	d.spread = 0.0
	d.gravity = Vector3.ZERO
	d.initial_velocity_min = 0.0
	d.initial_velocity_max = 0.02
	d.scale_amount_min = 0.6
	d.scale_amount_max = 1.0
	var s := SphereMesh.new()
	s.radius = 0.0098                    # (30% smaller than they were)
	s.height = 0.028
	s.radial_segments = 6
	s.rings = 3
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true                # (a faint glow only: brighter, it shone like a lamp)
	m.emission = Color(0.15, 0.4, 0.06)
	m.emission_energy_multiplier = 0.15
	m.roughness = 0.15
	s.material = m
	d.mesh = s
	return d


## Green, at these alphas at these points of a drop's life.
static func _drop_ramp(at: Array, alpha: Array) -> Gradient:
	var g := Gradient.new()
	var cols := PackedColorArray()
	for k in at.size():
		cols.append(Color(0.22, 0.5, 0.08, alpha[k]).lerp(Color(0.12, 0.32, 0.05, alpha[k]), float(at[k])))   # a dark venom green
	g.offsets = PackedFloat32Array(at)
	g.colors = cols
	return g


func _glow(c: Color, energy: float, r: float, at: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = r
	l.position = at
	l.shadow_enabled = false
	add_child(l)
	return l


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	if _fall:
		_fall_process(dt)
	var t := Time.get_ticks_msec() / 1000.0
	match kind:
		"flame":
			_light.light_energy = glow * (0.85 + 0.08 * sin(t * 7.0) * sin(t * 2.3))     # a slow, gentle waver
		"wind":
			for k in _winds.size():
				_winds[k].set_shader_parameter("turn", -t * (2.6 - 0.5 * k))
		"lightning":
			if t >= _next:
				# New sparks every few frames: one or two arcs between points of the blade, and
				# sometimes none (the flicker).
				_next = t + randf_range(0.05, 0.11)
				var on := randf() < 0.8
				_arcs.visible = on
				_light.light_energy = randf_range(0.5, 1.0) if on else 0.15
				if on:
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					for k in (1 if randf() < 0.5 else 2):
						var a := randf_range(0.0, 0.5)
						var b := clampf(a + randf_range(0.3, 0.6), 0.0, 1.0)
						add_bolt(st, base.lerp(tip, a), base.lerp(tip, b), 0.035, 0.007, 6)
					_arcs.mesh = st.commit()


## Poison: falling drops only while the blade is still. Once it moves (walking, a swing) they
## are gone at once (drops left in the air behind it flew about), and come back when it has
## been still a moment; the drops on the blade stay.
func _fall_process(dt: float) -> void:
	var p := global_position
	if _last != Vector3.INF and dt > 0.0:
		_speed = lerpf(_speed, p.distance_to(_last) / dt, 1.0 - exp(-12.0 * dt))
	_last = p
	if _speed > 0.8:
		_still = 0.0
		if _fall.visible:
			_fall.visible = false
			_fall.emitting = false
	else:
		_still += dt
		if not _fall.visible and _still > 0.4:
			_fall.visible = true
			_fall.restart()


## A jagged bolt from a to b as two crossed ribbons (seen from any side): `jag` how far its
## kinks stray, `width` its thickness, `segments` its kinks.
static func add_bolt(st: SurfaceTool, a: Vector3, b: Vector3, jag: float, width: float, segments: int) -> void:
	var d := (b - a)
	var side1 := d.cross(Vector3.UP if absf(d.normalized().y) < 0.9 else Vector3.RIGHT).normalized()
	var side2 := d.cross(side1).normalized()
	var pts: Array[Vector3] = [a]
	for i in range(1, segments):
		var f := float(i) / segments
		pts.append(a + d * f + side1 * randf_range(-jag, jag) + side2 * randf_range(-jag, jag))
	pts.append(b)
	for i in pts.size() - 1:
		for side in [side1, side2]:
			var w: Vector3 = side * width
			var p0 := pts[i]
			var p1 := pts[i + 1]
			for v in [p0 - w, p0 + w, p1 + w, p0 - w, p1 + w, p1 - w]:
				st.add_vertex(v)


static func arc_material() -> StandardMaterial3D:
	if _arc_mat == null:
		_arc_mat = StandardMaterial3D.new()
		_arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_arc_mat.albedo_color = Color(0.62, 0.82, 1.0)
		_arc_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_arc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_arc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return _arc_mat
