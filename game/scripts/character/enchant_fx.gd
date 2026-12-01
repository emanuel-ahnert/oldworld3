class_name EnchantFx
extends Node3D
## An enchanted weapon's look (Items.ENCHANTS, Humanoid.set_enchant), along its blade from
## `base` to `tip` (in the weapon's attachment space):
## - flame: small flames licking up from the blade, left behind in the air as it swings, and a
##   warm glow;
## - lightning: jagged sparks crawling along the blade, flickering, with a pale blue light;
## - poison: now and then a green drop runs off the blade and falls (subtle).

var kind := ""
var base := Vector3.ZERO
var tip := Vector3(0, 0.8, 0)
var _arcs: MeshInstance3D
var _light: OmniLight3D
var _next := 0.0
static var _arc_mat: StandardMaterial3D


static func make(p_kind: String, p_base: Vector3, p_tip: Vector3) -> EnchantFx:
	var fx := EnchantFx.new()
	fx.kind = p_kind
	fx.base = p_base
	fx.tip = p_tip
	fx.name = "Enchant"
	fx._build()
	return fx


func _blade_points(n: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in n:
		pts.append(base.lerp(tip, (i + 0.5) / n))
	return pts


func _build() -> void:
	var mid := base.lerp(tip, 0.55)
	match kind:
		"flame":
			var f := DungeonEntrance.flames(0.147)          # (0.42 at first, halved, then -30%: small, red flames)
			f.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
			f.emission_points = _blade_points(10)
			f.amount = 34
			f.lifetime = 0.158                 # (0.45 at first, halved, then -30%: a short trail when moving)
			f.local_coords = false            # left behind in the air when the blade swings
			f.initial_velocity_min = 0.15
			f.initial_velocity_max = 0.45
			var grad := Gradient.new()             # (the camp fire's colours came out white-yellow on a blade)
			grad.set_color(0, Color(1.0, 0.36, 0.1, 1.0))
			grad.set_color(1, Color(0.7, 0.05, 0.0, 0.0))
			f.color_ramp = grad
			add_child(f)
			_light = _glow(Color(1.0, 0.35, 0.15), 0.9, 3.0, mid)
		"lightning":
			_arcs = MeshInstance3D.new()
			_arcs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_arcs.material_override = arc_material()
			add_child(_arcs)
			_light = _glow(Color(0.6, 0.8, 1.0), 0.7, 2.6, mid)
		"poison":
			var d := CPUParticles3D.new()
			d.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
			d.emission_points = _blade_points(6)
			# Half as many drops and half as fast as at first (5 per 1.1 s, gravity 5.5): the
			# same 5 alive over twice the lifetime is half the rate.
			d.amount = 5
			d.lifetime = 2.2
			d.randomness = 1.0
			d.explosiveness = 0.0
			d.local_coords = false
			d.direction = Vector3.DOWN
			d.spread = 8.0
			d.gravity = Vector3(0, -2.75, 0)
			d.initial_velocity_min = 0.0
			d.initial_velocity_max = 0.04
			d.scale_amount_min = 0.6
			d.scale_amount_max = 1.0
			var curve := Curve.new()                # a drop swells on the edge, then falls
			curve.add_point(Vector2(0, 0.3))
			curve.add_point(Vector2(0.25, 1.0))
			curve.add_point(Vector2(1, 0.8))
			d.scale_amount_curve = curve
			var grad := Gradient.new()
			grad.set_color(0, Color(0.45, 0.95, 0.2, 0.95))
			grad.set_color(1, Color(0.25, 0.6, 0.1, 0.0))
			d.color_ramp = grad
			var s := SphereMesh.new()
			s.radius = 0.014
			s.height = 0.04
			s.radial_segments = 6
			s.rings = 3
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.emission_enabled = true
			m.emission = Color(0.25, 0.7, 0.1)
			m.emission_energy_multiplier = 0.6
			m.roughness = 0.15
			s.material = m
			d.mesh = s
			add_child(d)              # (no light: a green one tinted the whole body in the dark)


func _glow(c: Color, energy: float, r: float, at: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = r
	l.position = at
	l.shadow_enabled = false
	add_child(l)
	return l


func _process(_dt: float) -> void:
	if not is_visible_in_tree():
		return
	var t := Time.get_ticks_msec() / 1000.0
	match kind:
		"flame":
			_light.light_energy = 0.8 + 0.25 * sin(t * 13.0) * sin(t * 5.1)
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
