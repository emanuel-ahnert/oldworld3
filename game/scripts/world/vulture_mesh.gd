class_name VultureMesh
extends RefCounted
## The vulture's parts for Bird (its joints and their places are Bird's): large enough to be seen
## close, so with a hooked beak, a bare head and neck, a ruff of down, feathers drawn by
## shaders/plumage and single feathers spread like fingers at the wings' ends.
## Body length 1, facing -Z.

enum { PLAIN, SCALES, LONG, SKIN, DOWN }      ## shaders/plumage's UV2.x

const HORN := Color(0.2, 0.18, 0.16)           ## the beak's tip
const CERE := Color(0.46, 0.47, 0.5)          ## its grey base
const DOWNY := Color(0.74, 0.65, 0.5)
static var _mat: ShaderMaterial


static func parts(k: Dictionary) -> Dictionary:
	return {"body": _body(k), "head": _head(k), "legs": _legs(k), "folded": _folded(k), "inner": _inner(k), "outer": _outer(k)}


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _done(st: SurfaceTool) -> ArrayMesh:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/plumage.gdshader")
	st.index()
	st.generate_normals()
	st.set_material(_mat)
	return st.commit()


static func _v(st: SurfaceTool, p: Vector3, c: Color, uv: Vector2, kind: int) -> void:
	st.set_color(c)
	st.set_uv(uv)
	st.set_uv2(Vector2(kind, 0))
	st.set_smooth_group(0)
	st.add_vertex(p)


## A tube through rings [middle, half width, half height], each square to the way through;
## `paint` (ring's place 0..1, up -1..1) -> colour; `uv`: how often the pattern goes round it and
## along it per unit of length.
static func _tube(st: SurfaceTool, rings: Array, paint: Callable, kind := PLAIN, uv := Vector2.ONE, seg := 14) -> void:
	var pts := []
	var along := 0.0
	for r in rings.size():
		var at: Vector3 = rings[r][0]
		var way := ((rings[mini(r + 1, rings.size() - 1)][0] as Vector3) - (rings[maxi(r - 1, 0)][0] as Vector3)).normalized()
		var side := Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.FORWARD
		var up := side.cross(way).normalized()
		if up.y < -0.01 or (absf(up.y) <= 0.01 and up.z > 0.0):
			up = -up
		side = up.cross(way).normalized()
		if side.x < 0.0:
			side = -side
		if r > 0:
			along += at.distance_to(rings[r - 1][0])
		var ring := []
		for s in seg + 1:
			var a := TAU * s / seg
			ring.append([at + side * cos(a) * float(rings[r][1]) + up * sin(a) * float(rings[r][2]),
				paint.call(float(r) / (rings.size() - 1), sin(a)), Vector2(float(s) / seg * uv.x, along * uv.y)])
		ring[seg][0] = ring[0][0]
		pts.append(ring)
	for r in rings.size() - 1:
		for s in seg:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var q: Array = pts[r + c.x][s + c.y]
				_v(st, q[0], q[1], q[2], kind)


## A four-cornered piece a b (near) c d (far), its pattern from `uv0` to `uv1`.
static func _piece(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, near: Color, far: Color, kind: int, uv0: Vector2, uv1: Vector2) -> void:
	for q: Array in [[a, near, uv0], [b, near, Vector2(uv1.x, uv0.y)], [c, far, uv1], [a, near, uv0], [c, far, uv1], [d, far, Vector2(uv0.x, uv1.y)]]:
		_v(st, q[0], q[1], q[2], kind)


## A single long feather from `root` along `way`, `len` long, bending up toward its end.
static func _feather(st: SurfaceTool, root: Vector3, way: Vector3, across: Vector3, len: float, wide: float, bend: float, col: Color, id: int) -> void:
	var last_l := Vector3.ZERO
	var last_r := Vector3.ZERO
	var n := 5
	for i in n + 1:
		var u := float(i) / n
		var w := wide * (0.5 + 0.5 * smoothstep(0.0, 0.3, u)) * sqrt(maxf(0.0, 1.0 - pow(u, 6.0))) * (1.0 - 0.3 * u)
		var at := root + way * len * u + Vector3.UP * bend * u * u
		var l := at - across * w
		var r := at + across * w
		if i > 0:
			var v0 := (u - 1.0 / n) * len * 14.0
			_piece(st, last_l, last_r, r, l, col.darkened(0.12 * (u - 1.0 / n)), col.darkened(0.12 * u), LONG, Vector2(id + 0.001, v0), Vector2(id + 0.999, u * len * 14.0))
		last_l = l
		last_r = r


