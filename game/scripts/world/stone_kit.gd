class_name StoneKit
extends RefCounted
## Builds in stone and wood from a plan: walls with battlements, towers, gatehouses, halls, roofs
## (Fortress: the towns' walls; Castle). Everything goes into one mesh, a surface per material (the
## houses' own: TownHouse.MATS), and one collision shape of the same faces; so a whole castle is a
## handful of draw calls. All in the kit's own space: y 0 the ground inside the walls.

const TILE := {"ashlar": 3.0, "field": 3.4, "rubble": 3.4, "mud": 3.5, "wall": 3.0, "stone": 3.0, "slate": 1.6, "tile": 1.6, "clay": 1.6,
	"timber": 1.2, "board": 1.4, "log": 1.0, "paint": 1.4, "thatch": 2.4, "cobble": 1.7, "cloth": 1.0, "canvas": 2.5, "straw": 1.0, "shingle": 1.3, "white": 3.0, "dome": 3.0,
	"icewall": 3.0, "brass": 3.0, "blackstone": 3.0, "bonewall": 3.2, "marble": 3.0}
## Stone laid stone by stone by shaders/masonry, not a picture of a wall: its four colours, the usual
## stone's length and height (m), how roughly it is laid (0 squared blocks .. 1 field stones).
const MASONRY := {
	"field": [[Color(0.53, 0.50, 0.43), Color(0.45, 0.45, 0.43), Color(0.60, 0.55, 0.45), Color(0.395, 0.40, 0.405)], Vector2(0.52, 0.34), 1.0],
	"rubble": [[Color(0.66, 0.59, 0.46), Color(0.58, 0.52, 0.42), Color(0.72, 0.66, 0.54), Color(0.55, 0.43, 0.31)], Vector2(0.58, 0.3), 0.65],
	"ashlar": [[Color(0.57, 0.55, 0.51), Color(0.51, 0.50, 0.48), Color(0.62, 0.59, 0.53), Color(0.465, 0.465, 0.455)], Vector2(0.86, 0.42), 0.12],
	"blackstone": [[Color(0.17, 0.155, 0.16), Color(0.13, 0.125, 0.135), Color(0.2, 0.18, 0.175), Color(0.11, 0.105, 0.12)], Vector2(0.9, 0.46), 0.15],
	"cobble": [[Color(0.47, 0.45, 0.42), Color(0.40, 0.40, 0.40), Color(0.53, 0.49, 0.43), Color(0.36, 0.36, 0.355)], Vector2(0.24, 0.24), 1.0]}
## A face this narrow (m) is one row of stones along its length: a step, a coping, a door's frame.
const COURSE := 0.62
const CELL := 3.4                  ## m: a big face is cut up this fine, each corner its own shade

var surf := {}                     ## material -> [vertices, normals, uvs, colours, indices, each face's course (masonry)]
var solid := PackedVector3Array()  ## the collision's triangles
var hard := true                   ## what is added now can be bumped into
var rng := RandomNumberGenerator.new()
var at := Transform3D.IDENTITY     ## where what is added now stands
var _n := FastNoiseLite.new()
var quarry := ""                   ## what the walls are of: the dressed stone ("ashlar") is cut from the same
var _own := 0
var foot_dark := true              ## walls darker and mossy near the ground


func _init(seed: int) -> void:
	rng.seed = seed
	_n.seed = seed
	_n.frequency = 0.11
	_n.fractal_octaves = 3


