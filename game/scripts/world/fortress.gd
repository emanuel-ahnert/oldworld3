class_name Fortress
extends RefCounted
## Stone walls round a place (the towns' and the castles', design/world.md, section 3): any outline
## with a tower at each corner, a gatehouse where a road goes through, a walk along the top behind
## the battlements with steps up to it from inside. Made with StoneKit, in the place's own space.

## What each land builds its walls of: [the walls, the dressed stone at gates and edges, the roofs].
const STONE := {
	"grassland": ["field", "ashlar", "slate"],
	"north": ["field", "timber", "shingle"],
	"desert": ["mud", "stone", "mud"],
	"ancient": ["ashlar", "stone", "ashlar"],
	"mediterranean": ["rubble", "ashlar", "tile"],
	"unholy": ["ashlar", "stone", "slate"],
	"undead": ["field", "ashlar", "slate"],
}
const DEEP := 3.0                  ## m the walls go down below the ground


## The walls of `o`: pts (the outline's corners, going round with the outside on the right), gates [{at
## (Vector2), out (Vector2), edge}], wall, trim, roof (materials), h (m to the walk), thick, round
## (towers), tr (their radius), th (m above the walk), spires (share of towers with a roof), steps (how
## many ways up; where they went is left in "ups": _way_up). Returns the gates' [{pos, out, yaw, half}].
static func ring(k: StoneKit, o: Dictionary) -> Array[Dictionary]:
	var pts: PackedVector2Array = o.pts
	var n := pts.size()
	var half := gate_half(o)
	var steps := int(o.get("steps", 1))
	k.quarry = String(o.wall)
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var dir := (b - a).normalized()
		var l := a.distance_to(b)
		# The edge in pieces between its gates.
		var cuts := []
		for g: Dictionary in o.gates:
			if int(g.edge) == i:
				var t := (Vector2(g.at) - a).dot(dir)
				cuts.append([t - half, t + half])
		cuts.sort_custom(func(x, y): return x[0] < y[0])
		var from := 0.0
		for c: Array in cuts + [[l, l]]:
			if float(c[0]) - from > 0.5:
				var up := steps > 0 and float(c[0]) - from >= steps_room(o)
				_wall(k, o, a + dir * from, a + dir * float(c[0]), up)
				if up:
					steps -= 1
					o.get_or_add("ups", []).append(_way_up(o, a + dir * from, a + dir * float(c[0])))
			from = float(c[1])
	for i in n:
		_tower(k, o, pts[i], i)
	var out: Array[Dictionary] = []
	for g: Dictionary in o.gates:
		out.append(_gatehouse(k, o, g))
	return out


const STEPS_W := 1.5               ## m broad
const LANDING := 2.0               ## m: the level place at the head of the steps, where one goes over onto the walk


## How far the steps keep from a wall's ends: clear of the towers there (broader at the foot).
static func _off_tower(o: Dictionary) -> float:
	return float(o.tr) * 1.16 + 0.8


static func _steps_run(o: Dictionary) -> float:
	return ceili(float(o.h) / 0.27) * 0.42


## The length of wall a way up needs.
static func steps_room(o: Dictionary) -> float:
	return _steps_run(o) + LANDING + _off_tower(o) * 2.0


## The way up along the wall from a to b: {foot, dir, out, run}, on the middle of the steps.
static func _way_up(o: Dictionary, a: Vector2, b: Vector2) -> Dictionary:
	var dir := (b - a).normalized()
	var out := Vector2(-dir.y, dir.x)
	var run := _steps_run(o)
	return {"foot": a + dir * (a.distance_to(b) - _off_tower(o) - LANDING - run) - out * (float(o.thick) + STEPS_W * 0.5), "dir": dir, "out": out, "run": run}


## Half a gatehouse's breadth along the wall (its towers with it).
static func gate_half(o: Dictionary) -> float:
	return float(o.get("gate_w", 6.0)) * 0.5 + float(o.tr) * 1.7


static func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


