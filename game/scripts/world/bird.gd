class_name Bird
extends Node3D
## One small bird, made here (no model file): a lofted body with vertex colours, a head that looks
## about, folded wings while it sits, two-jointed ones that beat while it flies. What it does is
## up to its flock (Birds); this is its look and its movements. It faces -Z; built 1 m long and
## scaled to its size. Its origin is at its feet.

## size: m from beak to tail (somewhat over life, to be seen up in a tree). beat: wing beats a
## second. bound: it closes its wings for moments in flight (small birds). tail: its length (1:
## a blackbird's). span: its wings' length (1). bill: its beak's length and height (1). soar: it glides
## on spread wings between a few slow beats. bald: a vulture (VultureMesh), its
## head and neck bare, of this colour. called: in the message (Player.soil).
## crest: a fan of long feathers on its head, black at the ends (a hoopoe).
const KINDS := {
	"blackbird": {"size": 0.42, "beat": 5.5, "bound": false, "tail": 1.0, "back": Color(0.045, 0.043, 0.05), "breast": Color(0.05, 0.047, 0.05),
		"belly": Color(0.06, 0.055, 0.055), "wing": Color(0.04, 0.038, 0.042), "bar": Color(0.055, 0.05, 0.05), "head": Color(0.04, 0.038, 0.045), "beak": Color(0.95, 0.55, 0.08)},
	"robin": {"size": 0.38, "beat": 7.0, "bound": true, "tail": 0.8, "back": Color(0.33, 0.25, 0.16), "breast": Color(0.86, 0.33, 0.09),
		"belly": Color(0.85, 0.82, 0.74), "wing": Color(0.28, 0.2, 0.13), "bar": Color(0.4, 0.31, 0.2), "head": Color(0.34, 0.26, 0.17), "beak": Color(0.16, 0.12, 0.1)},
	"tit": {"size": 0.36, "beat": 7.5, "bound": true, "tail": 0.8, "back": Color(0.38, 0.47, 0.25), "breast": Color(0.93, 0.8, 0.2),
		"belly": Color(0.92, 0.83, 0.36), "wing": Color(0.2, 0.36, 0.6), "bar": Color(0.88, 0.9, 0.92), "head": Color(0.2, 0.38, 0.66), "beak": Color(0.12, 0.12, 0.14)},
	"pigeon": {"size": 0.62, "beat": 4.5, "bound": false, "tail": 1.0, "back": Color(0.45, 0.46, 0.49), "breast": Color(0.62, 0.45, 0.47),
		"belly": Color(0.66, 0.66, 0.69), "wing": Color(0.42, 0.43, 0.46), "bar": Color(0.9, 0.91, 0.93), "head": Color(0.4, 0.43, 0.47), "beak": Color(0.85, 0.5, 0.3)},
	"magpie": {"size": 0.72, "beat": 5.0, "bound": false, "tail": 1.7, "back": Color(0.03, 0.035, 0.05), "breast": Color(0.03, 0.03, 0.04),
		"belly": Color(0.92, 0.92, 0.9), "wing": Color(0.04, 0.08, 0.17), "bar": Color(0.92, 0.92, 0.92), "head": Color(0.025, 0.025, 0.035), "beak": Color(0.04, 0.04, 0.05)},
	"raven": {"size": 0.66, "beat": 3.6, "bound": false, "tail": 1.15, "span": 1.12, "bill": Vector2(1.45, 1.5), "back": Color(0.11, 0.115, 0.16), "breast": Color(0.13, 0.13, 0.165),
		"belly": Color(0.11, 0.11, 0.14), "wing": Color(0.085, 0.095, 0.15), "bar": Color(0.16, 0.18, 0.27), "head": Color(0.1, 0.1, 0.14), "beak": Color(0.2, 0.2, 0.21)},
	"hooded crow": {"size": 0.64, "beat": 4.0, "bound": false, "tail": 1.0, "span": 1.08, "bill": Vector2(1.25, 1.3), "back": Color(0.34, 0.34, 0.35), "breast": Color(0.38, 0.38, 0.39),
		"belly": Color(0.41, 0.41, 0.42), "wing": Color(0.05, 0.05, 0.06), "bar": Color(0.08, 0.08, 0.1), "head": Color(0.035, 0.035, 0.045), "beak": Color(0.05, 0.05, 0.055)},
	"bullfinch": {"size": 0.4, "beat": 6.5, "bound": true, "tail": 0.8, "bill": Vector2(0.7, 1.3), "back": Color(0.47, 0.5, 0.56), "breast": Color(0.9, 0.26, 0.2),
		"belly": Color(0.88, 0.4, 0.34), "wing": Color(0.05, 0.05, 0.08), "bar": Color(0.92, 0.93, 0.95), "head": Color(0.03, 0.03, 0.04), "beak": Color(0.05, 0.05, 0.05)},
	"collared dove": {"size": 0.58, "beat": 4.8, "bound": false, "tail": 1.25, "back": Color(0.52, 0.43, 0.35), "breast": Color(0.64, 0.51, 0.46),
		"belly": Color(0.66, 0.58, 0.51), "wing": Color(0.46, 0.38, 0.31), "bar": Color(0.6, 0.57, 0.55), "head": Color(0.62, 0.5, 0.45), "beak": Color(0.12, 0.11, 0.11)},
	"hoopoe": {"size": 0.56, "beat": 3.8, "bound": false, "tail": 1.1, "span": 1.1, "bill": Vector2(2.3, 0.75), "crest": 1.0, "back": Color(0.83, 0.53, 0.33), "breast": Color(0.88, 0.56, 0.35),
		"belly": Color(0.93, 0.85, 0.77), "wing": Color(0.06, 0.05, 0.05), "bar": Color(0.95, 0.93, 0.88), "head": Color(0.88, 0.55, 0.32), "beak": Color(0.14, 0.12, 0.11)},
	"golden oriole": {"size": 0.42, "beat": 5.0, "bound": false, "tail": 1.0, "back": Color(0.95, 0.74, 0.06), "breast": Color(0.98, 0.8, 0.08),
		"belly": Color(0.97, 0.8, 0.14), "wing": Color(0.05, 0.05, 0.05), "bar": Color(0.95, 0.78, 0.15), "head": Color(0.97, 0.78, 0.07), "beak": Color(0.78, 0.28, 0.18)},
	"bee-eater": {"size": 0.42, "beat": 5.5, "bound": false, "tail": 1.35, "bill": Vector2(1.6, 0.8), "back": Color(0.72, 0.36, 0.12), "breast": Color(0.98, 0.82, 0.16),
		"belly": Color(0.12, 0.62, 0.7), "wing": Color(0.08, 0.48, 0.55), "bar": Color(0.76, 0.4, 0.14), "head": Color(0.55, 0.24, 0.1), "beak": Color(0.05, 0.05, 0.05)},
	"vulture": {"size": 1.05, "beat": 1.9, "bound": false, "soar": true, "tail": 0.75, "span": 1.4, "bill": Vector2(1.2, 1.25), "bald": Color(0.74, 0.5, 0.45),
		"back": Color(0.25, 0.18, 0.12), "breast": Color(0.33, 0.25, 0.17), "belly": Color(0.3, 0.22, 0.15), "wing": Color(0.17, 0.12, 0.085), "bar": Color(0.36, 0.28, 0.19),
		"head": Color(0.7, 0.46, 0.42), "beak": Color(0.3, 0.27, 0.22)},
}
const FEET := 0.25              ## (of its length) the feet under the middle of its body
const SIT_PITCH := 0.45         ## radians: the breast up while it sits