## A four-sided face: bottom left, bottom right, top right, top left as seen from its front. Of
## masonry: `course` 1 one row of stones, 0 laid in the wall's courses, -1 by its breadth; `from`: how
## far along (m) it starts (the faces round a tower go on from each other).
func quad(mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, shade := 1.0, course := -1, from := NAN) -> void:
	var w := maxf(a.distance_to(b), d.distance_to(c))
	var h := maxf(a.distance_to(d), b.distance_to(c))
	var nx := maxi(1, ceili(w / CELL))
	var ny := maxi(1, ceili(h / CELL))
	var n := (b - a).cross(d - a)
	if n.length() < 0.00001:
		n = (c - b).cross(d - b)
	n = (at.basis * n).normalized()
	var s := _surface(mat)
	var right := Vector3.UP.cross(n)
	right = right.normalized() if right.length() > 0.2 else Vector3.RIGHT
	var up := n.cross(right)
	var tile := float(TILE.get(mat, 2.0))
	var masonry := MASONRY.has(mat)
	var single := masonry and (course == 1 or (course < 0 and minf(w, h) < COURSE))
	var mark := Vector2.ZERO
	if masonry:
		if absf(n.y) > 0.8 and c != d:
			# A floor, a wall's top: laid along its own edge.
			right = (at.basis * (b - a)).normalized()
			up = n.cross(right)
		if single:
			_own = (_own + 1) % 1000
			mark = Vector2(minf(w, h), minf(maxf(w, h), 99.0) + 100.0 * _own)
	var base: int = s[0].size()
	var moss := foot_dark and mat in ["ashlar", "field", "rubble", "stone", "mud"]
	for j in ny + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var v := float(j) / ny
			var p := at * a.lerp(b, u).lerp(d.lerp(c, u), v)
			s[0].append(p)
			s[1].append(n)
			if single:
				s[2].append(Vector2(u * w, v * h) if w >= h else Vector2(v * h, u * w))
			elif masonry:
				s[2].append(Vector2(p.dot(right) if is_nan(from) else from + (p - at * a).dot(right), p.y if absf(n.y) < 0.5 else p.dot(up)))
			else:
				s[2].append(Vector2(p.dot(right), -p.dot(up)) / tile)
			s[5].append(mark)
			var t := shade * (0.9 + 0.22 * _n.get_noise_3d(p.x, p.y * 1.4, p.z))
			var col := Color(t, t, t)
			if moss:
				var low := 1.0 - smoothstep(0.0, 2.6, p.y)
				col = col.lerp(Color(t * 0.66, t * 0.7, t * 0.55), low * (0.55 + 0.6 * _n.get_noise_2d(p.x * 3.0, p.z * 3.0)))
			s[3].append(col)
	for j in ny:
		for i in nx:
			var q := base + j * (nx + 1) + i
			s[4].append_array([q, q + nx + 1, q + nx + 2, q, q + nx + 2, q + 1])
	if hard:
		solid.append_array([at * a, at * d, at * c, at * a, at * c, at * b])


func tri(mat: String, a: Vector3, b: Vector3, c: Vector3, shade := 1.0) -> void:
	quad(mat, a, b, c, c, shade, 0)


func _surface(mat: String) -> Array:
	if not surf.has(mat):
		surf[mat] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array(), PackedVector2Array()]
	return surf[mat]


## A box, its base's middle at `p`, turned by `yaw`; without its underside.
func box(mat: String, p: Vector3, size: Vector3, yaw := 0.0, shade := 1.0, under := false) -> void:
	var b := Basis(Vector3.UP, yaw)
	var x := b * Vector3(size.x * 0.5, 0, 0)
	var z := b * Vector3(0, 0, size.z * 0.5)
	var y := Vector3(0, size.y, 0)
	quad(mat, p - x + z, p + x + z, p + x + z + y, p - x + z + y, shade)
	quad(mat, p + x - z, p - x - z, p - x - z + y, p + x - z + y, shade)
	quad(mat, p + x + z, p + x - z, p + x - z + y, p + x + z + y, shade)
	quad(mat, p - x - z, p - x + z, p - x + z + y, p - x - z + y, shade)
	quad(mat, p - x + z + y, p + x + z + y, p + x - z + y, p - x - z + y, shade * 1.04)
	if under:
		quad(mat, p - x - z, p + x - z, p + x + z, p - x + z, shade * 0.7)


