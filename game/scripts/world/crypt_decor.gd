class_name CryptDecor
extends Node3D
## The Mausoleum's crypt (Dungeon, kind "mausoleum"; design/dungeons.md): the dead laid in its
## walls. Stone facades along the corridors and round the chambers with niches cut into them:
## rows of coffins (some walled up behind a slab with a cross cut in it, some open on a few
## skulls and bones), an ossuary wall of small cells each holding a skull, a tall niche with an
## upright coffin. Crosses on the facades, stone grave crosses among the gravestones, the vampire
## lord's own coffin on a dais in his chamber with its lid pushed aside, heaps of skulls in the
## chambers and bones scattered along the corridors.
##
## All built in code: one mesh for the stone (the crypt walls' own material, so the blocks
## match), one vertex-coloured mesh for the rest (coffins, crosses, the niches' dark backs), the
## skulls and bones as multimeshes. One body with a box per facade, cross and dais.

const OUT := 0.35              ## m a facade stands out of the wall (at the floor)
const DEEP := 1.15             ## m a facade reaches back (the rest buried in the wall)
const BONE := Color(0.80, 0.75, 0.62)
const WOOD := Color(0.29, 0.18, 0.10)
const BLOOD_WOOD := Color(0.20, 0.06, 0.06)
const BRASS := Color(0.62, 0.50, 0.26)
const IRON := Color(0.13, 0.12, 0.115)
const DARK := Color(0.03, 0.03, 0.035)
const CUT := Color(0.07, 0.075, 0.08)
const PALE := Color(0.5, 0.5, 0.47)     ## pale stone (a cross over the ossuary: the walls' own stone hid it)
const LIP := Color(0.2, 0.21, 0.22)     ## a niche's inside at its front edge (darkening to DARK)

static var _skull_mesh: ArrayMesh
static var _bone_mesh: ArrayMesh
static var _prop_mat: StandardMaterial3D

var dg: Dungeon
var _rng: RandomNumberGenerator
var _stone := SurfaceTool.new()
var _props := SurfaceTool.new()
var _glow := SurfaceTool.new()   ## the Necropolis's ritual circles (glowing, unshaded)
var _glow_used := false
var _skulls: Array[Transform3D] = []
var _bones: Array[Transform3D] = []
var _body := StaticBody3D.new()
var _taken: Array = []         ## [Vector2, r]: torches, the brazier, chests, facades, crosses
var facades := 0               ## (test: counted)
var spots: Array = []          ## [kind, front (local), yaw] per facade and coffin (test: --crypt-view)