static func _body(k: Dictionary) -> ArrayMesh:
	var st := _begin()
	var rings := []
	for r: Array in [[-0.27, 0.075, 0.01, 0.01], [-0.25, 0.07, 0.055, 0.055], [-0.2, 0.05, 0.09, 0.095], [-0.13, 0.025, 0.12, 0.13], [-0.04, 0.0, 0.135, 0.145],
			[0.05, 0.0, 0.127, 0.135], [0.14, 0.015, 0.1, 0.104], [0.21, 0.03, 0.068, 0.066], [0.27, 0.037, 0.04, 0.032], [0.31, 0.038, 0.004, 0.004]]:
		rings.append([Vector3(0, r[1], r[0]), r[2], r[3]])
	_tube(st, rings, func(u: float, up: float) -> Color:
		var under: Color = (k.breast as Color).lerp(k.belly, smoothstep(0.3, 0.6, u))
		return under.lerp(k.back, smoothstep(-0.1, 0.5, up)), SCALES, Vector2(22, 27), 20)
	# The bare neck, bent forward and up out of the ruff.
	_tube(st, [[Vector3(0, 0.05, -0.2), 0.062, 0.064], [Vector3(0, 0.062, -0.26), 0.046, 0.05], [Vector3(0, 0.082, -0.305), 0.036, 0.04],
			[Vector3(0, 0.11, -0.345), 0.032, 0.036], [Vector3(0, 0.135, -0.375), 0.031, 0.034]],
		func(u: float, up: float) -> Color: return (k.bald as Color).lerp((k.bald as Color).darkened(0.2), clampf(-up, 0.0, 1.0)).lerp(DOWNY, 0.35 * (1.0 - u)), SKIN, Vector2(18, 95), 16)
	# The ruff: tufts of down round the neck's foot, in three uneven rings.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for ring in 3:
		var n := 17 - ring * 2
		for i in n:
			var a := TAU * (i + 0.5 * (ring % 2)) / n + rng.randf_range(-0.1, 0.1)
			var out := Vector3(cos(a), sin(a), 0)
			var rad := 0.076 - 0.012 * ring
			var root := Vector3(0, 0.052 + 0.006 * ring, -0.2 - 0.024 * ring) + out * rad
			var low := clampf(-out.y, 0.0, 1.0)                    # (clear of the breast)
			var tip := root + out * (rng.randf_range(0.026, 0.044) + 0.026 * low) + Vector3(0, -0.006, 0.034 - 0.03 * low + rng.randf_range(-0.012, 0.016))
			var mid := root.lerp(tip, 0.55) + out * 0.012
			var col := DOWNY.lerp(Color(0.86, 0.78, 0.64), rng.randf()).darkened(0.1 * ring + 0.12 * clampf(-out.y, 0.0, 1.0))
			_tube(st, [[root - out * 0.02 - Vector3(0, 0, 0.012), 0.012, 0.01], [root, 0.019, 0.013], [mid, 0.019, 0.012], [tip, 0.003, 0.003]],
				func(_u: float, _up: float) -> Color: return col, DOWN, Vector2(4, 60), 7)
	# The tail: twelve feathers in a short fan.
	for i in 12:
		var x := (i - 5.5) / 5.5
		var way := Vector3(x * 0.32, -0.04, 1.0).normalized()
		_feather(st, Vector3(x * 0.026, 0.045 - 0.006 * absf(x) - 0.0012 * (i % 2), 0.2), way, Vector3(1, 0, -x * 0.32).normalized(), 0.225 - 0.025 * absf(x), 0.022, -0.012, k.wing, i)
	return _done(st)