static func _wall(k: StoneKit, o: Dictionary, a: Vector2, b: Vector2, steps: bool) -> void:
	var dir := (b - a).normalized()
	var out := Vector2(-dir.y, dir.x)
	var th := float(o.thick)
	var h := float(o.h)
	var ia := a - out * th
	var ib := b - out * th
	var mat := String(o.wall)
	# (its foot a little broader than its top)
	var f := out * 0.45
	k.quad(mat, _v3(a + f, -DEEP), _v3(b + f, -DEEP), _v3(b, 1.6), _v3(a, 1.6))
	k.quad(mat, _v3(a, 1.6), _v3(b, 1.6), _v3(b, h), _v3(a, h))
	k.quad(mat, _v3(ib, -DEEP), _v3(ia, -DEEP), _v3(ia, h), _v3(ib, h), 0.95)
	k.quad(mat, _v3(a, h), _v3(b, h), _v3(ib, h), _v3(ia, h), 0.9)
	k.merlons(mat, _v3(a), _v3(b), h)
	var l := a.distance_to(b)
	var was := k.hard
	k.hard = false
	# A course of dressed stone under the battlements, arrow slits below it.
	var mid := (a + b) * 0.5
	k.box(String(o.trim), _v3(mid + out * 0.05, h - 0.25), Vector3(l, 0.28, 0.3), atan2(out.x, out.y), 0.95, true)
	var m := int(l / 7.5)
	for i in m:
		var p := a + dir * (l * (i + 0.5) / m)
		k.window(_v3(p, h * 0.52), _v3(out), 0.16, 1.25, String(o.trim) if String(o.trim) != "timber" else "ashlar", true)
	k.hard = was
	if steps:
		# Up to the walk, along the wall's inner side, with a landing at their head before the tower's
		# foot begins (they used to run into it, and nobody got onto the wall).
		var up := _way_up(o, a, b)
		k.stairs(mat, _v3(up.foot), _v3(dir), STEPS_W, h)
		k.box(mat, _v3(up.foot + dir * (float(up.run) + LANDING * 0.5), -DEEP), Vector3(STEPS_W, h + DEEP, LANDING), atan2(dir.x, dir.y))


static func _tower(k: StoneKit, o: Dictionary, p: Vector2, i: int) -> void:
	var r := float(o.tr)
	var top := float(o.h) + float(o.th)
	var out := p.normalized()
	var roofed := k.rng.randf() < float(o.get("spires", 0.0))
	tower(k, o, _v3(p), r, top, bool(o.round), roofed, atan2(out.x, out.y))
	# The doors from the walk into it.
	var n: int = o.pts.size()
	var was := k.hard
	k.hard = false
	for j: int in [(i + 1) % n, (i + n - 1) % n]:
		var d := (Vector2(o.pts[j]) - p).normalized()
		var side := Vector2(-d.y, d.x) * (1.0 if j == (i + 1) % n else -1.0)
		var at := p + d * (r * 0.98 if o.round else r * 1.06) - side * float(o.thick) * 0.5
		k.door(_v3(at, float(o.h)), _v3(d), 0.95, 1.9, "ashlar")
	k.hard = was