## A round wall, radius r0 at y0 to r1 at y1, `n` sides; `inward`: seen from inside.
func tube(mat: String, c: Vector3, r0: float, r1: float, y0: float, y1: float, n := 16, inward := false, shade := 1.0) -> void:
	for k in n:
		var a := TAU * k / n
		var b := TAU * (k + 1) / n
		var da := Vector3(sin(a), 0, cos(a))
		var db := Vector3(sin(b), 0, cos(b))
		var q := [c + da * r0 + Vector3.UP * y0, c + db * r0 + Vector3.UP * y0, c + db * r1 + Vector3.UP * y1, c + da * r1 + Vector3.UP * y1]
		var l := (q[1] as Vector3).distance_to(q[0])
		var round_ := 0 if y1 - y0 > COURSE else -1
		if inward:
			quad(mat, q[1], q[0], q[3], q[2], shade, round_, -l * (k + 1))
		else:
			quad(mat, q[0], q[1], q[2], q[3], shade, round_, l * k)


func disc(mat: String, c: Vector3, r: float, n := 16, shade := 1.0) -> void:
	for k in n:
		var a := TAU * k / n
		var b := TAU * (k + 1) / n
		tri(mat, c, c + Vector3(sin(a), 0, cos(a)) * r, c + Vector3(sin(b), 0, cos(b)) * r, shade)


## A pointed roof over `n` sides: n 4 a square tower's (half its breadth r), else round.
func spire(mat: String, c: Vector3, r: float, h: float, n := 16, yaw := 0.0) -> void:
	var was := hard
	hard = false
	var off := PI / 4.0 if n == 4 else 0.0
	var rr := r * (sqrt(2.0) if n == 4 else 1.0)
	for k in n:
		var a := TAU * k / n + off + yaw
		var b := TAU * (k + 1) / n + off + yaw
		var da := Vector3(sin(a), 0, cos(a)) * rr
		var db := Vector3(sin(b), 0, cos(b)) * rr
		tri(mat, c + da, c + db, c + Vector3.UP * h, 0.9 + 0.2 * fposmod(k * 0.37, 1.0))
		quad("timber", c + db * 0.9 - Vector3.UP * 0.02, c + da * 0.9 - Vector3.UP * 0.02, c + da, c + db, 0.6)
	hard = was


## Battlements along a line p0 -> p1 at height y (the wall's outer face on the right going along it):
## a breastwork and merlons on it, `thick` m deep inward.
func merlons(mat: String, p0: Vector3, p1: Vector3, y: float, thick := 0.5, breast := 0.9, high := 0.85) -> void:
	var l := Vector2(p1.x - p0.x, p1.z - p0.z).length()
	if l < 0.4:
		return
	var dir := Vector3(p1.x - p0.x, 0, p1.z - p0.z) / l
	var out := Vector3(-dir.z, 0, dir.x)
	var yaw := atan2(out.x, out.z)
	var mid := (p0 + p1) * 0.5
	mid.y = y
	box(mat, mid - out * thick * 0.5, Vector3(l, breast, thick), yaw, 0.97)
	var n := maxi(1, roundi(l / 1.9))
	var was := hard
	hard = false
	for k in n:
		var c := p0 + dir * (l * (k + 0.5) / n)
		c.y = y + breast
		box(mat, c - out * thick * 0.5, Vector3(l / n * 0.56, high, thick), yaw, 1.02)
	hard = was


