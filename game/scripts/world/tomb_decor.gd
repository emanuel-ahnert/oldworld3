class_name TombDecor
extends CryptDecor
## The pyramid tomb (Dungeon, kind "pyramid"; design/dungeons.md): its furnishings. Along the
## corridors and round the chambers, niches in the painted walls: upright sarcophagi in tall
## niches, false doors (a stepped frame round a narrow dark door the dead come and go by),
## shelves of canopic jars, a pharaoh's statue. In the hall a fire in a bronze brazier and
## columns round it; in every burial chamber the sarcophagus on its dais, a jackal shrine on each
## side of the chest, the gold hoard, braziers burning. Jars and a few bones by the walls.
##
## The niches and dais are built in code (the walls' own sandstone, CryptDecor's helpers); the
## sarcophagus, jars, statues, columns, braziers and the hoard are models (game_src/batch17.sh).

const T := "tomb/"                     ## the models: res://assets/props/tomb/
## m a niche stands out of the wall (the crypt's 0.35 left the recesses behind the upright
## walls' face: the painted wall showed inside them)
const TOMB_OUT := 0.72
const JACKAL_FRONT := PI / 2          ## the jackal shrine model faces its +X (yaw it a quarter back)
const GOLD := Color(0.78, 0.58, 0.18)
const LAPIS := Color(0.1, 0.22, 0.52)
const RED := Color(0.52, 0.13, 0.07)
const TURQ := Color(0.12, 0.45, 0.42)

var props := 0                         ## (test: counted)


func build(p_dg: Dungeon, rng: RandomNumberGenerator) -> void:
	dg = p_dg
	_rng = rng
	_stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	_props.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in dg.torches:
		if not t is OmniLight3D:
			_taken.append([Vector2(t.position.x, t.position.z), 0.55])
	_hall()
	for bi in dg.plan.bosses.size():
		_burial_chamber(dg.plan.bosses[bi])
	# Niches round the caves (between the torches), then along the corridors' walls.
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
					at += _rng.randf_range(3.5, 5.5)
				else:
					at += 1.0
	_scatter()
	_finish()


func stone_material() -> Material:
	return Dungeon._material("wall", "tomb")


# --- the hall and the burial chambers --------------------------------------------------------

## The hall: a fire in a bronze brazier in the middle, four columns round it clear of the ways
## out.
func _hall() -> void:
	var hub: Vector2 = dg.plan.caves[0].c
	_brazier(hub, 1.25)
	_taken.append([hub, 1.6])
	var a0 := _rng.randf() * TAU
	var placed := 0
	for k in 12:
		if placed >= 4:
			break
		var a := a0 + TAU * k / 12.0
		var p := hub + Vector2(cos(a), sin(a)) * 4.0
		if _on_a_way(p, 2.4) or dg.sdf(p) > -1.2 or _blocked(p, 0.8):
			continue
		var col := dg._prop(T + "column", Vector3(p.x, 0, p.y), Dungeon.WALL_H + 2.7, a, false, true)
		if col == null:
			box(_stone, Transform3D(Basis(), Vector3(p.x, 0, p.y)), Vector3(0, 3.1, 0), Vector3(0.8, 6.2, 0.8))
		props += 1
		_collide_box(p, a, Vector3(0.9, 6.0, 0.9))
		_taken.append([p, 1.0])
		placed += 1


## Whether p lies on the way from the hall into a tunnel (the first 7 m of each), within r.
func _on_a_way(p: Vector2, r: float) -> bool:
	for t in dg.plan.tunnels:
		var pts: Array = Dungeon._densify(t.pts)
		var ends := [pts.slice(0, 8), pts.slice(maxi(0, pts.size() - 8))] if t == dg.plan.tunnels[0] else [pts.slice(0, 8)]
		for part in ends:
			for q: Vector2 in part:
				if p.distance_to(q) < r:
					return true
	return false