## One tower, its middle at p: round or square (half its breadth r), `top` m high.
static func tower(k: StoneKit, o: Dictionary, p: Vector3, r: float, top: float, round: bool, roofed: bool, yaw := 0.0) -> void:
	var mat := String(o.wall)
	var trim := String(o.trim) if String(o.trim) != "timber" else mat
	var roof := String(o.roof)
	var tall := r * k.rng.randf_range(1.9, 2.5)
	if round:
		k.tube(mat, p, r * 1.16, r, -DEEP, 2.0)
		k.tube(mat, p, r, r, 2.0, top)
		var was := k.hard
		k.hard = false
		k.tube(trim, p, r + 0.02, r + 0.3, top - 0.55, top - 0.1)
		k.tube(trim, p, r + 0.3, r + 0.3, top - 0.1, top + 0.12)
		for a: float in [0.0, 1.1, -1.1, PI]:
			for y: float in [top * 0.36, top * 0.68]:
				var d := Vector3(sin(yaw + a), 0, cos(yaw + a))
				k.window(p + d * r * 0.985 + Vector3.UP * y, d, 0.16, 1.2, trim, true)
		k.hard = was
		if roofed:
			k.tube(mat, p, r + 0.28, r + 0.28, top + 0.1, top + 1.9)
			for j in 6:
				var a := yaw + TAU * j / 6.0
				var d := Vector3(sin(a), 0, cos(a))
				k.hard = false
				k.window(p + d * (r + 0.26) + Vector3.UP * (top + 0.65), d, 0.5, 0.85, trim)
				k.hard = was
			k.spire(roof, p + Vector3.UP * (top + 1.85), r + 0.75, tall)
		else:
			k.disc(mat, p + Vector3.UP * top, r + 0.3)
			k.crown(mat, p, r + 0.3, top)
	else:
		var b := Basis(Vector3.UP, yaw)
		k.box(mat, p - Vector3.UP * DEEP, Vector3(r * 2.25, DEEP + 1.4, r * 2.25), yaw)
		k.box(mat, p + Vector3.UP * 1.4, Vector3(r * 2.0, top - 1.4, r * 2.0), yaw)
		var was := k.hard
		k.hard = false
		k.box(trim, p + Vector3.UP * (top - 0.5), Vector3(r * 2.0 + 0.5, 0.45, r * 2.0 + 0.5), yaw, 0.95, true)
		for a: float in [0.0, PI * 0.5, -PI * 0.5, PI]:
			for y: float in [top * 0.36, top * 0.7]:
				var d := Vector3(sin(yaw + a), 0, cos(yaw + a))
				k.window(p + d * r + Vector3.UP * y, d, 0.16, 1.2, trim, true)
			if trim != mat:
				# (dressed stones up the corner)
				var c := p + b * Vector3(r, 0, r).rotated(Vector3.UP, a)
				for q in int((top - 1.6) / 0.9):
					k.box(trim, c + Vector3.UP * (1.5 + q * 0.9), Vector3(0.75 if q % 2 else 0.5, 0.42, 0.5 if q % 2 else 0.75), yaw + a, 1.0)
		k.hard = was
		if roofed:
			k.box(mat, p + Vector3.UP * (top - 0.05), Vector3(r * 2.0 + 0.4, 1.9, r * 2.0 + 0.4), yaw)
			for a: float in [0.0, PI * 0.5, -PI * 0.5, PI]:
				var d := Vector3(sin(yaw + a), 0, cos(yaw + a))
				k.hard = false
				k.window(p + d * (r + 0.2) + Vector3.UP * (top + 0.5), d, 0.6, 0.95, trim)
				k.hard = was
			k.spire(roof, p + Vector3.UP * (top + 1.8), r + 0.65, tall * 1.05, 4, yaw)
		else:
			var e := r + 0.25
			var cs := [b * Vector3(-e, 0, e), b * Vector3(e, 0, e), b * Vector3(e, 0, -e), b * Vector3(-e, 0, -e)]
			for j in 4:
				k.merlons(mat, p + cs[j], p + cs[(j + 1) % 4], top)