## The long bare head: brow, eye, and the deep beak hooked down at its end over the lower one.
static func _head(k: Dictionary) -> ArrayMesh:
	var st := _begin()
	var bald: Color = k.bald
	_tube(st, [[Vector3(0, 0.002, 0.03), 0.006, 0.006], [Vector3(0, 0.004, 0.022), 0.026, 0.028], [Vector3(0, 0.008, 0.0), 0.037, 0.039], [Vector3(0, 0.012, -0.028), 0.0405, 0.0415],
			[Vector3(0, 0.011, -0.055), 0.036, 0.038], [Vector3(0, 0.007, -0.078), 0.029, 0.033], [Vector3(0, 0.004, -0.096), 0.0235, 0.0295]],
		func(u: float, up: float) -> Color: return bald.lerp(k.head, u).lerp(bald.darkened(0.25), clampf(-up, 0.0, 1.0) * 0.6), SKIN, Vector2(18, 95), 18)
	# The upper beak: the cere, then horn, high and narrow, its point turned straight down.
	var horn := func(u: float, up: float) -> Color:
		var c: Color = CERE.lerp(Color(0.36, 0.33, 0.29), smoothstep(0.2, 0.36, u)).lerp(HORN, smoothstep(0.5, 0.9, u))
		return c.lightened(0.1 * clampf(up, 0.0, 1.0)).darkened(0.35 * clampf(-up, 0.0, 1.0))
	_tube(st, [[Vector3(0, 0.005, -0.09), 0.0235, 0.0275], [Vector3(0, 0.006, -0.104), 0.0225, 0.027], [Vector3(0, 0.005, -0.119), 0.0195, 0.0235], [Vector3(0, 0.004, -0.136), 0.0175, 0.0235],
			[Vector3(0, 0.0, -0.153), 0.0155, 0.0225], [Vector3(0, -0.0085, -0.169), 0.0125, 0.0185], [Vector3(0, -0.021, -0.179), 0.0095, 0.0135],
			[Vector3(0, -0.035, -0.1815), 0.0062, 0.0085], [Vector3(0, -0.047, -0.179), 0.0032, 0.0042], [Vector3(0, -0.054, -0.176), 0.0006, 0.0008]], horn, PLAIN, Vector2.ONE, 14)
	# The lower one, shorter, shut under it.
	_tube(st, [[Vector3(0, -0.017, -0.08), 0.02, 0.012], [Vector3(0, -0.0215, -0.105), 0.0165, 0.0095], [Vector3(0, -0.0235, -0.135), 0.0125, 0.008], [Vector3(0, -0.0225, -0.157), 0.0075, 0.006], [Vector3(0, -0.02, -0.166), 0.001, 0.001]],
		func(u: float, _up: float) -> Color: return CERE.darkened(0.25).lerp(HORN, u), PLAIN, Vector2.ONE, 10)
	for side: float in [-1.0, 1.0]:
		var ball := func(at: Vector3, r: float, stretch: float, col: Color) -> void:
			var g := []
			for i in 6:
				var a := PI * i / 5.0
				g.append([at + Vector3(0, 0, -cos(a) * r * stretch), maxf(sin(a) * r, 0.0002), maxf(sin(a) * r, 0.0002)])
			_tube(st, g, func(_u: float, _up: float) -> Color: return col, PLAIN, Vector2.ONE, 9)
		ball.call(Vector3(side * 0.0315, 0.0165, -0.052), 0.0088, 1.0, Color(0.42, 0.24, 0.1))            # iris
		ball.call(Vector3(side * 0.0372, 0.0165, -0.0535), 0.0046, 1.0, Color(0.01, 0.01, 0.01))         # pupil
		# The brow, a fold hanging over the eye from the front.
		_tube(st, [[Vector3(side * 0.022, 0.027, -0.082), 0.003, 0.003], [Vector3(side * 0.0315, 0.0275, -0.064), 0.0065, 0.0055], [Vector3(side * 0.036, 0.0275, -0.047), 0.006, 0.0052], [Vector3(side * 0.035, 0.023, -0.03), 0.002, 0.002]],
			func(_u: float, _up: float) -> Color: return bald.darkened(0.12), SKIN, Vector2(5, 95), 8)
		ball.call(Vector3(side * 0.0205, 0.011, -0.108), 0.0034, 2.0, Color(0.03, 0.025, 0.025))         # nostril
	return _done(st)