var kind := ""
var _turn: Node3D               ## its body, turned about its middle
var _head: Node3D
var _legs: Node3D
var _folded: Array[MeshInstance3D] = []
var _inner: Array[Node3D] = []      ## the shoulders, left and right
var _outer: Array[Node3D] = []      ## the wrists
var _beat := 0.0
var _air := 0.0                 ## s in the air
var _look := Vector2.ZERO       ## where its head is turned to (yaw, pitch)
var _look_to := Vector2.ZERO
var _look_at := 0.0
static var _meshes := {}        ## kind -> its parts' meshes
static var _mat: StandardMaterial3D


func setup(p_kind: String) -> void:
	kind = p_kind
	var k: Dictionary = KINDS[kind]
	if not _meshes.has(kind):
		_meshes[kind] = _make(k)
		# The left wing's meshes turned over (the same ones on a mirrored node were lit from the wrong side).
		for part: String in ["folded", "inner", "outer"]:
			_meshes[kind][part + "_left"] = _mirrored(_meshes[kind][part])
	var m: Dictionary = _meshes[kind]
	scale = Vector3.ONE * float(k.size)
	_turn = Node3D.new()
	_turn.position.y = FEET
	add_child(_turn)
	_part(m.body, _turn)
	_head = Node3D.new()
	_head.position = Vector3(0, 0.07, -0.2) if not k.has("bald") else Vector3(0, 0.13, -0.37)
	_turn.add_child(_head)
	_part(m.head, _head)
	_legs = Node3D.new()
	add_child(_legs)
	_part(m.legs, _legs)
	for side in [-1.0, 1.0]:
		var of := "" if side > 0.0 else "_left"
		var f := _part(m["folded" + of], _turn)
		_folded.append(f)
		var sh := Node3D.new()
		sh.position = Vector3(side * 0.07, 0.07, -0.08)
		_turn.add_child(sh)
		_part(m["inner" + of], sh)
		var wr := Node3D.new()
		wr.position = Vector3(side * 0.3 * float(k.get("span", 1.0)), 0, 0)
		sh.add_child(wr)
		_part(m["outer" + of], wr)
		_inner.append(sh)
		_outer.append(wr)
	sit()


