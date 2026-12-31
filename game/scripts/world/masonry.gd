class_name Masonry
extends RefCounted
## Walls laid stone by stone (the borders' ruined gates): courses of hewn stones, each its own size,
## shade and set, their edges worn round, the joints dark; where a wall is broken off, it is broken
## off stone by stone. One mesh for a whole ruin; its collision is a plain body of its own.

var v := PackedVector3Array()
var nr := PackedVector3Array()
var tg := PackedFloat32Array()
var uv := PackedVector2Array()
var col := PackedColorArray()
var idx := PackedInt32Array()
var rng := RandomNumberGenerator.new()
var tint := Color(0.6, 0.59, 0.56)
var courses := PackedFloat32Array()       ## the heights of the joints, the same all over the ruin
var moss := 0.0                           ## how green the tops and the foot are
var moss_col := Color(0.34, 0.4, 0.2)
const TILE := 1.7                         ## m a repeat of the stone's surface


func lay_courses(from: float, to: float) -> void:
	var y := from
	while y < to:
		courses.append(y)
		y += rng.randf_range(0.3, 0.5)


## A four-sided face, its corners in order round it; one normal and shade a corner.
func face(p: Array, n: Array, c: Array, off: Vector2) -> void:
	var out: Vector3 = (n[0] + n[1] + n[2] + n[3]).normalized()
	var along := Vector3.UP.cross(out)
	along = along.normalized() if along.length() > 0.2 else Vector3.RIGHT
	var up := out.cross(along)
	var b := v.size()
	for k in 4:
		v.append(p[k])
		nr.append(n[k])
		tg.append_array([along.x, along.y, along.z, 1.0])
		uv.append(Vector2(p[k].dot(along), -p[k].dot(up)) / TILE + off)
		col.append(c[k])
	# (the engine's front: clockwise, seen from the front)
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(out) + (p[2] - p[0]).cross(p[3] - p[0]).dot(out) < 0.0:
		idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	else:
		idx.append_array([b, b + 2, b + 1, b, b + 3, b + 2])


## One stone: its front's corners f (bottom left, bottom right, top right, top left, seen from the
## front), `out` of the wall, back to the corners b. open: which of its bottom, right, top and left
## sides show, and its back.
func stone(f: Array, b: Array, out: Vector3, open: Array, shade: Color, proud := 0.0) -> void:
	var off := Vector2(rng.randf(), rng.randf())
	var mid: Vector3 = (f[0] + f[1] + f[2] + f[3]) * 0.25
	var size := minf(f[0].distance_to(f[1]), f[0].distance_to(f[3]))
	var tip := (out + Vector3(rng.randf_range(-0.07, 0.07), rng.randf_range(-0.05, 0.05), rng.randf_range(-0.07, 0.07))).normalized()
	var set_ := proud + rng.randf_range(-0.02, 0.035)
	var inner := []
	var rim := []
	var rim_n := []
	for k in 4:
		var w := clampf(size * rng.randf_range(0.1, 0.24), 0.02, 0.11)
		var d: Vector3 = mid - f[k]
		var e1: Vector3 = (f[(k + 1) % 4] - f[k]).normalized()
		var e0: Vector3 = (f[(k + 3) % 4] - f[k]).normalized()
		inner.append(f[k] + (e1 + e0) * w + out * (set_ + rng.randf_range(-0.012, 0.012)))
		rim.append(f[k] - out * 0.05 + d * 0.008)
		rim_n.append((out - d.normalized() * 1.15).normalized())
	var dark := shade.darkened(0.55)
	var worn := shade.lightened(0.04)
	face(inner, [tip, tip, tip, tip], [shade, shade, worn, worn], off)
	for k in 4:
		var q := (k + 1) % 4
		var show: bool = open[k]
		var edge := shade.darkened(0.12) if show else dark
		var side: Vector3 = (out - (mid - (f[k] + f[q]) * 0.5).normalized() * 1.1).normalized()
		face([rim[k], rim[q], inner[q], inner[k]], [side, side, (side + tip).normalized(), (side + tip).normalized()], [edge, edge, shade, shade], off)
		if show:
			# (the top of a broken wall: uneven, mossy)
			var n: Vector3 = (((f[k] + f[q]) * 0.5) - mid)
			n = (n - out * n.dot(out)).normalized()
			var c := shade.darkened(0.08)
			if k == 2:
				c = shade.lerp(moss_col, moss * rng.randf_range(0.2, 1.0))
			var drop := n * rng.randf_range(-0.06, 0.03)
			face([rim[k], rim[q], b[q] + drop, b[k] + drop], [n, n, n, n], [c, c, c.darkened(0.1), c.darkened(0.1)], off)
	if open[4]:
		var bn := -out
		face([b[0], b[1], b[2], b[3]], [bn, bn, bn, bn], [dark, dark, shade.darkened(0.25), shade.darkened(0.25)], off)