func build(p_dg: Dungeon, rng: RandomNumberGenerator) -> void:
	dg = p_dg
	_rng = rng
	_stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	_props.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in dg.torches:
		if not t is OmniLight3D:
			_taken.append([Vector2(t.position.x, t.position.z), 0.55])
	var hub: Vector2 = dg.plan.caves[0].c
	_taken.append([hub, 1.6])                       # the brazier
	# The boss chambers: the chest at the far side, the vampire's coffin on its dais beside it
	# (the Necropolis: a necromancer's ritual circle on the floor, the Undead King's throne).
	var necro := dg.kind == "necropolis"
	var king_at := dg.king_index()
	for bi in dg.plan.bosses.size():
		var c: Dictionary = dg.plan.bosses[bi]
		var dir: Vector2 = c.dir
		var side := Vector2(-dir.y, dir.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
		_taken.append([c.c + dir * (Dungeon.BOSS_R - 2.3), 1.3])
		if necro:
			if bi == king_at:
				var tc: Vector2 = c.c + dir * 2.4 + side * 2.6
				_king_throne(tc, (c.c - tc).normalized())
				spots.append(["throne", Vector3(c.c.x, 0, c.c.y), atan2(tc.x - c.c.x, tc.y - c.c.y)])
			else:
				_ritual_circle(c.c)
				spots.append(["circle", Vector3(c.c.x - dir.x * 4.0, 0, c.c.y - dir.y * 4.0), atan2(dir.x, dir.y)])
			continue
		var vc: Vector2 = c.c + dir * 2.3 + side * 2.9
		_vampire_coffin(vc, (dir * 0.6 + side).normalized())
		var back: Vector2 = (c.c - vc).normalized()
		spots.append(["coffin", Vector3(vc.x + back.x * 1.2, 0, vc.y + back.y * 1.2), atan2(back.x, back.y)])
	# Facades round the caves (between the torches), then the corridors' walls.
	for ci in dg.plan.caves.size():
		var c: Dictionary = dg.plan.caves[ci]
		var a0 := _rng.randf() * TAU
		var want := 3 if ci == 0 else 2
		var got := 0
		for k in 16:
			if got >= want:
				break
			var a := a0 + TAU * k / 16.0
			if _try_wall(c.c, Vector2(cos(a), sin(a)), float(c.r) + 2.0):
				got += 1
	for ti in dg.plan.tunnels.size():
		var pts: Array = Dungeon._densify(dg.plan.tunnels[ti].pts)
		for sgn in [1.0, -1.0]:
			var at := _rng.randf_range(5.0, 7.0) if ti == 0 else _rng.randf_range(2.0, 4.0)
			while at < pts.size() - 2:
				var q: Vector2 = pts[int(at)]
				var ahead: Vector2 = pts[mini(int(at) + 1, pts.size() - 1)] - q
				if _try_wall(q, Vector2(-ahead.y, ahead.x).normalized() * sgn, 5.0):
					at += _rng.randf_range(3.2, 5.0)
				else:
					at += 1.0
	_graves()
	_scatter()
	_finish()


# --- placing ----------------------------------------------------------------------------------

func _wall_at(c: Vector2, dir: Vector2, reach: float) -> Variant:
	var p := c
	for k in int(reach / 0.15):
		if dg.sdf(p + dir * 0.15) > 0.0:
			return p
		p += dir * 0.15
	return null


func _blocked(q: Vector2, r: float) -> bool:
	for t in _taken:
		if q.distance_to(t[0]) < r + float(t[1]):
			return true
	return false


## A facade against the wall met from c along dir, where the wall runs straight for it (no
## opening, no bend) and nothing stands there.
func _try_wall(c: Vector2, dir: Vector2, reach: float) -> bool:
	var p = _wall_at(c, dir, reach)
	if p == null:
		return false
	var r := _rng.randf()
	var kind := "loculi" if r < 0.42 else ("ossuary" if r < 0.8 else "tomb")
	var hw := {"loculi": 1.15, "ossuary": 1.09, "tomb": 0.75}[kind] as float
	var g: Vector2 = dg._grad(p)
	var t := Vector2(-g.y, g.x)
	for e in [-hw - 0.1, -hw * 0.5, hw * 0.5, hw + 0.1]:
		if absf(dg.sdf(p + t * e)) > 0.32:
			return false
	var front: Vector2 = p - g * OUT
	for e in [-hw, 0.0, hw]:
		if _blocked(front + t * e * 0.8, 0.45):
			return false
	var xf := Transform3D(Basis(Vector3.UP, atan2(-g.x, -g.y)), Vector3(front.x, 0, front.y))
	match kind:
		"loculi": _loculi(xf)
		"ossuary": _ossuary(xf)
		_: _tomb(xf)
	for e in [-hw, 0.0, hw]:
		_taken.append([front + t * e * 0.8, 0.45])
	facades += 1
	spots.append([kind, xf.origin, atan2(-g.x, -g.y)])
	return true


## The caves' gravestones (round the walls) and stone grave crosses between them.
func _graves() -> void:
	for ci in dg.plan.caves.size():
		var c: Dictionary = dg.plan.caves[ci]
		var n := 6 if ci == 0 else 5
		for k in n:
			var a := TAU * (k + _rng.randf_range(0.2, 0.8)) / n
			var p: Vector2 = dg._near_wall(c.c, Vector2(cos(a), sin(a)), 0.55)
			if _blocked(p, 0.5):
				continue
			var yaw := atan2(c.c.x - p.x, c.c.y - p.y) + PI
			if k % 2 == 0:
				_grave_cross(p, yaw + PI + _rng.randf_range(-0.2, 0.2), _rng.randf_range(1.3, 1.7))
			else:
				var gs := dg._prop("gravestone", Vector3(p.x, 0, p.y), _rng.randf_range(0.9, 1.3), yaw, false, true)
				if gs:
					Placement.add_box_collision(gs)
			_taken.append([p, 0.6])
		# A heap of skulls by the wall in every chamber.
		for k in (1 if ci == 0 else 2):
			for tries in 6:
				var a := _rng.randf() * TAU
				var p: Vector2 = dg._near_wall(c.c, Vector2(cos(a), sin(a)), 0.9)
				if not _blocked(p, 0.6):
					_skull_heap(p, _rng.randi_range(7, 12))
					_taken.append([p, 0.8])
					break


## Skulls and bones lying along the corridors' walls.
func _scatter() -> void:
	for ti in range(1, dg.plan.tunnels.size()):
		var pts: Array = Dungeon._densify(dg.plan.tunnels[ti].pts)
		var at := 2.0
		while at < pts.size() - 2:
			var q: Vector2 = pts[int(at)]
			var ahead: Vector2 = (pts[mini(int(at) + 1, pts.size() - 1)] - q).normalized()
			var sd := Vector2(-ahead.y, ahead.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
			var p: Vector2 = dg._near_wall(q, sd, 0.6) + ahead * _rng.randf_range(-0.4, 0.4)
			var y: float = dg._floor_y(p, dg.sdf(p))
			if _rng.randf() < 0.45:
				_skulls.append(Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))), Vector3(p.x, y - 0.01, p.y)))
			for b in _rng.randi_range(1, 3):
				var o := Vector2(_rng.randf_range(-0.35, 0.35), _rng.randf_range(-0.35, 0.35))
				_bones.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(p.x + o.x, y + 0.012, p.y + o.y)))
			at += _rng.randf_range(2.5, 5.0)