## Feathered thighs, thick grey shanks and long toes with claws.
static func _legs(k: Dictionary) -> ArrayMesh:
	var st := _begin()
	var grey := Color(0.4, 0.37, 0.34)
	for side: float in [-1.0, 1.0]:
		var x := side * 0.055
		_tube(st, [[Vector3(x, 0.2, 0.03), 0.05, 0.055], [Vector3(x, 0.15, 0.02), 0.043, 0.05], [Vector3(x, 0.105, 0.008), 0.027, 0.03], [Vector3(x, 0.08, 0.002), 0.012, 0.012]],
			func(_u: float, _up: float) -> Color: return (k.belly as Color).darkened(0.1), SCALES, Vector2(8, 26), 10)
		_tube(st, [[Vector3(x, 0.095, 0.004), 0.0125, 0.0125], [Vector3(x, 0.05, 0.0), 0.011, 0.012], [Vector3(x, 0.008, 0.0), 0.0135, 0.014]],
			func(_u: float, _up: float) -> Color: return grey, SKIN, Vector2(8, 120), 8)
		for toe: float in [-0.55, 0.0, 0.55, PI]:
			var to := Vector3(sin(toe), 0, -cos(toe)) * (0.075 if toe != PI else 0.045)
			var foot := Vector3(x, 0.009, 0)
			_tube(st, [[foot, 0.009, 0.009], [foot + to * 0.6 + Vector3(0, 0.003, 0), 0.0075, 0.0075], [foot + to, 0.006, 0.006], [foot + to * 1.18 + Vector3(0, -0.004, 0), 0.0035, 0.0035], [foot + to * 1.3 + Vector3(0, -0.012, 0), 0.0005, 0.0005]],
				func(u: float, _up: float) -> Color: return grey if u < 0.6 else Color(0.06, 0.055, 0.05), PLAIN, Vector2.ONE, 7)
	return _done(st)


## The right wing folded along the side: the coverts' scales, then the long feathers' ends
## crossing over the tail.
static func _folded(k: Dictionary) -> ArrayMesh:
	var st := _begin()
	var wing: Color = k.wing
	var at := func(u: float, v: float) -> Vector3:                 # u shoulder .. tip, v -1 under .. 1 over
		var wide := 0.118 * pow(sin(PI * clampf(u * 0.84 + 0.12, 0.0, 1.0)), 0.7) * (1.0 - u * 0.3)
		var z := lerpf(-0.2, 0.24, u)
		var out := 0.143 * sqrt(clampf(1.0 - pow((z + 0.03) / 0.42, 2.0), 0.0, 1.0)) + 0.014 - 0.04 * v * v * (1.0 - u) - 0.02 * u
		return Vector3(out, 0.04 + wide * v - 0.01 * u, z)
	var n := 12
	for i in n:
		for j in 6:
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			var v0 := j / 3.0 - 1.0
			var v1 := (j + 1) / 3.0 - 1.0
			var c0 := (k.bar as Color).lerp(wing, smoothstep(0.2, 0.75, u0))
			var c1 := (k.bar as Color).lerp(wing, smoothstep(0.2, 0.75, u1))
			_piece(st, at.call(u0, v0), at.call(u0, v1), at.call(u1, v1), at.call(u1, v0), c0, c1, SCALES, Vector2(j * 1.2, u0 * 11.0), Vector2((j + 1) * 1.2, u1 * 11.0))
	for i in 9:
		var v := lerpf(-0.8, 0.75, i / 8.0)
		var root: Vector3 = at.call(0.6 + 0.02 * (i % 2), v)
		var end := Vector3(0.05 + 0.004 * i, 0.045 + 0.012 * v, 0.4 - 0.016 * absf(i - 3.0))
		_feather(st, root + Vector3(0.004 + 0.0012 * i, 0, 0), (end - root).normalized(), Vector3(0.12, 1.0, 0).normalized(), root.distance_to(end), 0.021, 0.0, wing.darkened(0.1), i)
	return _done(st)