func _part(mesh: Mesh, to: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = Birds.SEEN
	to.add_child(mi)
	return mi


## Settled on a twig.
func sit() -> void:
	_wings(false)
	_turn.rotation = Vector3(SIT_PITCH, 0, 0)
	_air = 0.0


func _wings(open: bool) -> void:
	for i in 2:
		_folded[i].visible = not open
		_inner[i].visible = open
	_legs.visible = not open


## A moment on its perch: the head turning in quick jerks, up and down.
func idle(dt: float) -> void:
	_look_at -= dt
	if _look_at <= 0.0:
		_look_at = randf_range(0.4, 2.2)
		_look_to = Vector2(randf_range(-1.1, 1.1), randf_range(-0.35, 0.3))
	_look = _look.lerp(_look_to, 1.0 - exp(-22.0 * dt))
	_head.rotation = Vector3(_look.y - SIT_PITCH * 0.8, _look.x, 0)


## A moment in the air at velocity `vel`, turning at `bank` (radians/s), `landing` 0..1 as it comes in.
func fly(dt: float, vel: Vector3, bank: float, landing: float) -> void:
	if not _inner[0].visible:
		_wings(true)
	_air += dt
	var k: Dictionary = KINDS[kind]
	var flat := Vector2(vel.x, vel.z).length()
	if flat > 0.05:
		rotation.y = atan2(-vel.x, -vel.z)
	var climb := atan2(vel.y, maxf(flat, 0.5))
	_turn.rotation = Vector3(clampf(climb * 0.6, -0.6, 0.6) + landing * 0.8, 0, clampf(bank * 0.35, -0.7, 0.7))
	_head.rotation = Vector3(-landing * 0.6, 0, 0)
	# Beating hard to rise and to land, easing in level flight, gliding on the way down.
	var hard := clampf(0.55 + climb * 1.2, 0.12, 1.0)
	if k.get("soar", false):
		hard = 0.06 if fmod(_air, 5.0) > 1.8 and climb < 0.35 else maxf(hard, 0.6)
	hard = maxf(maxf(hard, landing), 1.0 - _air * (1.5 if not k.get("soar", false) else 0.6))
	var shut := bool(k.bound) and hard < 0.8 and fmod(_air, 1.1) > 0.75
	_beat += dt * TAU * float(k.beat) * (0.75 + 0.35 * hard)
	var up := sin(_beat) * 0.95 * hard + 0.12
	var tip := sin(_beat - 1.1) * 0.75 * hard - 0.08
	var sweep := 0.12 - 0.2 * cos(_beat) * hard
	if shut:
		up = -0.5
		tip = 0.3
		sweep = 1.25
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var a := 1.0 - exp(-40.0 * dt)
		_inner[i].rotation = Vector3(0, lerp_angle(_inner[i].rotation.y, -side * sweep, a), side * up)
		_outer[i].rotation = Vector3(0, -side * sweep * 0.8, side * tip)
	_legs.visible = landing > 0.5


# --- its meshes -------------------------------------------------------------------------

static func _material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.75
		_mat.metallic_specular = 0.3
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat


static func _mirrored(mesh: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i in v.size():
			v[i].x = -v[i].x
			n[i].x = -n[i].x
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			var t := ix[i]
			ix[i] = ix[i + 1]
			ix[i + 1] = t
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_INDEX] = ix
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(s, mesh.surface_get_material(s))
	return out


static func _make(k: Dictionary) -> Dictionary:
	if k.has("bald"):
		return VultureMesh.parts(k)
	var t := float(k.tail)
	var w := float(k.get("span", 1.0))
	return {"body": _body(k, t), "head": _head_mesh(k), "legs": _legs_mesh(k), "folded": _folded_mesh(k, t),
		"inner": _wing(k, 0.3 * w, 0.27 * sqrt(w), 0.25 * sqrt(w), false), "outer": _wing(k, 0.4 * w, 0.25 * sqrt(w), 0.07 * sqrt(w), true)}


## Rings [z, y, half width, half height] joined into a skin, coloured by `paint` (z, up -1..1).
static func _loft(st: SurfaceTool, rings: Array, paint: Callable, seg := 14) -> void:
	for r in rings.size() - 1:
		for s in seg:
			var q: Array = []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var g: Array = rings[r + c.x]
				var a := TAU * float((s + c.y) % seg) / seg
				q.append([Vector3(cos(a) * g[2], float(g[1]) + sin(a) * g[3], g[0]), paint.call(float(g[0]), sin(a))])
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(q[i][1])
				st.set_smooth_group(0)
				st.add_vertex(q[i][0])


static func _done(st: SurfaceTool) -> ArrayMesh:
	st.index()
	st.generate_normals()
	st.set_material(_material())
	return st.commit()


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _body(k: Dictionary, tail: float) -> ArrayMesh:
	var st := _begin()
	_loft(st, [[-0.27, 0.075, 0.004, 0.004], [-0.25, 0.07, 0.05, 0.05], [-0.2, 0.05, 0.085, 0.09], [-0.13, 0.02, 0.115, 0.125],
			[-0.04, 0.0, 0.13, 0.14], [0.05, 0.0, 0.122, 0.13], [0.14, 0.015, 0.092, 0.098], [0.21, 0.03, 0.06, 0.06], [0.27, 0.035, 0.035, 0.028], [0.3, 0.036, 0.004, 0.004]],
		func(z: float, up: float) -> Color:
			var under: Color = (k.breast as Color).lerp(k.belly, smoothstep(-0.12, 0.0, z))
			return under.lerp(k.back, smoothstep(-0.05, 0.4, up)))
	# The tail: a flat fan, its edge feathers a little shorter.
	var back := (k.wing as Color)
	for i in 6:
		var x0 := lerpf(-1.0, 1.0, i / 6.0)
		var x1 := lerpf(-1.0, 1.0, (i + 1) / 6.0)
		var end := 0.24 + 0.22 * tail
		var e := end - 0.03 * absf((x0 + x1) * 0.5) * tail
		var c := back.lerp(k.bar, 0.6) if i in [0, 5] else back.lightened(0.05 * (i % 2))
		_quad(st, Vector3(x0 * 0.03, 0.045, 0.2), Vector3(x1 * 0.03, 0.045, 0.2), Vector3(x1 * 0.075, 0.03 - 0.004 * absf(x1), e), Vector3(x0 * 0.075, 0.03 - 0.004 * absf(x0), e), c)
	return _done(st)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, edge := Color(0, 0, 0, 0)) -> void:
	var far := edge if edge.a > 0.0 else col
	for v: Array in [[a, col], [b, col], [c, far], [a, col], [c, far], [d, far]]:
		st.set_color(v[1])
		st.set_smooth_group(1)
		st.add_vertex(v[0])