# --- facades (local: the floor at y 0, the front at z 0, +Z out of the wall, x along it) -------

## Three long niches one above the other, each with a coffin lying in it, walled up behind a
## slab with a cross cut in it, or open on a few skulls and bones.
func _loculi(xf: Transform3D) -> void:
	var w := 2.3
	var ow := 2.0
	var oh := 0.6
	var shelf := 0.13
	var y0 := 0.3
	var top := y0 + 3.0 * oh + 2.0 * shelf
	_plinth_and_cornice(xf, w, y0, top)
	for sx in [-1.0, 1.0]:
		box(_stone, xf, Vector3(sx * (ow + w) * 0.25, (y0 + top) * 0.5, -DEEP * 0.5), Vector3((w - ow) * 0.5, top - y0, DEEP))
	for row in 3:
		var yb := y0 + row * (oh + shelf)
		if row > 0:
			box(_stone, xf, Vector3(0, yb - shelf * 0.5, -DEEP * 0.5), Vector3(ow, shelf, DEEP))
		_recess(xf, 0.0, yb, ow, oh, 0.8)
		var r := _rng.randf()
		if r < 0.45:
			_coffin(_props, xf * Transform3D(Basis(Vector3.UP, PI if _rng.randf() < 0.5 else 0.0), Vector3(_rng.randf_range(-0.04, 0.04), yb, -0.47)), 1.85, WOOD.darkened(_rng.randf() * 0.3))
		elif r < 0.75:
			box(_stone, xf, Vector3(0, yb + oh * 0.5, -0.07), Vector3(ow - 0.03, oh - 0.03, 0.06))
			_cross(_props, xf * Transform3D(Basis(), Vector3(_rng.randf_range(-0.5, 0.5), yb + 0.1, -0.038)), 0.4, 0.012, CUT)
		else:
			for k in _rng.randi_range(1, 3):
				_skull_at(xf, Vector3(_rng.randf_range(-0.8, 0.8), yb, _rng.randf_range(-0.6, -0.32)), _rng.randf_range(0.9, 1.05))
			for k in _rng.randi_range(2, 4):
				_bones.append(xf * Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4)), Vector3(_rng.randf_range(-0.75, 0.75), yb + 0.012, _rng.randf_range(-0.65, -0.25))))
	if _rng.randf() < 0.6:
		_cross(_props, xf * Transform3D(Basis(), Vector3(0, top + 0.16, 0.0)), 0.55, 0.05, IRON)
	_collide(xf, w, top + 0.16)