## Battlements round a tower's top.
func crown(mat: String, c: Vector3, r: float, y: float, n := 16) -> void:
	tube(mat, c, r, r, y, y + 0.9, n)
	tube(mat, c, r - 0.45, r - 0.45, y, y + 0.9, n, true)
	var was := hard
	hard = false
	for k in n:
		var a := TAU * k / n
		var b := TAU * (k + 1) / n
		var da := Vector3(sin(a), 0, cos(a))
		var db := Vector3(sin(b), 0, cos(b))
		var u := Vector3.UP * (y + 0.9)
		quad(mat, c + da * r + u, c + db * r + u, c + db * (r - 0.45) + u, c + da * (r - 0.45) + u)
	var m := maxi(5, roundi(TAU * r / 1.9))
	for k in m:
		var a := TAU * (k + 0.5) / m
		box(mat, c + Vector3(sin(a), 0, cos(a)) * (r - 0.225) + Vector3.UP * (y + 0.9), Vector3(TAU * r / m * 0.54, 0.85, 0.45), a, 1.02)
	hard = was


## A wall standing at z 0 .. -thick of the frame `at`, from x -w/2 to w/2, h high, with an arched
## opening `aw` broad and `ah` high (its top a half circle) in the middle.
func arch(mat: String, w: float, h: float, thick: float, aw: float, ah: float, trim := "") -> void:
	var z0 := Vector3.ZERO
	var z1 := Vector3(0, 0, -thick)
	for side: float in [-1.0, 1.0]:
		var xa := minf(side * w * 0.5, side * aw * 0.5)
		var xb := maxf(side * w * 0.5, side * aw * 0.5)
		quad(mat, Vector3(xa, 0, 0), Vector3(xb, 0, 0), Vector3(xb, h, 0), Vector3(xa, h, 0))
		quad(mat, Vector3(xb, 0, 0) + z1, Vector3(xa, 0, 0) + z1, Vector3(xa, h, 0) + z1, Vector3(xb, h, 0) + z1)
	var spring := ah - aw * 0.5
	var jx := aw * 0.5
	quad(mat, Vector3(-jx, 0, 0), Vector3(-jx, 0, 0) + z1, Vector3(-jx, spring, 0) + z1, Vector3(-jx, spring, 0), 0.72)
	quad(mat, Vector3(jx, 0, 0) + z1, Vector3(jx, 0, 0), Vector3(jx, spring, 0), Vector3(jx, spring, 0) + z1, 0.72)
	var n := 10
	for k in n:
		var a := PI - PI * k / n
		var b := PI - PI * (k + 1) / n
		var pa := Vector3(cos(a) * jx, spring + sin(a) * jx, 0)
		var pb := Vector3(cos(b) * jx, spring + sin(b) * jx, 0)
		quad(mat, pa + z0, pb + z0, Vector3(pb.x, h, 0), Vector3(pa.x, h, 0), 1.0, 0)
		quad(mat, pb + z1, pa + z1, Vector3(pa.x, h, 0) + z1, Vector3(pb.x, h, 0) + z1, 1.0, 0)
		quad(mat, pa + z1, pb + z1, pb + z0, pa + z0, 0.6, 1)
		if trim != "":
			# (the arch's own stones, a little proud of the wall)
			var oa := pa + Vector3(cos(a), sin(a), 0) * 0.55
			var ob := pb + Vector3(cos(b), sin(b), 0) * 0.55
			var fwd := Vector3(0, 0, 0.09)
			var was := hard
			hard = false
			var sh := 0.93 if k % 2 == 0 else 1.1
			quad(trim, pa + fwd, pb + fwd, ob + fwd, oa + fwd, sh)
			quad(trim, oa + fwd, ob + fwd, ob, oa, sh * 0.9)
			hard = was
	quad(mat, Vector3(-w * 0.5, h, 0), Vector3(w * 0.5, h, 0), Vector3(w * 0.5, h, 0) + z1, Vector3(-w * 0.5, h, 0) + z1)
	quad(mat, Vector3(w * 0.5, 0, 0), Vector3(w * 0.5, 0, 0) + z1, Vector3(w * 0.5, h, 0) + z1, Vector3(w * 0.5, h, 0))
	quad(mat, Vector3(-w * 0.5, 0, 0) + z1, Vector3(-w * 0.5, 0, 0), Vector3(-w * 0.5, h, 0), Vector3(-w * 0.5, h, 0) + z1)