static func _head_mesh(k: Dictionary) -> ArrayMesh:
	var st := _begin()
	var rings := []
	for i in 9:
		var a := PI * i / 8.0
		rings.append([-cos(a) * 0.088 - 0.035, 0.035, maxf(sin(a) * 0.08, 0.002), maxf(sin(a) * 0.083, 0.002)])
	var cheek: Color = k.breast
	var bill: Vector2 = k.get("bill", Vector2.ONE)
	_loft(st, rings, func(z: float, up: float) -> Color:
		return cheek.lerp(k.head, smoothstep(-0.25, 0.25, up)))
	_loft(st, [[-0.11, 0.028, 0.026 * bill.y, 0.026 * bill.y], [-0.11 - 0.04 * bill.x, 0.024, 0.016 * bill.y, 0.017 * bill.y], [-0.11 - 0.075 * bill.x, 0.014 - 0.012 * (bill.y - 1.0), 0.008 * bill.y, 0.01 * bill.y], [-0.11 - 0.095 * bill.x, 0.012 - 0.05 * (bill.y - 1.0), 0.002, 0.002]], func(_z: float, _up: float) -> Color: return k.beak, 8)
	if k.has("crest"):
		# Feathers in a fan over the crown, from the forehead back; two sheets, a little apart above.
		for side in [-1.0, 1.0]:
			for i in 7:
				var a0 := lerpf(0.35, 2.35, i / 7.0)
				var a1 := lerpf(0.35, 2.35, (i + 0.86) / 7.0)
				var at := func(a: float, r: float) -> Vector3: return Vector3(side * (0.004 + maxf(r - 0.07, 0.0) * 0.12), 0.04 + sin(a) * r, -0.03 - cos(a) * r)
				var far := 0.07 + 0.13 * float(k.crest) * (0.8 + 0.2 * sin(PI * i / 6.0))
				_quad(st, at.call(a0, 0.06), at.call(a1, 0.06), at.call(a1, far * 0.8), at.call(a0, far * 0.8), k.head)
				_quad(st, at.call(a0, far * 0.8), at.call(a1, far * 0.8), at.call(lerpf(a0, a1, 0.7), far), at.call(lerpf(a0, a1, 0.3), far), Color(0.05, 0.04, 0.04))
	for side in [-1.0, 1.0]:
		var e := []
		for i in 5:
			var a := PI * i / 4.0
			e.append([-cos(a) * 0.016, 0.0, maxf(sin(a) * 0.016, 0.001), maxf(sin(a) * 0.016, 0.001)])
		var eye := _begin()
		_loft(eye, e, func(_z: float, _up: float) -> Color: return Color(0.01, 0.01, 0.01), 8)
		st.append_from(eye.commit(), 0, Transform3D(Basis(), Vector3(side * 0.066, 0.055, -0.075)))
	return _done(st)