## The ossuary: sixteen small cells in four rows, a skull (or two, or bones) in each.
func _ossuary(xf: Transform3D) -> void:
	var cw := 0.42
	var ch := 0.38
	var post := 0.1
	var y0 := 0.35
	var w := 4.0 * cw + 5.0 * post
	var top := y0 + 4.0 * ch + 3.0 * post
	_plinth_and_cornice(xf, w, y0, top)
	for i in 5:
		box(_stone, xf, Vector3(-w * 0.5 + post * 0.5 + i * (cw + post), (y0 + top) * 0.5, -DEEP * 0.5), Vector3(post, top - y0, DEEP))
	for row in 4:
		var yb := y0 + row * (ch + post)
		if row > 0:
			box(_stone, xf, Vector3(0, yb - post * 0.5, -DEEP * 0.5), Vector3(w - 2.0 * post, post, DEEP))
		for col in 4:
			var cx := -w * 0.5 + post + cw * 0.5 + col * (cw + post)
			_recess(xf, cx, yb, cw, ch, 0.5)
			var r := _rng.randf()
			if r < 0.62:
				_skull_at(xf, Vector3(cx + _rng.randf_range(-0.05, 0.05), yb, -0.3), _rng.randf_range(0.95, 1.1))
			elif r < 0.84:
				for sx in [-1.0, 1.0]:
					_skull_at(xf, Vector3(cx + sx * 0.095, yb, -0.32), 0.82)
			elif r < 0.95:
				for k in _rng.randi_range(3, 5):
					_bones.append(xf * Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.15, 0.15)).scaled(Vector3.ONE * 0.9), Vector3(cx, yb + 0.012 + k * 0.03, -0.25 - (k % 2) * 0.1)))
	_cross(_props, xf * Transform3D(Basis(), Vector3(0, top + 0.16, -0.01)), 0.7, 0.1, PALE)
	_collide(xf, w, top + 0.16)


## A tall niche with an upright coffin in it, a cross cut in the stone over it.
func _tomb(xf: Transform3D) -> void:
	var w := 1.5
	var ow := 0.9
	var y0 := 0.12
	var oy := 2.1
	var top := 2.5
	_plinth_and_cornice(xf, w, y0, top)
	for sx in [-1.0, 1.0]:
		box(_stone, xf, Vector3(sx * (ow + w) * 0.25, (y0 + oy) * 0.5, -DEEP * 0.5), Vector3((w - ow) * 0.5, oy - y0, DEEP))
	box(_stone, xf, Vector3(0, (oy + top) * 0.5, -DEEP * 0.5), Vector3(w, top - oy, DEEP))
	_recess(xf, 0.0, y0, ow, oy - y0, 0.62)
	_cross(_props, xf * Transform3D(Basis(), Vector3(0, oy + 0.06, 0.004)), 0.32, 0.012, CUT)
	# Upright: the coffin's length (x) up, its head at the top, its lid facing out.
	var up := Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0))
	_coffin(_props, xf * Transform3D(up, Vector3(0, y0 + 0.02 + 0.94, -0.6)), 1.85, WOOD.darkened(_rng.randf() * 0.35))
	_skull_at(xf, Vector3(-0.5, top + 0.16, -0.12), 1.0)
	_skull_at(xf, Vector3(0.5, top + 0.16, -0.12), 1.0)
	_cross(_props, xf * Transform3D(Basis(), Vector3(0, top + 0.16, 0.0)), 0.5, 0.05, IRON)
	_collide(xf, w, top + 0.16)


## A niche's inside (its opening w by h from (cx, y0) on the front, d deep): a dark back and its
## four sides shaded from the front edge to the back (the torches cast no shadows into it).
func _recess(xf: Transform3D, cx: float, y0: float, w: float, h: float, d: float) -> void:
	var e := 0.004
	var x0 := cx - w * 0.5 + e
	var x1 := cx + w * 0.5 - e
	var y1 := y0 + h - e
	var ya := y0 + e
	box(_props, xf, Vector3(cx, y0 + h * 0.5, -d - 0.02), Vector3(w, h, 0.04), DARK)
	var sides := [
		[Vector3(x0, ya, 0), Vector3(x1, ya, 0), Vector3.UP],
		[Vector3(x0, y1, 0), Vector3(x1, y1, 0), Vector3.DOWN],
		[Vector3(x0, ya, 0), Vector3(x0, y1, 0), Vector3.RIGHT],
		[Vector3(x1, ya, 0), Vector3(x1, y1, 0), Vector3.LEFT],
	]
	var back := Vector3(0, 0, -d)
	for sd in sides:
		var a: Vector3 = xf * sd[0]
		var b: Vector3 = xf * sd[1]
		var c: Vector3 = xf * (sd[1] + back)
		var f: Vector3 = xf * (sd[0] + back)
		var n: Vector3 = (xf.basis * sd[2]).normalized()
		_tri_c(_props, [a, b, c], n, [LIP, LIP, DARK])
		_tri_c(_props, [a, c, f], n, [LIP, DARK, DARK])