## A burial chamber: the chest at the far side (Dungeon), the sarcophagus on its dais to one
## side, a jackal shrine on either side of the chest, the hoard, two braziers, canopic jars at
## the dais's corners.
func _burial_chamber(c: Dictionary) -> void:
	var dir: Vector2 = c.dir
	var side := Vector2(-dir.y, dir.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var chest: Vector2 = c.c + dir * (Dungeon.BOSS_R - 2.3)
	_taken.append([chest, 1.3])
	var sc: Vector2 = c.c + dir * 1.6 + side * 3.0
	_sarcophagus_dais(sc, (dir * 0.5 + side).normalized())
	var back: Vector2 = (c.c - sc).normalized()
	spots.append(["sarcophagus", Vector3(sc.x + back.x * 1.4, 0, sc.y + back.y * 1.4), atan2(back.x, back.y)])
	# The shrines face into the chamber (-dir), either side of the chest.
	for s in [-1.0, 1.0]:
		var p: Vector2 = chest + Vector2(-dir.y, dir.x) * s * 2.1 - dir * 0.2
		if dg.sdf(p) > -0.8:
			p = dg._near_wall(c.c, (p - c.c).normalized(), 1.0)
		var j := dg._prop(T + "jackal_statue", Vector3(p.x, 0, p.y), 1.9, atan2(-dir.x, -dir.y) - JACKAL_FRONT)
		if j:
			Placement.add_box_collision(j)
			props += 1
		_taken.append([p, 1.1])
	var hp: Vector2 = chest - side * 1.4 - dir * 1.1
	if not _blocked(hp, 0.5):
		var h := dg._prop(T + "hoard", Vector3(hp.x, 0, hp.y), 1.3, _rng.randf() * TAU)
		if h:
			props += 1
		_taken.append([hp, 0.9])
	spots.append(["chest", Vector3(c.c.x, 0, c.c.y), atan2(-dir.x, -dir.y)])
	for s in [-1.0, 1.0]:
		var bp: Vector2 = c.c - dir * 3.4 + Vector2(-dir.y, dir.x) * s * 3.6
		if dg.sdf(bp) < -0.9 and not _blocked(bp, 0.6):
			_brazier(bp, 0.95)
			_taken.append([bp, 0.8])


## A brazier with a fire burning in it and its light.
func _brazier(p: Vector2, size: float) -> void:
	var top := 0.75 * size
	var n := dg._prop(T + "brazier", Vector3(p.x, 0, p.y), size, _rng.randf() * TAU, false, true)
	if n:
		var box := Placement._aabb(n)
		top = n.position.y + box.end.y * n.scale.y - 0.08
		props += 1
	else:
		box(_stone, Transform3D(Basis(), Vector3(p.x, 0, p.y)), Vector3(0, top * 0.5, 0), Vector3(0.8, top, 0.8))
	_collide_box(p, 0.0, Vector3(0.8 * size, top, 0.8 * size))
	var f := DungeonEntrance.flames(0.9 * size)
	f.position = Vector3(p.x, top, p.y)
	dg.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.68, 0.38)
	l.light_energy = 2.2
	l.omni_range = 10.0
	l.position = Vector3(p.x, top + 0.8, p.y)
	dg.add_child(l)
	dg.torches.append(l)


## The sarcophagus lying on a dais of two steps, its length along `along`, canopic jars at the
## corners.
func _sarcophagus_dais(c: Vector2, along: Vector2) -> void:
	var yaw := atan2(-along.y, along.x)
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, 0, c.y))
	box(_stone, xf, Vector3(0, 0.1, 0), Vector3(3.0, 0.3, 1.6))
	box(_stone, xf, Vector3(0, 0.3, 0), Vector3(2.6, 0.2, 1.25))
	# A painted band round the top step.
	for s in [-1.0, 1.0]:
		box(_props, xf, Vector3(0, 0.33, s * 0.63), Vector3(2.6, 0.06, 0.012), LAPIS)
	_sarcophagus(xf * Transform3D(Basis(), Vector3(0, 0.4, 0)), 2.2, false)
	for cx in [-1.35, 1.35]:
		for cz in [-0.68, 0.68]:
			var w: Vector3 = xf * Vector3(cx, 0.25, cz)
			if dg._prop(T + "canopic", w, 0.42, yaw + _rng.randf_range(-0.4, 0.4), false, true):
				props += 1
	_collide_box(c, yaw, Vector3(3.0, 1.3, 1.6))
	_taken.append([c, 1.9])