## A stone's own shade: warmer, cooler, darker; greener near the ground (`low` 0..1).
func shade(low := 0.0) -> Color:
	var c := tint.darkened(rng.randf_range(0.0, 0.26)) if rng.randf() < 0.75 else tint.lightened(rng.randf_range(0.0, 0.12))
	var w := rng.randf_range(-0.03, 0.03)
	c = Color(c.r + w, c.g + w * 0.2, c.b - w * 1.2)
	return c.lerp(moss_col.darkened(0.15), clampf(low, 0.0, 1.0) * moss * rng.randf_range(0.2, 0.8))


## A wall's face, laid in the ruin's courses from s0 to s1 (m along it).
##   place(s, y, inner) -> Vector3: the wall's outer face there (inner: its back)
##   normal(s) -> Vector3
##   solid(s, y) -> bool: whether the wall still stands there
##   cuts(y0, y1) -> Array of [from, to]: openings to lay the stones up to (the arch, a slit)
##   foot(s) -> float: the ground's height
##   proud(y0, y1) -> float: a course set forward
## The random numbers drawn don't depend on what still stands: both zones' halves come out alike.
func wall(s0: float, s1: float, y_to: float, wide: Vector2, place: Callable, normal: Callable, solid: Callable, cuts: Callable, foot: Callable, proud: Callable, hollow := INF) -> void:
	for r in courses.size() - 1:
		var y0 := courses[r]
		var y1 := courses[r + 1]
		if y0 > y_to:
			break
		var gaps: Array = cuts.call(y0, y1)
		var ledge: float = proud.call(y0, y1)
		var s := s0
		while s < s1 - 0.01:
			var e := s + rng.randf_range(wide.x, wide.y)
			if e > s1 - wide.x * 0.6:
				e = s1
			var pieces := [Vector2(s, e)]
			var cut := [false, false]
			for g: Array in gaps:
				var left := []
				for p: Vector2 in pieces:
					if g[1] <= p.x or g[0] >= p.y:
						left.append(p)
						continue
					if g[0] - p.x > 0.1:
						left.append(Vector2(p.x, g[0]))
						cut[1] = true
					if p.y - g[1] > 0.1:
						left.append(Vector2(g[1], p.y))
						cut[0] = true
				pieces = left
			var keep := rng.state
			for p: Vector2 in pieces:
				var m := (p.x + p.y) * 0.5
				var ym := (y0 + y1) * 0.5
				var g: float = foot.call(m)
				if y1 < g - 0.35 or not solid.call(m, ym):
					continue
				var top: bool = not (solid.call(p.x + 0.05, y1 + 0.3) and solid.call(p.y - 0.05, y1 + 0.3) and solid.call(m, y1 + 0.75))
				var a_open: bool = cut[0] or p.x <= s0 + 0.01 or not solid.call(p.x - 0.35, ym) or not solid.call(p.x - 0.9, ym)
				var b_open: bool = cut[1] or p.y >= s1 - 0.01 or not solid.call(p.y + 0.35, ym) or not solid.call(p.y + 0.9, ym)
				var f := [place.call(p.x, y0, false), place.call(p.y, y0, false), place.call(p.y, y1, false), place.call(p.x, y1, false)]
				var b := [place.call(p.x, y0, true), place.call(p.y, y0, true), place.call(p.y, y1, true), place.call(p.x, y1, true)]
				stone(f, b, normal.call(m), [not gaps.is_empty(), b_open, top, a_open, y1 > hollow], shade(1.0 - (ym - g) / 1.6), ledge)
			rng.state = keep
			rng.randf()
			s = e


## A fallen stone lying about: a box with worn edges.
func fallen(c: Vector3, b: Basis, half: Vector3, sh: Color) -> void:
	for k in 3:
		for sg: float in [-1.0, 1.0]:
			var n: Vector3 = b[k] * sg
			var u: Vector3 = b[(k + 1) % 3] * half[(k + 1) % 3]
			var w: Vector3 = b[(k + 2) % 3] * half[(k + 2) % 3]
			var o := c + n * half[k]
			stone([o - u - w, o + u - w, o + u + w, o - u + w], [c, c, c, c], n, [false, false, false, false, false], sh, -0.02)


func mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nr
	a[Mesh.ARRAY_TANGENT] = tg
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static var _mat: StandardMaterial3D
static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.albedo_texture = load("res://assets/stone/hewn.png")
		_mat.albedo_color = Color(1.18, 1.18, 1.18)            # (the surface is a little under white)
		_mat.normal_enabled = true
		_mat.normal_texture = load("res://assets/stone/hewn_n.png")
		_mat.normal_scale = 1.0
		_mat.roughness = 0.95
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat
