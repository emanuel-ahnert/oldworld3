class_name WormBody
extends Node3D
## The sandworm's body, built in code: a tube of ringed, rock-coloured plates (shaders/worm bends it
## along the spine it is given), and a head of five jaws that open like petals round a throat set with
## rings of teeth. It lies in world space (Sandworm keeps the node unturned at its hole): pose() takes
## the way the body lies and how far along it the head has come; what is not out yet hangs straight
## down under the way's start.

const LENGTH := 25.0
const SAMPLES := 48
const SPACING := LENGTH / (SAMPLES - 1)
const RADIUS := 1.35
const SEGMENT := 0.95                ## m a ring of plates is long
const SIDES := 44
const JAWS := 5
const JAW_LEN := 1.75
const LIP := 1.16                    ## the mouth's radius at the jaws' hinges

var _hide: ShaderMaterial
var _jaw_hide: ShaderMaterial
var _tube: MeshInstance3D
var _head: Node3D
var _jaws: Array[Node3D] = []
var _pts := PackedVector3Array()
var _backs := PackedVector3Array()
var head_fwd := Vector3.UP
static var _tube_mesh: ArrayMesh
static var _jaw_mesh: ArrayMesh
static var _throat_mesh: ArrayMesh


func _init() -> void:
	_pts.resize(SAMPLES)
	_backs.resize(SAMPLES)
	_hide = ShaderMaterial.new()
	_hide.shader = load("res://shaders/worm.gdshader")
	_hide.set_shader_parameter("rock_tex", load("res://assets/terrain/desertrock.png"))
	_hide.set_shader_parameter("spacing", SPACING)
	_hide.set_shader_parameter("segment", SEGMENT)
	_jaw_hide = _hide.duplicate()
	_jaw_hide.set_shader_parameter("bent", false)
	if _tube_mesh == null:
		_tube_mesh = _make_tube()
		_jaw_mesh = _make_jaw()
		_throat_mesh = _make_throat()
	_tube = MeshInstance3D.new()
	_tube.mesh = _tube_mesh
	_tube.material_override = _hide
	_tube.custom_aabb = AABB(Vector3(-32, -32, -32), Vector3(64, 64, 64))      # (bent in the shader: its rest shape says nothing)
	add_child(_tube)
	_head = Node3D.new()
	add_child(_head)
	var throat := MeshInstance3D.new()
	throat.mesh = _throat_mesh
	throat.set_surface_override_material(0, _flesh())
	throat.set_surface_override_material(1, _ivory())
	_head.add_child(throat)
	for i in JAWS:
		var a := TAU * i / JAWS + PI / 2
		var j := Node3D.new()
		# (its own frame: +Y out from the mouth's middle, +Z the way the head points)
		j.basis = Basis(Vector3.FORWARD, -(a - PI / 2))
		j.position = j.basis.y * LIP
		_head.add_child(j)
		var mi := MeshInstance3D.new()
		mi.mesh = _jaw_mesh
		mi.set_surface_override_material(0, _jaw_hide)
		mi.set_surface_override_material(1, _flesh())
		mi.set_surface_override_material(2, _ivory())
		j.add_child(mi)
		_jaws.append(mi)
	open(0.0)


static func _flesh() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _ivory() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.88, 0.8, 0.62)
	m.roughness = 0.45
	return m


## The jaws: 0 shut to a blunt bud .. 1 wide open.
func open(k: float) -> void:
	for i in JAWS:
		_jaws[i].rotation.x = -lerpf(0.0, 1.12 + 0.06 * sin(i * 2.4), clampf(k, 0.0, 1.0))


func hurt(k: float) -> void:
	_hide.set_shader_parameter("hurt", k)
	_jaw_hide.set_shader_parameter("hurt", k)


## The body along `way` (points from its hole on, in this node's space), the head `s` m along it (past its
## end: at the end); `back` the way its back faces at the hole.
func pose(way: PackedVector3Array, s: float, back: Vector3) -> void:
	var n := way.size()
	var cum := PackedFloat32Array()
	cum.resize(n)
	cum[0] = 0.0
	for i in range(1, n):
		cum[i] = cum[i - 1] + way[i].distance_to(way[i - 1])
	s = minf(s, cum[n - 1])
	var j := n - 2
	for i in SAMPLES:
		var at := s - i * SPACING
		if at <= 0.0:
			_pts[i] = way[0] + Vector3(0, at, 0)
			continue
		while j > 0 and cum[j] > at:
			j -= 1
		_pts[i] = way[j].lerp(way[j + 1], (at - cum[j]) / maxf(cum[j + 1] - cum[j], 1e-4))
	var up := back
	for i in range(SAMPLES - 1, -1, -1):
		var f := (_pts[maxi(i - 1, 0)] - _pts[mini(i + 1, SAMPLES - 1)]).normalized()
		up = up - f * up.dot(f)
		up = up.normalized() if up.length() > 1e-3 else f.cross(Vector3.RIGHT).normalized()
		_backs[i] = up
	_hide.set_shader_parameter("pts", _pts)
	_hide.set_shader_parameter("backs", _backs)
	head_fwd = (_pts[0] - _pts[1]).normalized()
	var x := _backs[0].cross(head_fwd).normalized()
	_head.transform = Transform3D(Basis(x, head_fwd.cross(x).normalized(), head_fwd), _pts[0])