static func _legs_mesh(_k: Dictionary) -> ArrayMesh:
	var st := _begin()
	var col := Color(0.35, 0.22, 0.16)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.045
		for turn in 2:                      # (two crossed strips: thin enough to pass for round)
			var w := Vector3(0.009, 0, 0) if turn == 0 else Vector3(0, 0, 0.009)
			_quad(st, Vector3(x, 0.0, 0) - w, Vector3(x, 0.0, 0) + w, Vector3(x, 0.17, 0.02) + w, Vector3(x, 0.17, 0.02) - w, col)
		for toe: float in [-0.5, 0.0, 0.5, PI]:
			var to := Vector3(sin(toe), 0, -cos(toe)) * 0.05
			var w := Vector3(-to.z, 0, to.x) * 0.12
			_quad(st, Vector3(x, 0.004, 0) - w, Vector3(x, 0.004, 0) + w, Vector3(x, 0.002, 0) + to + w, Vector3(x, 0.002, 0) + to - w, col)
	return _done(st)


## A wing folded along the side (the right one): a flat drop from the shoulder to the tail.
static func _folded_mesh(k: Dictionary, tail: float) -> ArrayMesh:
	var st := _begin()
	var n := 9
	for i in n:
		for j in 5:
			var q := []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := float(i + c.x) / n                      # shoulder .. tip
				var v := float(j + c.y) / 5.0 * 2.0 - 1.0        # under .. over
				var wide := 0.105 * pow(sin(PI * clampf(u * 0.86 + 0.1, 0.0, 1.0)), 0.7) * (1.0 - u * 0.35)
				var z := lerpf(-0.19, 0.33 + 0.05 * (tail - 1.0), u)
				var out := 0.128 * sqrt(clampf(1.0 - pow((z + 0.03) / 0.42, 2.0), 0.0, 1.0)) + 0.012 - 0.035 * v * v * (1.0 - u) - 0.03 * u
				q.append(Vector3(out, 0.035 + wide * v - 0.01 * u, z))
			var u := (i + 0.5) / n
			var col: Color = k.wing
			if j == 1 and i in [3, 4, 5]:
				col = k.bar                              # the bar over the folded wing
			elif u > 0.55:
				col = col.darkened(0.25 if j % 2 == 0 else 0.1)
			_quad(st, q[0], q[1], q[2], q[3], col)
	return _done(st)


