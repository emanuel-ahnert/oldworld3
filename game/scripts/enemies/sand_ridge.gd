class_name SandRidge
extends MeshInstance3D
## The ridge the sandworm pushes up as it runs under the sand: sections across its way, each on the
## ground as it lies there, swelling at the front and settling behind; and the heap round the hole
## where it stands out of the sand. Both in the land's own ground material, so they are the same sand.

const EVERY := 0.9                   ## m between sections
const ACROSS := 11
const HALF := 3.1                    ## m either side
const HIGH := 1.25
const SETTLE := 5.5                  ## s until the sand has sunk back
const FRONT := 3.4                   ## m behind the tip where it is highest

var _sec: Array = []                 ## {at, x, y: heights across, born, d: m along}, oldest first
var _d := 0.0
var _last := Vector3.INF
var _dust: GPUParticles3D
var _clods: GPUParticles3D
var running := false
var _frame := 0


## The land's ground a little darker: sand just turned up from below.
static func fresh(terrain: Terrain) -> ShaderMaterial:
	if not terrain.has_meta("fresh_sand"):
		var m: ShaderMaterial = terrain.material.duplicate()
		m.set_shader_parameter("grass_tint", Color(0.55, 0.38, 0.2, 0.3))
		m.set_shader_parameter("rock_k", 0.0)                 # (steep, it is still sand)
		terrain.set_meta("fresh_sand", m)
	return terrain.get_meta("fresh_sand")


static func make(terrain: Terrain) -> SandRidge:
	var r := SandRidge.new()
	r.material_override = fresh(terrain)
	r.mesh = ArrayMesh.new()
	r.top_level = true
	return r


func _ready() -> void:
	custom_aabb = AABB(Vector3(-1e5, -1e4, -1e5), Vector3(2e5, 2e4, 2e5))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	global_transform = Transform3D.IDENTITY
	var c := Color(0.68, 0.53, 0.34)
	_dust = SpellFx.particles(70, 1.7, 2.2, Color(c, 0.34), c, false, 45.0, Vector2(0.6, 2.0), Vector3(0, -0.5, 0), 1.3)
	add_child(_dust)
	_clods = SpellFx.particles(60, 0.8, 0.3, Color(0.62, 0.47, 0.3), Color(0.62, 0.47, 0.3), false, 40.0, Vector2(2.0, 4.5), Vector3(0, -11.0, 0), 1.1)
	add_child(_clods)
	_dust.emitting = false
	_clods.emitting = false


## The front of the ridge is now at `p` (world).
func advance(p: Vector3) -> void:
	if _last != Vector3.INF and _last.distance_to(p) > 12.0:
		_sec.clear()                       # (a new run elsewhere)
		_last = Vector3.INF
	if _last == Vector3.INF:
		_last = p
	var step := Vector2(p.x - _last.x, p.z - _last.z)
	if step.length() >= EVERY:
		_d += step.length()
		var side := Vector3(-step.y, 0, step.x).normalized()
		var ys := PackedFloat32Array()
		for j in ACROSS:
			var q := p + side * HALF * (-1.0 + 2.0 * j / (ACROSS - 1))
			ys.append(World.height_at(q.x, q.z))
		_sec.append({"at": p, "side": side, "y": ys, "born": Combatant.now(), "d": _d})
		_last = p
	running = true
	_dust.emitting = true
	_clods.emitting = true
	var y := World.height_at(p.x, p.z)
	_dust.global_position = Vector3(p.x, y + 0.7, p.z)
	_clods.global_position = Vector3(p.x, y + 0.6, p.z)


func stop() -> void:
	running = false
	_dust.emitting = false
	_clods.emitting = false