## Points of the body (world), from the head back, `every` samples apart (for what it falls on, dust).
func spine_at(i: int) -> Vector3:
	return to_global(_pts[clampi(i, 0, SAMPLES - 1)])


func mouth() -> Vector3:
	return _head.global_position + _head.global_basis.z * JAW_LEN * 0.5


# --- the meshes --------------------------------------------------------------------------

## The body's radius t m behind the head, without the rings.
static func girth(t: float) -> float:
	var r := lerpf(LIP + 0.03, RADIUS, smoothstep(0.0, 2.2, t))
	return r * (1.0 - 0.9 * pow(clampf((t - 9.0) / (LENGTH - 9.0), 0.0, 1.0), 1.5))


static func _make_tube() -> ArrayMesh:
	# Along each ring of plates: [share of its length, how far it stands out, how deep in the joint].
	var ring := [[0.0, -0.075, 1.0], [0.08, -0.02, 0.55], [0.3, 0.02, 0.0], [0.62, 0.045, 0.0], [0.86, 0.07, 0.0], [0.95, 0.03, 0.5]]
	var rows := []
	var segs := int(LENGTH / SEGMENT)
	for k in segs:
		for r: Array in ring:
			rows.append([(k + float(r[0])) * SEGMENT, float(r[1]), float(r[2])])
	rows.append([LENGTH, -0.05, 1.0])
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var rad := func(i: int) -> float: return girth(rows[i][0]) * (1.0 + float(rows[i][1]))
	for i in rows.size():
		var t: float = rows[i][0]
		var r: float = rad.call(i)
		var i0 := maxi(i - 1, 0)
		var i1 := mini(i + 1, rows.size() - 1)
		var dr := clampf((float(rad.call(i1)) - float(rad.call(i0))) / maxf(float(rows[i1][0]) - float(rows[i0][0]), 0.01), -1.2, 1.2)
		var out := clampf(float(rows[i][1]) / 0.07, 0.0, 1.0)
		for j in SIDES + 1:
			var a := -PI + TAU * j / SIDES
			# Blunt horns along the back: three to a ring, the middle one the largest.
			var horn := 0.0
			for h: Array in [[0.0, 0.2], [0.62, 0.12], [-0.62, 0.12]]:
				horn += float(h[1]) * exp(-pow((a - float(h[0])) / 0.13, 2.0))
			var rr := r * (1.0 + horn * out * clampf((t - 0.8) / 1.5, 0.0, 1.0))
			v.append(Vector3(sin(a) * rr, cos(a) * rr, 0))
			nr.append(Vector3(sin(a), cos(a), dr).normalized())
			uv.append(Vector2(a, 0))
			uv2.append(Vector2(t, 0))
			col.append(Color(float(rows[i][2]), 0, 0))
	var idx := PackedInt32Array()
	var w := SIDES + 1
	for i in rows.size() - 1:
		for j in SIDES:
			var a := i * w + j
			idx.append_array([a, a + w, a + 1, a + 1, a + w, a + w + 1])
	return _commit(ArrayMesh.new(), v, nr, uv, uv2, col, idx)