## The gatehouse: two towers and the gate's block between them, its doors standing open.
static func _gatehouse(k: StoneKit, o: Dictionary, g: Dictionary) -> Dictionary:
	var out: Vector2 = g.out
	var at: Vector2 = g.at
	var yaw := atan2(out.x, out.y)
	var w := float(o.get("gate_w", 6.0))
	var r := float(o.tr)
	var deep := float(o.thick) + r * 1.1
	var h := float(o.h) + 1.8
	var high := minf(float(o.h) - 0.8, w * 0.5 + 2.9)
	var was_at := k.at
	k.at = Transform3D(Basis(Vector3.UP, yaw), _v3(at))
	var mat := String(o.wall)
	var trim := String(o.trim) if String(o.trim) != "timber" else mat
	for s: float in [-1.0, 1.0]:
		tower(k, o, Vector3(s * (w * 0.5 + r * 0.95), 0, -deep * 0.5 + r * 0.55), r, h + 1.6, bool(o.round), bool(o.get("gate_roofs", false)))
	k.at = k.at * Transform3D(Basis(), Vector3(0, 0, r * 0.35))
	k.arch(mat, w + r * 0.6, h, deep, w, high, trim)
	var x := w * 0.5 + r * 0.3
	k.merlons(mat, Vector3(-x, 0, 0), Vector3(x, 0, 0), h)
	k.merlons(mat, Vector3(x, 0, -deep), Vector3(-x, 0, -deep), h)
	var was := k.hard
	k.hard = false
	# The portcullis, drawn up, its points showing under the arch; the two doors.
	var bars := int(w / 0.55)
	for i in bars:
		var bx := -w * 0.5 + w * (i + 0.5) / bars
		var ty := high - w * 0.5 + sqrt(maxf(0.0, pow(w * 0.5, 2.0) - bx * bx))
		k.box("iron", Vector3(bx, high - w * 0.5 + 0.35, -1.3), Vector3(0.1, maxf(0.1, ty - high + w * 0.5 - 0.35), 0.1))
	k.box("iron", Vector3(0, high - w * 0.5 + 0.75, -1.3), Vector3(w * 0.96, 0.1, 0.12), 0.0, 1.0, true)
	for s: float in [-1.0, 1.0]:
		var dh := high - w * 0.5 + 0.4
		k.door(Vector3(s * (w * 0.5 - 0.14), 0, -deep + 0.4 - w * 0.25 + 0.5), Vector3(-s, 0, 0), w * 0.42, dh, "iron")
	# Banners on either side of the arch.
	for s: float in [-1.0, 1.0]:
		var bx := s * (w * 0.5 + r * 0.95)
		var z := -deep * 0.5 + r * 0.55 - r * 0.35 + r + 0.14
		if o.has("banner"):
			k.quad("paint", Vector3(bx - 0.6, h * 0.45, z), Vector3(bx + 0.6, h * 0.45, z), Vector3(bx + 0.6, h * 0.45 + 2.8, z), Vector3(bx - 0.6, h * 0.45 + 2.8, z))
			k.box("timber", Vector3(bx, h * 0.45 + 2.8, z), Vector3(1.5, 0.1, 0.14))
	k.hard = was
	k.at = was_at
	var c := at - out * (deep + 1.0)
	return {"pos": _v3(c), "out": _v3(out), "yaw": yaw, "half": w * 0.5, "at": _v3(at), "high": high, "deep": deep}


## Where the line from the middle along `dir` meets the outline: {at, out, edge}, kept `keep` m from
## the corners.
static func gate_on(pts: PackedVector2Array, dir: Vector2, keep: float) -> Dictionary:
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var hit = Geometry2D.segment_intersects_segment(Vector2.ZERO, dir * 400.0, a, b)
		if hit == null:
			continue
		var d := (b - a).normalized()
		var l := a.distance_to(b)
		var t := clampf((Vector2(hit) - a).dot(d), minf(keep, l * 0.5), maxf(l - keep, l * 0.5))
		return {"at": a + d * t, "out": Vector2(-d.y, d.x), "edge": i}
	return {}


## An outline turned so that each road goes through the middle of a side: the corners of a ring of
## radius r, `n` of them about, none within `keep` m of a road.
static func round_outline(rng: RandomNumberGenerator, r: float, n: int, dirs: Array, keep: float) -> PackedVector2Array:
	# The roads' own corners first: one either side of each, then more between them.
	var at: Array[float] = []
	var w := keep / r
	for d: Vector2 in dirs:
		for s: float in [-1.0, 1.0]:
			at.append(wrapf(atan2(d.x, d.y) + s * w, 0.0, TAU))
	if at.is_empty():
		at.append(rng.randf() * TAU)
	at.sort()
	var all: Array[float] = []
	var step := TAU / n
	for i in at.size():
		var a := at[i]
		var b := at[(i + 1) % at.size()] + (TAU if i == at.size() - 1 else 0.0)
		all.append(a)
		var inner := dirs.any(func(d): return absf(angle_difference(atan2(d.x, d.y), (a + b) * 0.5)) < 0.02) and b - a < w * 2.2
		var m := 0 if inner else maxi(0, roundi((b - a) / step) - 1)
		for q in m:
			all.append(a + (b - a) * (q + 1.0) / (m + 1.0))
	var out := PackedVector2Array()
	for i in all.size():
		var gate := dirs.any(func(d): return absf(angle_difference(atan2(d.x, d.y), all[i])) < w * 1.05)
		var rr := r * (1.0 if gate else rng.randf_range(0.965, 1.0))
		out.append(Vector2(sin(all[i]), cos(all[i])) * rr)
	return out