func _plinth_and_cornice(xf: Transform3D, w: float, y0: float, top: float) -> void:
	box(_stone, xf, Vector3(0, (y0 - 0.25) * 0.5, -DEEP * 0.5 + 0.02), Vector3(w + 0.04, y0 + 0.25, DEEP + 0.04))
	box(_stone, xf, Vector3(0, top + 0.08, -DEEP * 0.5 + 0.035), Vector3(w + 0.12, 0.16, DEEP + 0.07))


func _collide(xf: Transform3D, w: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(w, h + 0.3, DEEP)
	cs.shape = b
	cs.transform = xf * Transform3D(Basis(), Vector3(0, (h - 0.3) * 0.5, -DEEP * 0.5))
	_body.add_child(cs)


func _collide_box(at: Vector2, yaw: float, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, size.y * 0.5, at.y))
	_body.add_child(cs)


## Low steps on every side of a dais as one slope through the middle of their treads, walked up
## and down smoothly by the hero and the monsters (a box stopped both, however low the steps):
## `foot` and `top` are its edges (x from, x to, z from, z to) at the floor and `h` m up. No
## obstacle to the monsters' ways (Dungeon._nav_build).
func _collide_steps(xf: Transform3D, foot: Vector4, top: Vector4, h: float) -> void:
	var pts := PackedVector3Array()
	for e: Array in [[foot, 0.0], [top, h]]:
		var r: Vector4 = e[0]
		for x: float in [r.x, r.y]:
			for z: float in [r.z, r.w]:
				pts.append(Vector3(x, e[1], z))
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.transform = xf
	cs.set_meta("walked_on", true)
	_body.add_child(cs)


func _skull_at(xf: Transform3D, p: Vector3, s: float) -> void:
	var b := Basis(Vector3.UP, _rng.randf_range(-0.35, 0.35)).scaled(Vector3.ONE * s)
	_skulls.append(xf * Transform3D(b, p))


# --- free-standing ------------------------------------------------------------------------------

## A grave cross of stone on a stepped base.
func _grave_cross(p: Vector2, yaw: float, h: float) -> void:
	var y: float = dg._floor_y(p, dg.sdf(p))
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y - 0.05, p.y))
	box(_stone, xf, Vector3(0, 0.1, 0), Vector3(0.55, 0.3, 0.4))
	box(_stone, xf, Vector3(0, 0.3, 0), Vector3(0.38, 0.14, 0.28))
	_cross(_stone, xf * Transform3D(Basis(), Vector3(0, 0.36, 0)), h - 0.36, 0.13)
	_collide_box(p, yaw, Vector3(0.5, 1.6, 0.4))


## The vampire lord's coffin: dark red, on a dais of two steps, its lid pushed half off.
func _vampire_coffin(c: Vector2, along: Vector2) -> void:
	var yaw := atan2(-along.y, along.x)            # local +x (the coffin's length) along `along`
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, 0, c.y))
	box(_stone, xf, Vector3(0, 0.1, 0), Vector3(2.7, 0.3, 1.25))
	box(_stone, xf, Vector3(0, 0.3, 0), Vector3(2.35, 0.2, 0.95))
	_coffin(_props, xf * Transform3D(Basis(), Vector3(0, 0.4, 0)), 2.0, BLOOD_WOOD, true)
	for k in 2:
		_skull_at(xf, Vector3(-1.2 + k * 2.4, 0.2, 0.5), 1.0)
	_collide_box(c, yaw, Vector3(2.7, 0.9, 1.25))
	_taken.append([c, 1.7])


## The Undead King's throne (the Necropolis): dark stone on a dais of two steps, a high back,
## gold along its top, a cushion of faded purple, skulls on the arms and the back. It faces
## `face` (the chamber's middle).
const KING_PURPLE := Color(0.2, 0.08, 0.22)
const KING_GOLD := Color(0.6, 0.46, 0.16)