const SPAN_IN := 0.42            ## the shoulder to the wrist (Bird: 0.3 * span)
const DEEP := 0.33               ## the wing's depth there


## A spread wing, shoulder to wrist: coverts over a row of long feathers.
static func _inner(k: Dictionary) -> ArrayMesh:
	var st := _begin()
	_vane(st, k, 0.0, SPAN_IN, func(u: float) -> float: return -0.05 - 0.04 * sin(u * PI * 0.6), func(u: float) -> float: return DEEP * (0.92 + 0.12 * sin(u * PI)), 9)
	return _done(st)


## Wrist to tip: the vane narrowing, then seven feathers spread like fingers.
static func _outer(k: Dictionary) -> ArrayMesh:
	var st := _begin()
	var lead := func(u: float) -> float: return -0.088 + 0.03 * u * u
	_vane(st, k, 0.0, 0.26, lead, func(u: float) -> float: return DEEP * (0.95 - 0.2 * u), 6)
	for i in 7:
		var f := i / 6.0
		var a := lerpf(-0.06, 0.95, f)                      # the first straight out, the last back
		var way := Vector3(cos(a), 0, sin(a))
		var root := Vector3(0.235 - 0.03 * f, 0.012 - 0.0015 * i, lerpf(-0.045, 0.13, f))
		_feather(st, root, way, Vector3(-sin(a), 0, cos(a)), lerpf(0.33, 0.2, f * f), 0.021, 0.05 * (1.0 - 0.6 * f), (k.wing as Color).darkened(0.15), i + 3)
	return _done(st)


static func _vane(st: SurfaceTool, k: Dictionary, x0: float, x1: float, lead: Callable, deep: Callable, feathers: int) -> void:
	var n := feathers
	var wing: Color = k.wing
	var bar: Color = k.bar
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var a := Vector3(lerpf(x0, x1, u0), 0, lead.call(u0))
		var b := Vector3(lerpf(x0, x1, u1), 0, lead.call(u1))
		var c0: float = deep.call(u0)
		var c1: float = deep.call(u1)
		# Coverts: rounded over the arm, three strips.
		var y := [0.0, 0.026, 0.03, 0.022]
		var at := [0.0, 0.12, 0.34, 0.56]
		var per := (x1 - x0) / n * 21.0
		for j in 3:
			var p0 := a + Vector3(0, y[j], c0 * at[j])
			var p1 := b + Vector3(0, y[j], c1 * at[j])
			var p2 := b + Vector3(0, y[j + 1], c1 * at[j + 1])
			var p3 := a + Vector3(0, y[j + 1], c0 * at[j + 1])
			_piece(st, p0, p1, p2, p3, bar.lerp(wing, at[j]), bar.lerp(wing, at[j + 1]), SCALES, Vector2(i * per, at[j] * 7.0), Vector2((i + 1) * per, at[j + 1] * 7.0))
		# The long feathers under their edge, each a little over the next.
		var mid := a.lerp(b, 0.5)
		var len := lerpf(c0, c1, 0.5)
		_feather(st, mid + Vector3(0, 0.017 - 0.002 * (i % 2), len * 0.46), Vector3(0.06, -0.05, 1.0).normalized(), Vector3(1, 0.05, -0.06).normalized(), len * 0.56, (x1 - x0) / n * 0.68, 0.004, wing.darkened(0.08), i)
	# The underside of the arm, paler.
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var a := Vector3(lerpf(x0, x1, u0), 0, lead.call(u0))
		var b := Vector3(lerpf(x0, x1, u1), 0, lead.call(u1))
		var d := Vector3(0, 0.004, 0)
		_piece(st, a, b, b + d + Vector3(0, 0, float(deep.call(u1)) * 0.5), a + d + Vector3(0, 0, float(deep.call(u0)) * 0.5), DOWNY.darkened(0.35), bar, SCALES, Vector2(i * 1.0, 0), Vector2(i + 1.0, 3.5))