func _process(_dt: float) -> void:
	var t := Combatant.now()
	while not _sec.is_empty() and t - float(_sec[0].born) > SETTLE:
		_sec.pop_front()
	_frame += 1
	if _frame % 2 == 0:
		return
	var m := mesh as ArrayMesh
	if _sec.size() < 3:
		if m.get_surface_count() > 0:
			m.clear_surfaces()
		return
	var v := PackedVector3Array()
	var head: float = _sec[-1].d
	for s: Dictionary in _sec:
		var back := head - float(s.d)
		var age := (t - float(s.born)) / SETTLE
		var amp := HIGH * (sqrt(clampf(back / FRONT, 0.0, 1.0)) if running else 1.0) * (1.0 - smoothstep(0.15, 1.0, age))
		amp *= 0.86 + 0.14 * sin(float(s.d) * 1.9)
		for j in ACROSS:
			var u := -1.0 + 2.0 * j / (ACROSS - 1)
			# Steep flanks and, as it settles, a furrow along the top where the sand has run back.
			var shape := pow(1.0 - u * u, 1.7) - 0.45 * age * exp(-u * u * 14.0)
			var at: Vector3 = s.at + s.side * HALF * u
			var lump := 0.09 * sin(at.x * 2.3 + at.z * 1.1) * sin(at.z * 2.9) * (1.0 - u * u)
			v.append(Vector3(at.x, float(s.y[j]) - 0.07 + amp * (shape + lump), at.z))
	_build(m, v, _sec.size(), ACROSS)


## A grid of points (rows x cols) as sand.
static func _build(m: ArrayMesh, v: PackedVector3Array, rows: int, cols: int, round := false) -> void:
	var nr := PackedVector3Array()
	nr.resize(v.size())
	var col := PackedColorArray()
	col.resize(v.size())
	col.fill(Color(0, 0, 0, 0.5))
	var uv2 := PackedVector2Array()
	uv2.resize(v.size())
	uv2.fill(Vector2(1e4, -1e4))
	var idx := PackedInt32Array()
	for i in rows:
		for j in cols:
			var a := i * cols + j
			# (`round`: the last row lies on the first)
			var on := v[a + cols] if i < rows - 1 else (v[cols + j] if round else v[a])
			var off := v[a - cols] if i > 0 else (v[(rows - 2) * cols + j] if round else v[a])
			var n := (v[a + 1 if j < cols - 1 else a] - v[a - 1 if j > 0 else a]).cross(on - off)
			if n.y < 0.0:
				n = -n
			# (never steeper than sand lies: the land's material shows rock on a cliff's normal)
			n = n.normalized() if n.length() > 1e-6 else Vector3.UP
			var h := Vector2(n.x, n.z).limit_length(0.36)
			nr[a] = Vector3(h.x, sqrt(1.0 - h.length_squared()), h.y)
			if i < rows - 1 and j < cols - 1:
				idx.append_array([a, a + 1, a + cols, a + 1, a + cols + 1, a + cols])
	# (wound to face up whichever way the rows run)
	var f := (v[1] - v[0]).cross(v[cols] - v[0])
	if f.y > 0.0:
		for k in range(0, idx.size(), 3):
			var q := idx[k + 1]
			idx[k + 1] = idx[k + 2]
			idx[k + 2] = q
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	m.clear_surfaces()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


## The heap thrown up round a hole at `at`: rises at once, settles away after `stay` s.
static func heap(terrain: Terrain, at: Vector3, stay: float, size := 1.0) -> MeshInstance3D:
	const R := 10
	const S := 28
	var grid := PackedVector3Array()
	var lift := PackedFloat32Array()
	for i in S + 1:
		var a := TAU * (i % S) / S
		var lump := 1.0 + 0.16 * sin(a * 3.0 + at.x) + 0.1 * sin(a * 7.0 + at.z)
		for j in R:
			var k := float(j) / (R - 1)
			var r := lerpf(0.02, 5.0 * lump, k) * size
			var p := at + Vector3(sin(a) * r, 0, cos(a) * r)
			p.y = World.height_at(p.x, p.z) - 0.07
			grid.append(p)
			lift.append((0.12 + 0.95 * exp(-pow((k - 0.42) / 0.2, 2.0)) * lump - 0.1 * k) * size if k < 1.0 else 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = ArrayMesh.new()
	mi.material_override = fresh(terrain)
	mi.top_level = true
	World.root.add_child(mi)
	mi.global_transform = Transform3D.IDENTITY
	var shape := func(k: float) -> void:
		var v := grid.duplicate()
		for i in v.size():
			v[i].y += lift[i] * k
		_build(mi.mesh, v, S + 1, R, true)
	var tw := mi.create_tween()
	tw.tween_method(shape, 0.05, 1.0, 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_interval(stay)
	tw.tween_method(shape, 1.0, 0.0, 4.0)
	tw.tween_callback(mi.queue_free)
	return mi