func _king_throne(c: Vector2, face: Vector2) -> void:
	var xf := Transform3D(Basis(Vector3.UP, atan2(face.x, face.y)), Vector3(c.x, 0, c.y))
	box(_stone, xf, Vector3(0, 0.12, 0), Vector3(2.8, 0.24, 2.6))
	box(_stone, xf, Vector3(0, 0.32, -0.2), Vector3(2.1, 0.16, 2.0))
	box(_stone, xf, Vector3(0, 0.68, -0.25), Vector3(1.3, 0.56, 1.05))        # the seat
	box(_stone, xf, Vector3(0, 1.85, -0.7), Vector3(1.45, 2.5, 0.28))         # the back
	box(_stone, xf, Vector3(0, 3.25, -0.7), Vector3(0.55, 0.3, 0.28))
	for sx: float in [-1.0, 1.0]:
		box(_stone, xf, Vector3(sx * 0.66, 1.04, -0.2), Vector3(0.2, 0.18, 1.05))   # the arms
		box(_stone, xf, Vector3(sx * 0.66, 0.88, 0.25), Vector3(0.16, 0.2, 0.16))
		box(_stone, xf, Vector3(sx * 0.62, 3.2, -0.7), Vector3(0.22, 0.2, 0.3))     # the back's corners
		_skull_at(xf, Vector3(sx * 0.66, 1.13, 0.22), 1.0)
		_skull_at(xf, Vector3(sx * 0.62, 3.3, -0.62), 1.1)
	_skull_at(xf, Vector3(0, 3.4, -0.62), 1.3)
	box(_props, xf, Vector3(0, 3.12, -0.55), Vector3(1.5, 0.07, 0.04), KING_GOLD)
	box(_props, xf, Vector3(0, 0.98, -0.2), Vector3(1.05, 0.05, 0.9), KING_PURPLE)       # the cushion
	box(_props, xf, Vector3(0, 1.75, -0.555), Vector3(1.0, 1.4, 0.03), KING_PURPLE)
	_collide_box(c, atan2(face.x, face.y), Vector3(2.8, 1.3, 2.6))
	_taken.append([c, 2.0])


## A necromancer's ritual circle round his spot (the Necropolis): a ring and a five-pointed star
## glowing green on the floor, a skull at each point, a cold green light over it.
func _ritual_circle(c: Vector2) -> void:
	if not _glow_used:
		_glow.begin(Mesh.PRIMITIVE_TRIANGLES)
		_glow_used = true
	var y: float = dg._floor_y(c, dg.sdf(c)) + 0.015
	var r := 2.3
	var n := 40
	var col := Color(0.55, 1.0, 0.35)
	for k in n:
		var a := TAU * (k + 0.5) / n
		box(_glow, Transform3D(Basis(Vector3.UP, -a), Vector3(c.x + cos(a) * r, y, c.y + sin(a) * r)), Vector3.ZERO, Vector3(0.07, 0.01, TAU * r / n + 0.02), col)
	var pts: Array[Vector2] = []
	for k in 5:
		var a := TAU * k / 5.0 - PI * 0.5
		pts.append(c + Vector2(cos(a), sin(a)) * (r - 0.05))
	for k in 5:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[(k + 2) % 5]
		var m := (a + b) * 0.5
		var d := b - a
		box(_glow, Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(m.x, y, m.y)), Vector3.ZERO, Vector3(0.05, 0.01, d.length()), col)
		var q: Vector2 = c + (a - c) * 1.12
		_skulls.append(Transform3D(Basis(Vector3.UP, atan2(c.x - q.x, c.y - q.y)), Vector3(q.x, y - 0.015, q.y)))
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = 1.4
	light.omni_range = 6.0
	light.position = Vector3(c.x, y + 1.2, c.y)
	add_child(light)


func _skull_heap(c: Vector2, n: int) -> void:
	var y: float = dg._floor_y(c, dg.sdf(c))
	var layers := [[0.0, 0.32, 6], [0.13, 0.17, 4], [0.26, 0.0, 1]]
	var placed := 0
	for l in layers:
		for k in int(l[2]):
			if placed >= n:
				break
			var a := TAU * k / float(l[2]) + _rng.randf_range(-0.3, 0.3)
			var p := c + Vector2(cos(a), sin(a)) * float(l[1])
			var b := Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.15), atan2(p.x - c.x, p.y - c.y) + _rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.2, 0.2)))
			_skulls.append(Transform3D(b, Vector3(p.x, y + float(l[0]), p.y)))
			placed += 1
	for k in 6:
		var o := Vector2(_rng.randf_range(-0.55, 0.55), _rng.randf_range(-0.55, 0.55))
		_bones.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(c.x + o.x, y + 0.012, c.y + o.y)))


# --- meshes ---------------------------------------------------------------------------------