## Two walls and a saddle roof over a house w (x) by d (z), its ridge along x ("long": the gables at
## both ends); base at y 0 of `at`, walls h high, the roof rising `rise` more.
func hall(wall: String, roof: String, w: float, d: float, h: float, rise: float, over := 0.5) -> void:
	var x := w * 0.5
	var z := d * 0.5
	quad(wall, Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(x, h, z), Vector3(-x, h, z))
	quad(wall, Vector3(x, 0, -z), Vector3(-x, 0, -z), Vector3(-x, h, -z), Vector3(x, h, -z))
	for s: float in [-1.0, 1.0]:
		var p := [Vector3(s * x, 0, s * z), Vector3(s * x, 0, -s * z), Vector3(s * x, h, -s * z), Vector3(s * x, h, s * z)]
		quad(wall, p[0], p[1], p[2], p[3])
		tri(wall, p[3], p[2], Vector3(s * x, h + rise, 0))
	var drop := over * rise / z
	var t := 0.22
	for s: float in [-1.0, 1.0]:
		var e0 := Vector3(-x - over, h - drop, s * (z + over))
		var e1 := Vector3(x + over, h - drop, s * (z + over))
		var r0 := Vector3(-x - over, h + rise, 0)
		var r1 := Vector3(x + over, h + rise, 0)
		var u := Vector3.UP * t
		# (in courses, each its own shade)
		var n := maxi(3, roundi(Vector2(z + over, rise + drop).length() / 0.9))
		for k in n:
			var f0 := float(k) / n
			var f1 := float(k + 1) / n
			var sh := 0.86 + 0.2 * rng.randf()
			if s > 0.0:
				quad(roof, e0.lerp(r0, f0) + u, e1.lerp(r1, f0) + u, e1.lerp(r1, f1) + u, e0.lerp(r0, f1) + u, sh)
			else:
				quad(roof, e1.lerp(r1, f0) + u, e0.lerp(r0, f0) + u, e0.lerp(r0, f1) + u, e1.lerp(r1, f1) + u, sh)
		var was := hard
		hard = false
		if s > 0.0:
			quad("timber", e0, e1, e1 + u, e0 + u, 0.8)
			quad("timber", e1, e0, r0, r1, 0.5)
		else:
			quad("timber", e1, e0, e0 + u, e1 + u, 0.8)
			quad("timber", e0, e1, r1, r0, 0.5)
		for sx: float in [-1.0, 1.0]:
			# (the barge boards on the gables)
			var e := e1 if sx > 0.0 else e0
			var r := r1 if sx > 0.0 else r0
			if sx * s > 0.0:
				quad("timber", e - u * 0.6, r - u * 0.6, r + u, e + u, 0.85)
			else:
				quad("timber", r - u * 0.6, e - u * 0.6, e + u, r + u, 0.85)
		hard = was
	quad(roof, Vector3(-x - over, h + rise + t * 0.9, 0.18), Vector3(x + over, h + rise + t * 0.9, 0.18), Vector3(x + over, h + rise + t * 1.5, 0), Vector3(-x - over, h + rise + t * 1.5, 0), 0.8)
	quad(roof, Vector3(x + over, h + rise + t * 0.9, -0.18), Vector3(-x - over, h + rise + t * 0.9, -0.18), Vector3(-x - over, h + rise + t * 1.5, 0), Vector3(x + over, h + rise + t * 1.5, 0), 0.8)