## The sarcophagus: a mummy-shaped case built here (gold, lapis bands round the legs, a broad
## collar in turquoise, red and gold), the golden mask (a model) on its face. Lying: its length
## along x (the head at -x), the bottom at y 0, the face up; upright: the head up, the face out
## along +Z, the back at z 0. `length` m long. (The generated "sarcophagus" came out a mask.)
const CASE := [[0.0, 0.29, 0.42], [0.12, 0.31, 0.44], [0.2, 0.25, 0.37], [0.28, 0.38, 0.45], [0.5, 0.34, 0.41],
	[0.75, 0.26, 0.35], [0.92, 0.2, 0.31], [1.0, 0.22, 0.36]]      ## [t head..foot, half width, height]


func _sarcophagus(xf: Transform3D, length: float, upright: bool) -> bool:
	if upright:
		xf = xf * Transform3D(Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)), Vector3(0, length * 0.5, 0))
	var k := length / 2.1                       # (the profile is for a 2.1 m case)
	var n := 22
	var m := 10
	var rings := []
	for i in n + 1:
		var t := float(i) / n
		var j := 0
		while j < CASE.size() - 2 and t > float(CASE[j + 1][0]):
			j += 1
		var f := clampf((t - float(CASE[j][0])) / (float(CASE[j + 1][0]) - float(CASE[j][0])), 0.0, 1.0)
		var w := lerpf(CASE[j][1], CASE[j + 1][1], f) * k
		var h := lerpf(CASE[j][2], CASE[j + 1][2], f) * k
		var x := -length * 0.5 + t * length
		var col := GOLD
		if t > 0.24 and t < 0.36:
			col = [TURQ, GOLD, RED, GOLD, LAPIS][int((t - 0.24) / 0.024) % 5]
		elif t > 0.4 and fmod(t * 15.0, 1.0) < 0.3:
			col = LAPIS
		var ring := []
		for q in m + 1:
			var ph := PI * q / m
			var pnt := Vector3(x, h * sin(ph), w * cos(ph))
			var nrm := Vector3(0, sin(ph) / h, cos(ph) / w).normalized()
			ring.append([xf * pnt, (xf.basis * nrm).normalized(), col])
		rings.append(ring)
	for i in n:
		for q in m:
			var a0: Array = rings[i][q]
			var a1: Array = rings[i][q + 1]
			var b0: Array = rings[i + 1][q]
			var b1: Array = rings[i + 1][q + 1]
			_tri(_props, a0[0], b0[0], b1[0], a0[1], b0[1], b1[1], a0[2])
			_tri(_props, a0[0], b1[0], a1[0], a0[1], b1[1], a1[1], a0[2])
	# The ends.
	for e in [[0, -1.0], [n, 1.0]]:
		var ring: Array = rings[e[0]]
		var en := (xf.basis * Vector3(e[1], 0, 0)).normalized()
		for q in range(1, m - 1):
			_tri(_props, ring[0][0], ring[q][0], ring[q + 1][0], en, en, en, GOLD.darkened(0.2))
	# The mask on the face (the model faces +Z, its top +Y): face up, the top toward the head.
	var path := "res://assets/props/%smask.glb" % T
	if ResourceLoader.exists(path):
		var mk: Node3D = load(path).instantiate()
		add_child(mk)
		var box := Placement._aabb(mk)
		var s := 0.56 * k / maxf(box.size.x, 0.001)
		var c := box.get_center()
		var b := Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)).scaled(Vector3.ONE * s)
		mk.transform = xf * Transform3D(b, Vector3(-length * 0.5 + 0.34 * k, 0.3 * k, 0) - b * c)
	props += 1
	return true


# --- the niches in the walls --------------------------------------------------------------

func _try_wall(c: Vector2, dir: Vector2, reach: float) -> bool:
	var p = _wall_at(c, dir, reach)
	if p == null:
		return false
	var r := _rng.randf()
	var kind := "sarcophagus" if r < 0.35 else ("false_door" if r < 0.6 else ("canopic" if r < 0.85 else "statue"))
	var hw := {"sarcophagus": 0.8, "false_door": 1.05, "canopic": 1.1, "statue": 0.8}[kind] as float
	var g: Vector2 = dg._grad(p)
	var t := Vector2(-g.y, g.x)
	for e in [-hw - 0.1, -hw * 0.5, hw * 0.5, hw + 0.1]:
		if absf(dg.sdf(p + t * e)) > 0.25:
			return false
	var front: Vector2 = p - g * TOMB_OUT
	for e in [-hw, 0.0, hw]:
		if _blocked(front + t * e * 0.8, 0.45):
			return false
	var xf := Transform3D(Basis(Vector3.UP, atan2(-g.x, -g.y)), Vector3(front.x, 0, front.y))
	match kind:
		"sarcophagus": _sarcophagus_niche(xf)
		"false_door": _false_door(xf)
		"canopic": _canopic_shelf(xf)
		_: _statue_niche(xf)
	for e in [-hw, 0.0, hw]:
		_taken.append([front + t * e * 0.8, 0.45])
	facades += 1
	spots.append([kind, xf.origin, atan2(-g.x, -g.y)])
	return true