static func _commit(mesh: ArrayMesh, v: PackedVector3Array, nr: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, col: PackedColorArray, idx: PackedInt32Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## A point of a shut jaw, its own frame (hinge at 0): u 0 at the hinge .. 1 the tip, v -1..1 across it,
## `inner` m in from its outside.
static func _jaw_at(u: float, v: float, inner := 0.0) -> Vector3:
	var r := LIP * pow(cos(u * PI * 0.5 * 0.97), 0.72) - inner * (1.0 - 0.6 * u)
	var a := v * PI / JAWS * 0.985
	return Vector3(sin(a) * r, cos(a) * r - LIP, JAW_LEN * u - inner * 0.25 * u)


static func _make_jaw() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	const U := 12
	const V := 10
	for side in 2:                       # the hide outside, the flesh inside
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in U + 1:
			for j in V + 1:
				var u := float(i) / U
				var v := -1.0 + 2.0 * j / V
				var rim := maxf(absf(v), smoothstep(0.8, 1.0, u))
				var p := _jaw_at(u, v, 0.0 if side == 0 else 0.13 * (1.0 - smoothstep(0.75, 1.0, rim)))
				if side == 0:
					# A ridge down its middle, breaking into knobs, and folds across it.
					p.y += 0.09 * exp(-pow(v / 0.22, 2.0)) * (0.6 + 0.4 * cos(u * 22.0)) * (1.0 - u)
					p.y += 0.025 * cos(u * 30.0)
					st.set_color(Color(smoothstep(0.82, 1.0, absf(v)) * 0.8, 0, 0))
				else:
					var fold := 0.85 + 0.15 * cos(v * 9.0)
					st.set_color(Color(0.5, 0.2, 0.15).lerp(Color(0.25, 0.07, 0.06), 1.0 - u) * fold)
				st.set_uv(Vector2(v * 0.62, u))
				st.set_uv2(Vector2(u * JAW_LEN, 0))
				st.add_vertex(p)
		var w := V + 1
		for i in U:
			for j in V:
				var a := i * w + j
				for k: int in ([a, a + w, a + 1, a + 1, a + w, a + w + 1] if side == 1 else [a, a + 1, a + w, a + 1, a + w + 1, a + w]):
					st.add_index(k)
		st.generate_normals()
		st.commit(mesh)
	var teeth := SurfaceTool.new()
	teeth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in 6:
		var u := 0.12 + r * 0.14
		for c in range(-2, 3):
			if absi(c) == 1 and r % 2 == 0:
				continue
			var v := c * 0.4 + (0.12 if r % 2 else 0.0) * signf(c)
			var at := _jaw_at(u, v, 0.11)
			var mid := Vector3(0, -LIP, at.z)
			var len := (0.42 if absi(c) == 2 else 0.24) * (1.0 - 0.35 * u)
			_tooth(teeth, at, ((mid - at).normalized() + Vector3(0, 0, -0.55)).normalized(), len, len * 0.2)
	_tooth(teeth, _jaw_at(0.95, 0.0, 0.05), Vector3(0, -0.6, 0.5).normalized(), 0.34, 0.08)
	teeth.commit(mesh)
	return mesh


static func _make_throat() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const R := 9
	const S := 30
	var depth := 2.3
	var wide := func(k: float) -> float: return LIP * lerpf(0.97, 0.36, pow(k, 0.8)) * (1.0 + 0.05 * cos(k * 34.0))
	for i in R + 1:
		var k := float(i) / R
		for j in S + 1:
			var a := TAU * j / S
			st.set_color(Color(0.42, 0.15, 0.11).lerp(Color(0.03, 0.01, 0.01), smoothstep(0.0, 0.85, k)))
			st.add_vertex(Vector3(sin(a) * float(wide.call(k)), cos(a) * float(wide.call(k)), 0.03 - k * depth))
	for j in S:                            # (closed at the bottom, black)
		pass
	for i in R:
		for j in S:
			var a := i * (S + 1) + j
			for q: int in [a, a + S + 1, a + 1, a + 1, a + S + 1, a + S + 2]:
				st.add_index(q)
	st.set_color(Color(0.02, 0.005, 0.005))
	st.add_vertex(Vector3(0, 0, 0.03 - depth - 0.2))
	var c := (R + 1) * (S + 1)
	for j in S:
		var a := R * (S + 1) + j
		for q: int in [a, c, a + 1]:
			st.add_index(q)
	st.generate_normals()
	st.commit(mesh)
	var teeth := SurfaceTool.new()
	teeth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in 5:
		var k := 0.04 + r * 0.15
		var n := 17 - r * 2
		for j in n:
			var a := TAU * (j + 0.5 * (r % 2)) / n
			var out := Vector3(sin(a), cos(a), 0)
			_tooth(teeth, out * float(wide.call(k)) + Vector3(0, 0, 0.03 - k * depth), (-out + Vector3(0, 0, -0.35)).normalized(), 0.4 - r * 0.045, 0.075)
	teeth.commit(mesh)
	return mesh


## A slightly hooked tooth: a cone of 6 sides from `at`.
static func _tooth(st: SurfaceTool, at: Vector3, dir: Vector3, len: float, r: float) -> void:
	var x := dir.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	var y := dir.cross(x)
	var root := at - dir * 0.04
	for j in 6:
		var a := TAU * j / 6.0
		var b := TAU * (j + 1) / 6.0
		var pa := x * cos(a) + y * sin(a)
		var pb := x * cos(b) + y * sin(b)
		for k in [[pa, root + pa * r], [pb, root + pb * r], [pa + pb, at + dir * len]]:
			st.set_normal((k[0] as Vector3).normalized())
			st.add_vertex(k[1])