func _finish() -> void:
	_stone.set_material(stone_material())
	var sm := MeshInstance3D.new()
	sm.mesh = _stone.commit()
	add_child(sm)
	_props.set_material(prop_material())
	var pm := MeshInstance3D.new()
	pm.mesh = _props.commit()
	add_child(pm)
	if _glow_used:
		var gm := _glow.commit()
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.vertex_color_use_as_albedo = true
		var gi := MeshInstance3D.new()
		gi.mesh = gm
		gi.material_override = glow
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(gi)
	for pair in [[_skulls, skull_mesh()], [_bones, bone_mesh()]]:
		var xs: Array[Transform3D] = pair[0]
		if xs.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pair[1]
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)
	_body.collision_layer = 1
	add_child(_body)


## The stone's: the walls' own (so the blocks match).
func stone_material() -> Material:
	return Dungeon._material("wall", "crypt")


static func prop_material() -> StandardMaterial3D:
	if _prop_mat == null:
		_prop_mat = StandardMaterial3D.new()
		_prop_mat.vertex_color_use_as_albedo = true
		_prop_mat.vertex_color_is_srgb = true
		_prop_mat.roughness = 0.85
	return _prop_mat


## A skull about 20 cm long, its base at the origin, looking along +Z.
static func skull_mesh() -> ArrayMesh:
	if _skull_mesh:
		return _skull_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var i := Transform3D()
	ellipsoid(st, i, Vector3(0, 0.105, -0.015), Vector3(0.074, 0.072, 0.094), BONE, 7, 10)
	ellipsoid(st, i, Vector3(0, 0.062, 0.05), Vector3(0.058, 0.05, 0.052), BONE, 5, 8)
	for sx in [-1.0, 1.0]:
		ellipsoid(st, i, Vector3(sx * 0.054, 0.07, 0.035), Vector3(0.02, 0.016, 0.04), BONE, 3, 6)     # cheekbones
		ellipsoid(st, i, Vector3(sx * 0.027, 0.083, 0.093), Vector3(0.021, 0.019, 0.012), DARK, 4, 6)   # eye sockets
	ellipsoid(st, i, Vector3(0, 0.055, 0.1), Vector3(0.009, 0.014, 0.008), DARK, 3, 5)
	box(st, i, Vector3(0, 0.021, 0.055), Vector3(0.072, 0.03, 0.06), BONE.darkened(0.08))           # jaw
	box(st, i, Vector3(0, 0.04, 0.086), Vector3(0.056, 0.014, 0.012), Color(0.86, 0.83, 0.72))     # teeth
	st.set_material(prop_material())
	_skull_mesh = st.commit()
	return _skull_mesh


## A long bone, 38 cm, lying along X, knobbed at both ends.
static func bone_mesh() -> ArrayMesh:
	if _bone_mesh:
		return _bone_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var i := Transform3D()
	box(st, i, Vector3(0, 0.0, 0), Vector3(0.32, 0.022, 0.024), BONE)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			ellipsoid(st, i, Vector3(sx * 0.165, 0.0, sz * 0.012), Vector3(0.03, 0.02, 0.019), BONE, 3, 5)
	st.set_material(prop_material())
	_bone_mesh = st.commit()
	return _bone_mesh


## A coffin lying on its back: its length along X (the head at -X), the bottom at y 0; the lid
## closed with a brass cross on it, or (open) pushed half off, the dark inside showing.
static func _coffin(st: SurfaceTool, xf: Transform3D, length: float, col: Color, open := false) -> void:
	var l := length * 0.5
	var sx := -l + length * 0.25
	var outline: Array[Vector2] = [Vector2(-l, -0.17), Vector2(sx, -0.26), Vector2(l, -0.15), Vector2(l, 0.15), Vector2(sx, 0.26), Vector2(-l, 0.17)]
	var h := 0.32
	prism(st, xf, outline, 0.0, h, col, DARK if open else col)
	var lid: Array[Vector2] = []
	for p in outline:
		lid.append(p * 1.05)
	var lx := xf
	if open:
		lx = xf * Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 0.22), Vector3(0.45, -0.02, 0.4))
	prism(st, lx, lid, h, h + 0.05, col.lightened(0.06), col.lightened(0.06))
	box(st, lx, Vector3(sx + 0.05, h + 0.055, 0), Vector3(0.6, 0.012, 0.05), BRASS)
	box(st, lx, Vector3(sx - 0.03, h + 0.055, 0), Vector3(0.05, 0.012, 0.3), BRASS)