## Part of a spread wing (the right one), from its joint out to `span`: a slightly hollow vane, the
## leading edge at -z; the outer part ends in single feathers.
static func _wing(k: Dictionary, span: float, chord0: float, chord1: float, tip: bool) -> ArrayMesh:
	var st := _begin()
	var n := 7 if tip else 5
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var lead := func(u: float) -> float: return (-0.07 + 0.13 * u * u) if tip else (-0.035 - 0.035 * sin(u * PI * 0.5))
		var c0 := lerpf(chord0, chord1, u0)
		var c1 := lerpf(chord0, chord1, u1)
		var hollow := 0.022
		var a := Vector3(u0 * span, 0, lead.call(u0))
		var b := Vector3(u1 * span, 0, lead.call(u1))
		# The leading half (coverts), the bar, then the flight feathers, darker to their ends.
		var am := a + Vector3(0, hollow, c0 * 0.4)
		var bm := b + Vector3(0, hollow, c1 * 0.4)
		_quad(st, a, b, bm, am, k.wing, (k.wing as Color).lightened(0.04))
		var ab := a + Vector3(0, hollow, c0 * 0.52)
		var bb := b + Vector3(0, hollow, c1 * 0.52)
		_quad(st, am, bm, bb, ab, k.bar if not tip else (k.wing as Color).lerp(k.bar, 0.4))
		var gap := 0.18 if tip else 0.04
		var ae := a.lerp(b, gap * 0.5) + Vector3(0.03 * u0 if tip else 0.0, -0.004, c0)
		var be := b.lerp(a, gap * 0.5) + Vector3(0.05 * u1 if tip else 0.0, -0.004, lerpf(c0, c1, 0.75))
		_quad(st, ab, bb, be, ae, (k.wing as Color).darkened(0.05 if i % 2 else 0.15), (k.wing as Color).darkened(0.35))
	return _done(st)