## A window on the wall whose face is at `p`, looking along `out`: a stone frame, the panes in it;
## `slit`: an arrow slit, dark.
func window(p: Vector3, out: Vector3, w: float, h: float, frame := "ashlar", slit := false, lit := "glass") -> void:
	var was := hard
	hard = false
	var yaw := atan2(out.x, out.z)
	var r := Basis(Vector3.UP, yaw) * Vector3(1, 0, 0)
	var f := 0.06 if slit else 0.16
	var o := p + out * 0.03
	quad("dark" if slit else lit, o - r * w * 0.5, o + r * w * 0.5, o + r * w * 0.5 + Vector3.UP * h, o - r * w * 0.5 + Vector3.UP * h)
	if slit:
		quad(frame, p + out * 0.015 - r * (w * 0.5 + 0.16) - Vector3.UP * 0.16, p + out * 0.015 + r * (w * 0.5 + 0.16) - Vector3.UP * 0.16,
			p + out * 0.015 + r * (w * 0.5 + 0.16) + Vector3.UP * (h + 0.16), p + out * 0.015 - r * (w * 0.5 + 0.16) + Vector3.UP * (h + 0.16), 1.12)
		hard = was
		return
	for s: float in [-1.0, 1.0]:
		box(frame, p + r * s * (w * 0.5 + f * 0.5) - Vector3.UP * 0.02, Vector3(f, h + 0.02, 0.22), yaw, 1.1)
	box(frame, p + Vector3.UP * h, Vector3(w + f * 2.4, f * 1.3, 0.28), yaw, 1.12, true)
	box(frame, p - Vector3.UP * f, Vector3(w + f * 2.8, f, 0.34), yaw, 1.05, true)
	if lit == "glass":
		box("timber", p + out * 0.03, Vector3(0.07, h, 0.08), yaw, 0.7)
		box("timber", p + out * 0.03 + Vector3.UP * h * 0.55, Vector3(w, 0.07, 0.08), yaw, 0.7)
	hard = was


## A door of boards with iron bands.
func door(p: Vector3, out: Vector3, w: float, h: float, frame := "ashlar") -> void:
	var was := hard
	hard = false
	var yaw := atan2(out.x, out.z)
	var r := Basis(Vector3.UP, yaw) * Vector3(1, 0, 0)
	box("board", p, Vector3(w, h, 0.16), yaw, 0.75)
	for y: float in [0.22, 0.75]:
		box("iron", p + Vector3.UP * h * y, Vector3(w * 0.94, 0.12, 0.22), yaw)
	for s: float in [-1.0, 1.0]:
		box(frame, p + r * s * (w * 0.5 + 0.16), Vector3(0.32, h + 0.1, 0.36), yaw, 1.08)
	box(frame, p + Vector3.UP * h, Vector3(w + 0.8, 0.36, 0.42), yaw, 1.1, true)
	hard = was


## Steps from `p` up along `dir` to `h` high, `w` broad; walked on as a slope.
func stairs(mat: String, p: Vector3, dir: Vector3, w: float, h: float, tread := 0.42, rise := 0.27) -> float:
	var n := ceili(h / rise)
	var l := n * tread
	var side := Vector3(-dir.z, 0, dir.x) * w * 0.5        # (the right, going up)
	var was := hard
	hard = false
	# Each step a row of stones, its front and its top; the sides in the wall's courses.
	for k in n:
		var z0 := p + dir * (tread * k)
		var z1 := z0 + dir * tread
		var y0 := Vector3.UP * (h * k / n)
		var y1 := Vector3.UP * (h * (k + 1) / n)
		quad(mat, z0 - side + y0, z0 + side + y0, z0 + side + y1, z0 - side + y1, 0.82, 1)
		quad(mat, z0 - side + y1, z0 + side + y1, z1 + side + y1, z1 - side + y1, 1.06, 1)
		quad(mat, z0 + side, z1 + side, z1 + side + y1, z0 + side + y1, 0.95, 0)
		quad(mat, z1 - side, z0 - side, z0 - side + y1, z1 - side + y1, 0.95, 0)
	var end := p + dir * l
	quad(mat, end + side, end - side, end - side + Vector3.UP * h, end + side + Vector3.UP * h, 0.95)
	hard = was
	var top := p + dir * l + Vector3.UP * h
	solid.append_array([at * (p - side), at * (p + side), at * (top + side), at * (p - side), at * (top + side), at * (top - side)])
	for s: float in [-1.0, 1.0]:
		solid.append_array([at * (p + side * s), at * (p + dir * l + side * s), at * (top + side * s)])
	return l