## A tall niche with an upright sarcophagus in it, a winged sun over the lintel.
func _sarcophagus_niche(xf: Transform3D) -> void:
	var w := 1.6
	var ow := 1.0
	var y0 := 0.15
	var oy := 2.35
	var top := 2.75
	_plinth_and_cornice(xf, w, y0, top)
	for sx in [-1.0, 1.0]:
		box(_stone, xf, Vector3(sx * (ow + w) * 0.25, (y0 + oy) * 0.5, -DEEP * 0.5), Vector3((w - ow) * 0.5, oy - y0, DEEP))
	box(_stone, xf, Vector3(0, (oy + top) * 0.5, -DEEP * 0.5), Vector3(w, top - oy, DEEP))
	_recess(xf, 0.0, y0, ow, oy - y0, 0.66)
	_sarcophagus(xf * Transform3D(Basis(), Vector3(0, y0 + 0.02, -0.64)), 2.05, true)
	_winged_sun(xf * Transform3D(Basis(), Vector3(0, oy + 0.2, 0.004)), 0.55)
	_collide(xf, w, top + 0.16)


## A false door: a stepped frame of three recesses round a narrow dark door, a painted panel
## over it (the dead's offering table).
func _false_door(xf: Transform3D) -> void:
	var w := 2.1
	var y0 := 0.1
	var top := 2.9
	_plinth_and_cornice(xf, w, y0, top)
	# The frame steps in: three layers, each narrower and further back.
	for i in 3:
		var ww := w - 0.5 * i
		var d := 0.08 * (i + 1)
		var h := top - y0 - 0.25 * i
		for sx in [-1.0, 1.0]:
			box(_stone, xf, Vector3(sx * (ww * 0.5 - 0.125), y0 + h * 0.5, -d - (DEEP - d) * 0.5), Vector3(0.25, h, DEEP - d))
		box(_stone, xf, Vector3(0, y0 + h - 0.125, -d - (DEEP - d) * 0.5), Vector3(ww, 0.25, DEEP - d))
	var dw := w - 1.5
	var dh := top - y0 - 0.75
	_recess(xf, 0.0, y0, dw, dh - 0.45, 0.55)
	box(_stone, xf, Vector3(0, y0 + dh - 0.225, -0.24 - (DEEP - 0.24) * 0.5), Vector3(dw, 0.45, DEEP - 0.24))
	# The panel over the door: the dead before his table, in paint (bands of colour).
	var py := y0 + dh - 0.4
	box(_props, xf, Vector3(0, py + 0.18, -0.235), Vector3(dw - 0.06, 0.36, 0.01), Color(0.8, 0.7, 0.5))
	for k in 4:
		var col: Color = [LAPIS, RED, TURQ, GOLD][k]
		box(_props, xf, Vector3(-dw * 0.35 + k * dw * 0.23, py + 0.18, -0.228), Vector3(0.07, 0.24, 0.01), col)
	_collide(xf, w, top + 0.16)


## A low, wide shelf at waist height with canopic jars standing in it.
func _canopic_shelf(xf: Transform3D) -> void:
	var w := 2.2
	var ow := 1.8
	var y0 := 0.85
	var oh := 0.75
	var top := 2.0
	_plinth_and_cornice(xf, w, 0.0, top)
	box(_stone, xf, Vector3(0, y0 * 0.5, -DEEP * 0.5), Vector3(w, y0, DEEP))
	for sx in [-1.0, 1.0]:
		box(_stone, xf, Vector3(sx * (ow + w) * 0.25, y0 + oh * 0.5, -DEEP * 0.5), Vector3((w - ow) * 0.5, oh, DEEP))
	box(_stone, xf, Vector3(0, (y0 + oh + top) * 0.5, -DEEP * 0.5), Vector3(w, top - y0 - oh, DEEP))
	_recess(xf, 0.0, y0, ow, oh, 0.6)
	var n := _rng.randi_range(3, 4)
	for k in n:
		var x := lerpf(-0.6, 0.6, float(k) / maxf(1.0, n - 1.0))
		var w3: Vector3 = xf * Vector3(x, y0, -0.32)
		var j := dg._prop(T + "canopic", w3, _rng.randf_range(0.45, 0.52), xf.basis.get_euler().y + _rng.randf_range(-0.3, 0.3), false, true)
		if j:
			props += 1
	_winged_sun(xf * Transform3D(Basis(), Vector3(0, y0 + oh + 0.25, 0.004)), 0.5)
	_collide(xf, w, top + 0.16)