## A cross standing up from the origin, h tall, d deep (from the front); col none: stone.
static func _cross(st: SurfaceTool, xf: Transform3D, h: float, d: float, col: Variant = null) -> void:
	var t := h * 0.16
	box(st, xf, Vector3(0, h * 0.5, -d * 0.5), Vector3(t, h, d), col)
	box(st, xf, Vector3(0, h * 0.7, -d * 0.5), Vector3(h * 0.58, t, d), col)


# --- geometry ---------------------------------------------------------------------------------

## A box (centre c, size s, local to xf); col none: no colour (the stone's surface).
static func box(st: SurfaceTool, xf: Transform3D, c: Vector3, s: Vector3, col: Variant = null) -> void:
	var h := s * 0.5
	for axis in 3:
		var u := Vector3.ZERO
		u[(axis + 1) % 3] = h[(axis + 1) % 3]
		var v := Vector3.ZERO
		v[(axis + 2) % 3] = h[(axis + 2) % 3]
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sg
			var f := c + n * h[axis]
			var q := [xf * (f - u - v), xf * (f + u - v), xf * (f + u + v), xf * (f - u + v)]
			var wn := (xf.basis * n).normalized()
			_tri(st, q[0], q[1], q[2], wn, wn, wn, col)
			_tri(st, q[0], q[2], q[3], wn, wn, wn, col)


## A prism: the outline (x, z; convex) from y0 to y1, its sides and bottom col, its top top_col.
static func prism(st: SurfaceTool, xf: Transform3D, outline: Array[Vector2], y0: float, y1: float, col: Color, top_col: Color) -> void:
	var mid := Vector2.ZERO
	for p in outline:
		mid += p
	mid /= outline.size()
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		var n2 := Vector2(b.y - a.y, a.x - b.x).normalized()
		if n2.dot((a + b) * 0.5 - mid) < 0.0:
			n2 = -n2
		var wn := (xf.basis * Vector3(n2.x, 0, n2.y)).normalized()
		var q := [xf * Vector3(a.x, y0, a.y), xf * Vector3(b.x, y0, b.y), xf * Vector3(b.x, y1, b.y), xf * Vector3(a.x, y1, a.y)]
		_tri(st, q[0], q[1], q[2], wn, wn, wn, col)
		_tri(st, q[0], q[2], q[3], wn, wn, wn, col)
	var up := (xf.basis * Vector3.UP).normalized()
	for i in range(1, outline.size() - 1):
		for lvl in [[y1, up, top_col], [y0, -up, col]]:
			var y: float = lvl[0]
			var p0 := xf * Vector3(outline[0].x, y, outline[0].y)
			var p1 := xf * Vector3(outline[i].x, y, outline[i].y)
			var p2 := xf * Vector3(outline[i + 1].x, y, outline[i + 1].y)
			_tri(st, p0, p1, p2, lvl[1], lvl[1], lvl[1], lvl[2])


static func ellipsoid(st: SurfaceTool, xf: Transform3D, c: Vector3, r: Vector3, col: Color, lat := 6, lon := 8) -> void:
	var rows := []
	for i in lat + 1:
		var th := PI * i / lat
		var row := []
		for j in lon:
			var ph := TAU * j / lon
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			row.append([xf * (c + d * r), (xf.basis * (d / r)).normalized()])
		rows.append(row)
	for i in lat:
		for j in lon:
			var a: Array = rows[i][j]
			var b: Array = rows[i][(j + 1) % lon]
			var cc: Array = rows[i + 1][(j + 1) % lon]
			var d: Array = rows[i + 1][j]
			if i > 0:
				_tri(st, a[0], b[0], cc[0], a[1], b[1], cc[1], col)
			if i < lat - 1:
				_tri(st, a[0], cc[0], d[0], a[1], cc[1], d[1], col)


## A triangle of three colours, wound to face n.
static func _tri_c(st: SurfaceTool, v: Array, n: Vector3, cols: Array) -> void:
	var o := [0, 1, 2] if (v[2] - v[0]).cross(v[1] - v[0]).dot(n) >= 0.0 else [0, 2, 1]
	for i in o:
		st.set_normal(n)
		st.set_color(cols[i])
		st.add_vertex(v[i])


## A triangle wound so that its front faces its normals (Godot: clockwise in front).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Variant) -> void:
	if (c - a).cross(b - a).dot(na + nb + nc) < 0.0:
		var t := b
		b = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
	for v in [[a, na], [b, nb], [c, nc]]:
		st.set_normal(v[1])
		if col != null:
			st.set_color(col)
		st.add_vertex(v[0])