## All of it under `parent`: the mesh and its body.
func finish(parent: Node3D, land: String, grime: float, coat := 0) -> MeshInstance3D:
	var m := ArrayMesh.new()
	var mats := []
	for mat: String in surf:
		var s: Array = surf[mat]
		if s[4].is_empty():
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = s[0]
		a[Mesh.ARRAY_NORMAL] = s[1]
		a[Mesh.ARRAY_TEX_UV] = s[2]
		a[Mesh.ARRAY_COLOR] = s[3]
		a[Mesh.ARRAY_INDEX] = s[4]
		if MASONRY.has(mat):
			a[Mesh.ARRAY_TEX_UV2] = s[5]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mats.append(mat)
	var mi := MeshInstance3D.new()
	mi.name = "Stonework"
	mi.mesh = m
	for i in mats.size():
		mi.set_surface_override_material(i, _masonry(land, mats[i], quarry, grime) if MASONRY.has(mats[i]) else TownHouse._material(land, mats[i], coat, grime))
	parent.add_child(mi)
	Zone.breathe(true)
	if not solid.is_empty():
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(solid)
		cs.shape = sh
		body.add_child(cs)
		parent.add_child(body)
	return mi


static var _laid := {}
static var _lock := Mutex.new()    # (zones are built on a worker thread)


## The masonry of `mat` in this land; the dressed stone from the same quarry as the walls, a little paler.
static func _masonry(land: String, mat: String, from: String, grime: float) -> ShaderMaterial:
	var of := from if mat == "ashlar" and from in ["field", "rubble", "blackstone"] else mat
	var id := "%s/%s/%s/%.2f" % [land, mat, of, grime]
	_lock.lock()
	var m: ShaderMaterial = _laid.get(id)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = preload("res://shaders/masonry.gdshader")
		m.set_shader_parameter("hewn", preload("res://assets/stone/hewn.png"))
		m.set_shader_parameter("hewn_n", preload("res://assets/stone/hewn_n.png"))
		# The land's own colour of it, against the usual one.
		var own: Dictionary = TownHouse.LANDS[land]
		var tint := Color.WHITE
		if own.has(of):
			var usual: Color = TownHouse.MATS[of][1]
			tint = Color(own[of].r / usual.r, own[of].g / usual.g, own[of].b / usual.b)
		if land == "undead":
			tint = tint.lerp(Color(tint.v, tint.v, tint.v), 0.75)          # (people live there: grey, not green)
		var c: Array = MASONRY[of][0]
		var mean := Color(0, 0, 0)
		for i in 4:
			var q: Color = c[i] * tint
			if of != mat:
				q = q.lerp(c[2] * tint, 0.35).lightened(0.06)
			mean += q * 0.25
			m.set_shader_parameter(["stone_a", "stone_b", "stone_c", "stone_d"][i], Color(q.r, q.g, q.b))
		m.set_shader_parameter("mortar_col", Color(mean.r * 0.66, mean.g * 0.63, mean.b * 0.58))
		m.set_shader_parameter("block", MASONRY[mat][1])
		m.set_shader_parameter("rough_laid", MASONRY[mat][2])
		m.set_shader_parameter("weather", clampf(grime, 0.0, 1.0))
		m.set_shader_parameter("yard", mat == "cobble")
		if land in ["desert", "ancient"]:
			m.set_shader_parameter("green", Color(0.5, 0.4, 0.27))        # (sand, no moss)
			m.set_shader_parameter("earth", Color(0.72, 0.57, 0.38))
		elif land in ["unholy", "undead"]:
			m.set_shader_parameter("green", Color(0.2, 0.2, 0.13))
			m.set_shader_parameter("earth", Color(0.2, 0.17, 0.14))
		_laid[id] = m
	_lock.unlock()
	return m