## A tall niche with a pharaoh's statue standing in it.
func _statue_niche(xf: Transform3D) -> void:
	var w := 1.6
	var ow := 1.1
	var y0 := 0.25
	var oy := 2.6
	var top := 3.0
	_plinth_and_cornice(xf, w, y0, top)
	for sx in [-1.0, 1.0]:
		box(_stone, xf, Vector3(sx * (ow + w) * 0.25, (y0 + oy) * 0.5, -DEEP * 0.5), Vector3((w - ow) * 0.5, oy - y0, DEEP))
	box(_stone, xf, Vector3(0, (oy + top) * 0.5, -DEEP * 0.5), Vector3(w, top - oy, DEEP))
	_recess(xf, 0.0, y0, ow, oy - y0, 0.66)
	var w3: Vector3 = xf * Vector3(0, y0, -0.36)
	var st := dg._prop("ancient/statue", w3, 1.7, xf.basis.get_euler().y, false, true)
	if st:
		props += 1
	_winged_sun(xf * Transform3D(Basis(), Vector3(0, oy + 0.2, 0.004)), 0.55)
	_collide(xf, w, top + 0.16)


## The winged sun disc in gold and lapis on the face of a lintel (w: half its span), centred at
## the origin of xf, standing out a little from z 0.
func _winged_sun(xf: Transform3D, w: float) -> void:
	ellipsoid(_props, xf, Vector3(0, 0, 0.0), Vector3(0.09, 0.09, 0.025), GOLD, 4, 10)
	for sx in [-1.0, 1.0]:
		for k in 3:
			var y := 0.05 - k * 0.04
			var l := w * (1.0 - k * 0.18) - 0.1
			box(_props, xf, Vector3(sx * (0.1 + l * 0.5), y, 0.0), Vector3(l, 0.03, 0.02), GOLD if k != 1 else LAPIS)
		# The uraeus cobras either side of the disc.
		box(_props, xf, Vector3(sx * 0.11, -0.02, 0.012), Vector3(0.025, 0.12, 0.02), GOLD.darkened(0.2))


## Canopic jars and a few bones by the corridors' walls.
func _scatter() -> void:
	for ti in range(1, dg.plan.tunnels.size()):
		var pts: Array = Dungeon._densify(dg.plan.tunnels[ti].pts)
		var at := 3.0
		while at < pts.size() - 2:
			var q: Vector2 = pts[int(at)]
			var ahead: Vector2 = (pts[mini(int(at) + 1, pts.size() - 1)] - q).normalized()
			var sd := Vector2(-ahead.y, ahead.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
			var p: Vector2 = dg._near_wall(q, sd, 0.55) + ahead * _rng.randf_range(-0.4, 0.4)
			if not _blocked(p, 0.4):
				var y: float = dg._floor_y(p, dg.sdf(p))
				if _rng.randf() < 0.55:
					for k in _rng.randi_range(1, 2):
						var o := ahead * (k * 0.42)
						if dg._prop(T + "canopic", Vector3(p.x + o.x, y - 0.02, p.y + o.y), _rng.randf_range(0.4, 0.5), _rng.randf() * TAU, false, true):
							props += 1
				else:
					if _rng.randf() < 0.4:
						_skulls.append(Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))), Vector3(p.x, y - 0.01, p.y)))
					for b in _rng.randi_range(1, 2):
						var o := Vector2(_rng.randf_range(-0.35, 0.35), _rng.randf_range(-0.35, 0.35))
						_bones.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(p.x + o.x, y + 0.012, p.y + o.y)))
			at += _rng.randf_range(3.0, 6.0)
