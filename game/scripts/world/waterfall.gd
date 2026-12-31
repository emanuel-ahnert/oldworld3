class_name Waterfall
extends Node3D
## Where a border's river springs from its massif (ZoneBorder.falls; design/world.md, 2.2): a stream in a
## notch high in the cliff (Terrain._carve_falls), sheets of water falling from its lip, the spray and
## mist over the pool and the roar. Each of the two zones builds its half of the water, up to the line; the
## spray and the sound are the lower one's.

const HALF_W := 4.6                  ## m: the stream's half width at the lip
const LIP_U := -4.4                  ## m from the cliff's foot (downstream) where the water leaves the rock
const G := 9.8
## Its sheets, back to front: m/s off the lip, width (of the stream's), how much it spreads by the pool
const SHEETS := [[2.0, 1.1, 1.2], [2.9, 0.95, 1.35], [3.7, 0.62, 1.5]]

static var _mat: ShaderMaterial


static func make(t: Terrain, side: int, bd: ZoneBorder, own: float) -> Waterfall:
	var w := Waterfall.new()
	w.name = "Waterfall%d" % side
	var pool := bd.lev[ZoneBorder.at(bd.falls_s + 4.0 * bd.down)]
	# (u m downstream of the cliff's foot, v m across from the line, on this zone's side of it)
	var at := func(u: float, v: float, y: float) -> Vector3:
		var p := t.border_point(side, bd.falls_s + u * bd.down, minf(v, 0.0) if own < 0.0 else maxf(v, 0.0))
		return Vector3(p.x, y, p.y)
	var foot: Vector3 = at.call(1.5, 0.0, pool)
	w.add_child(_stream(at, side, bd, own))
	w.add_child(_sheets(at, bd, pool, t._murk_at(foot)))
	if own < 0.0:
		w._spray(foot, bd, t._murk_at(foot))
	return w


## The stream down its notch to the lip.
static func _stream(at: Callable, side: int, bd: ZoneBorder, own: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var along := Vector2(0, bd.down) if side < 2 else Vector2(bd.down, 0)
	const ROWS := 16
	for i in ROWS + 1:
		var u := lerpf(-56.0, LIP_U, float(i) / ROWS)
		for k in 2:
			var v := own * (HALF_W + 1.4) * k
			st.set_uv(Vector2(1.1, 0.5 + 0.5 * k))
			st.set_uv2(along * 5.0)
			st.set_custom(0, Color(u, v, 0.0, 0.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(at.call(u, v, Terrain.falls_level(bd, u)))
		if i > 0:
			for q: int in [i * 2 - 2, i * 2 - 1, i * 2, i * 2 - 1, i * 2 + 1, i * 2]:
				st.add_index(q)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = Terrain.water_material("river")
	return mi


static func _sheets(at: Callable, bd: ZoneBorder, pool: float, murk: float) -> MeshInstance3D:
	const COLS := 12
	const ROWS := 18
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Terrain.falls_level(bd, LIP_U)
	var secs := sqrt(2.0 * (top - pool + 0.3) / G)
	var n := 0
	for si in SHEETS.size():
		var sh: Array = SHEETS[si]
		for i in ROWS + 1:
			var f := float(i) / ROWS
			var s := secs * f
			var wide := HALF_W * float(sh[1]) * lerpf(1.0, float(sh[2]), f)
			for c in COLS + 1:
				var x := c * 2.0 / COLS - 1.0
				# (bulging forward in its middle)
				var u := LIP_U + float(sh[0]) * s + 0.5 * (1.0 - x * x) * f
				var p: Vector3 = at.call(u, x * wide, top - 0.5 * G * s * s)
				# (cut off at the line between the zones: across it by where the vertex really lies)
				var real: Vector3 = at.call(u, 0.0, p.y)
				var v := p.distance_to(real) * (signf(x) if absf(x) > 0.01 else 0.0)
				st.set_uv(Vector2(clampf(v / wide, -1.0, 1.0), s))
				st.set_uv2(Vector2(float(si) + 1.0, f))
				st.set_normal(Vector3.UP)
				st.add_vertex(p)
			if i > 0:
				var b := n + i * (COLS + 1)
				for c in COLS:
					for q: int in [b + c - COLS - 1, b + c - COLS, b + c, b + c - COLS, b + c + 1, b + c]:
						st.add_index(q)
		n += (ROWS + 1) * (COLS + 1)
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/waterfall.gdshader")
		_mat.render_priority = 1               # (over the pool's surface)
		var nt := NoiseTexture2D.new()
		nt.width = 256
		nt.height = 256
		nt.seamless = true
		var fn := FastNoiseLite.new()
		fn.frequency = 0.03
		fn.fractal_octaves = 4
		nt.noise = fn
		_mat.set_shader_parameter("noise_tex", nt)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _mat
	mi.set_instance_shader_parameter("murk", murk)
	return mi


## Where it strikes the pool: spray thrown up, mist drifting off over the water, its roar.
func _spray(foot: Vector3, bd: ZoneBorder, murk: float) -> void:
	var c := Color(0.95, 0.98, 1.0).lerp(Color(0.55, 0.57, 0.52), murk)
	var high := bd.lip - foot.y
	var away := Vector3(0, 0, bd.down) if bd.vertical else Vector3(bd.down, 0, 0)
	var splash := SpellFx.particles(90, 1.0, 1.1, Color(c.r, c.g, c.b, 0.55), c, false, 40.0, Vector2(2.5, 6.0), Vector3(0, -9.0, 0), 1.0)
	var mist := SpellFx.particles(46, 5.0, 5.5, Color(c.r, c.g, c.b, 0.17), c, false, 60.0, Vector2(0.6, 1.9), Vector3(0, 0.12, 0) + away * 0.5, 1.0)
	var thrown := SpellFx.particles(40, 1.6, 0.9, Color(c.r, c.g, c.b, 0.4), c, false, 12.0, Vector2(1.0, 2.5), Vector3(0, -G * 0.8, 0), 1.0)
	for e: Array in [[splash, foot, Vector3(4.4, 0.3, 2.2)], [mist, foot + Vector3(0, 0.6, 0) + away * 2.0, Vector3(6.0, 0.6, 4.0)],
			[thrown, foot + Vector3(0, high * 0.6, 0) - away * 1.0, Vector3(3.6, high * 0.3, 0.8)]]:
		var p: GPUParticles3D = e[0]
		var ext: Vector3 = e[2]
		var pm := p.process_material as ParticleProcessMaterial
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = ext if bd.vertical else Vector3(ext.z, ext.y, ext.x)
		p.position = e[1]
		p.visibility_aabb = AABB(Vector3(-16, -high, -16), Vector3(32, high * 2.0, 32))
		p.visibility_range_end = 260.0
		p.preprocess = p.lifetime
		add_child(p)
	(thrown.process_material as ParticleProcessMaterial).direction = away
	var roar := AudioStreamPlayer3D.new()
	roar.stream = load("res://assets/audio/sounds/waterfall.wav")
	roar.bus = "SFX"
	roar.unit_size = 13.0
	roar.max_distance = 150.0
	roar.attenuation_filter_cutoff_hz = 3500.0
	roar.volume_db = -3.0
	roar.autoplay = true
	roar.position = foot + Vector3(0, 2.0, 0)
	add_child(roar)
