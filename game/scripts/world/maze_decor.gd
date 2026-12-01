class_name MazeDecor
extends CryptDecor
## The Labyrinth (Dungeon, kind "labyrinth"; design/dungeons.md): under a ruined palace, a maze
## of plastered corridors painted with frescoes (the walls' own: shaders/cave.gdshader). Here:
## red Minoan columns (wider at the top, a black cushion capital) round the entrance court and its
## altar with the horns of consecration; light wells (courts open to the sky: grass, an olive
## tree, a shaft of sunlight); the bones of the lost in the dead ends; big storage jars; in each
## Minotaur's chamber a ring of columns he can crash into (MazePillar), bones heaped by the
## walls, the horns over his chest.
##
## Columns, altars, the grass built here; jars and horns are models (game_src/batch19.sh).

const M := "maze/"
const RED := Color(0.5, 0.09, 0.05)
const BLACK := Color(0.07, 0.06, 0.055)
const OCHRE := Color(0.75, 0.55, 0.22)
const LIME := Color(0.74, 0.7, 0.6)
const GRASS := Color(0.3, 0.37, 0.15)
const EARTH := Color(0.3, 0.23, 0.15)
const PILLAR_RING := 4.8       ## m from a chamber's middle to its columns
const PILLARS := 6

var pillars: Array[MazePillar] = []


func build(p_dg: Dungeon, rng: RandomNumberGenerator) -> void:
	dg = p_dg
	_rng = rng
	_stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	_props.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in dg.torches:
		if not t is OmniLight3D:
			_taken.append([Vector2(t.position.x, t.position.z), 0.55])
	_entrance_court(dg.plan.caves[0].c)
	for bi in dg.plan.bosses.size():
		_chamber(dg.plan.bosses[bi])
	for c in dg.plan.courts:
		_court(c)
	_dead_ends()
	_scatter_lost()
	_jars()
	_finish()


func stone_material() -> Material:
	return Dungeon._material("wall", "maze_out")


# --- the entrance court -------------------------------------------------------------------------

## Four columns round an altar with the horns of consecration on it; a jar or two by the walls.
func _entrance_court(hub: Vector2) -> void:
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		var p := hub + Vector2(cos(a), sin(a)) * 3.3
		_column_at(p)
	_altar(hub, 0.0)
	spots.append(["court", Vector3(hub.x, 0, hub.y + 3.8), 0.0])
	facades += 1


## An altar block of limestone, the horns of consecration on it.
func _altar(p: Vector2, yaw: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, 0, p.y))
	box(_stone, xf, Vector3(0, 0.45, 0), Vector3(1.5, 0.9, 1.0))
	box(_props, xf, Vector3(0, 0.93, 0), Vector3(1.62, 0.07, 1.12), RED)
	if dg._prop(M + "horns", Vector3(p.x, 0.97, p.y), 1.25, yaw) == null:
		_horns(_props, xf * Transform3D(Basis(), Vector3(0, 0.97, 0)), 1.2)
	_collide_box(p, yaw, Vector3(1.5, 1.2, 1.0))
	_taken.append([p, 1.1])


## The horns of consecration in code (when the model is missing): a low block, two horns
## curving up and out.
static func _horns(st: SurfaceTool, xf: Transform3D, w: float) -> void:
	box(st, xf, Vector3(0, 0.08, 0), Vector3(w, 0.16, w * 0.3), LIME)
	for s in [-1.0, 1.0]:
		for i in 6:
			var t := float(i) / 6.0
			var x: float = s * (w * 0.22 + w * 0.22 * t * t)
			box(st, xf, Vector3(x, 0.16 + t * w * 0.55, 0), Vector3(0.12 * w * (1.0 - t * 0.5), w * 0.12, 0.12 * w * (1.0 - t * 0.5)), LIME)


func _column_at(p: Vector2) -> void:
	var h: float = dg._ceil_y(p, dg.sdf(p)) + 0.05
	column(_props, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(p.x, 0, p.y)), h)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 0.4
	cy.height = h
	cs.shape = cy
	cs.position = Vector3(p.x, h * 0.5, p.y)
	_body.add_child(cs)
	_taken.append([p, 0.7])


## A Minoan column `h` tall from xf's origin: a stone foot, the red shaft wider at the top, an
## ochre ring, a black cushion capital, a black slab over it.
static func column(st: SurfaceTool, xf: Transform3D, h: float) -> void:
	frustum(st, xf, 0.0, 0.14, 0.44, 0.42, LIME.darkened(0.2))
	var cap := h - 0.62
	frustum(st, xf, 0.14, cap, 0.24, 0.32, RED, 14)
	frustum(st, xf, cap, cap + 0.06, 0.34, 0.34, OCHRE, 14)
	ellipsoid(st, xf, Vector3(0, cap + 0.2, 0), Vector3(0.5, 0.17, 0.5), BLACK, 5, 14)
	box(st, xf, Vector3(0, h - 0.14, 0), Vector3(0.98, 0.28, 0.98), BLACK)


## A truncated cone's side from y0 (radius r0) to y1 (r1), n sides, and its top.
static func frustum(st: SurfaceTool, xf: Transform3D, y0: float, y1: float, r0: float, r1: float, col: Color, n := 10) -> void:
	var slope := (r0 - r1) / maxf(y1 - y0, 0.001)
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var n0 := (xf.basis * (d0 + Vector3(0, slope, 0))).normalized()
		var n1 := (xf.basis * (d1 + Vector3(0, slope, 0))).normalized()
		var p := [xf * (d0 * r0 + Vector3(0, y0, 0)), xf * (d1 * r0 + Vector3(0, y0, 0)), xf * (d1 * r1 + Vector3(0, y1, 0)), xf * (d0 * r1 + Vector3(0, y1, 0))]
		_tri(st, p[0], p[1], p[2], n0, n1, n1, col)
		_tri(st, p[0], p[2], p[3], n0, n1, n0, col)
		var up := (xf.basis * Vector3.UP).normalized()
		_tri(st, xf * Vector3(0, y1, 0), p[3], p[2], up, up, up, col)


# --- the light wells ----------------------------------------------------------------------------

## A court open to the sky: grass and earth, an olive tree grown up the shaft toward the light,
## lavender, a fallen column drum; sunlight falling down the shaft, the sky's blue at its top.
func _court(c: Dictionary) -> void:
	var cc: Vector2 = c.c
	var r: float = c.r
	var n := 18
	var y := 0.035
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var rr0 := r * (0.82 + 0.1 * sin(a0 * 3.0 + cc.x))
		var rr1 := r * (0.82 + 0.1 * sin(a1 * 3.0 + cc.x))
		var p0 := Vector3(cc.x + cos(a0) * rr0, y, cc.y + sin(a0) * rr0)
		var p1 := Vector3(cc.x + cos(a1) * rr1, y, cc.y + sin(a1) * rr1)
		var mid := Vector3(cc.x, y + 0.04, cc.y)
		_tri_c(_props, [mid, p0, p1], Vector3.UP, [GRASS, EARTH.lerp(GRASS, 0.4), EARTH.lerp(GRASS, 0.4)])
	var ta := _rng.randf() * TAU
	var tp := cc + Vector2(cos(ta), sin(ta)) * 1.6
	var tree := dg._prop("olive", Vector3(tp.x, 0, tp.y), 2.9, _rng.randf() * TAU, true, true)
	if tree:
		_collide_box(tp, 0.0, Vector3(0.35, 2.0, 0.35))
	for k in 3:
		var a := _rng.randf() * TAU
		var p := cc + Vector2(cos(a), sin(a)) * _rng.randf_range(1.6, r - 0.9)
		dg._prop("lavender", Vector3(p.x, 0, p.y), _rng.randf_range(0.7, 1.0), _rng.randf() * TAU, true)
	var a2 := _rng.randf() * TAU
	var dp := cc + Vector2(cos(a2), sin(a2)) * (r - 1.0)
	var dxf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.FORWARD, PI * 0.5), Vector3(dp.x, 0.3, dp.y))
	frustum(_props, dxf, -0.6, 0.6, 0.29, 0.3, RED, 12)
	_taken.append([cc, r - 0.4])
	# The shaft: a tube of limestone from the corridors' ceiling up to the sky, faced both ways
	# (from a corridor the hole in its ceiling shows the outside of it).
	var seg := 28
	var rr := r + 0.12
	var y0 := Dungeon.MAZE_CEIL - 0.2
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var c3 := Vector3(cc.x, 0, cc.y)
		var p := [c3 + d0 * rr + Vector3(0, y0, 0), c3 + d1 * rr + Vector3(0, y0, 0), c3 + d1 * rr + Vector3(0, Dungeon.COURT_SKY, 0), c3 + d0 * rr + Vector3(0, Dungeon.COURT_SKY, 0)]
		for sg in [-1.0, 1.0]:
			_tri(_stone, p[0], p[1], p[2], d0 * sg, d1 * sg, d1 * sg, null)
			_tri(_stone, p[0], p[2], p[3], d0 * sg, d1 * sg, d0 * sg, null)
		# A coping round the top, against the sky.
		var q0 := c3 + d0 * (rr - 0.3) + Vector3(0, Dungeon.COURT_SKY - 0.25, 0)
		var q1 := c3 + d1 * (rr - 0.3) + Vector3(0, Dungeon.COURT_SKY - 0.25, 0)
		_tri(_stone, q0, q1, p[2], -d0, -d1, -d1, null)
	# The sky above the shaft, and the sun down it.
	var sky := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(r * 2.2, r * 2.2)
	q.flip_faces = true                  # seen from below
	sky.mesh = q
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0.62, 0.78, 1.0)
	sm.disable_fog = true
	sky.material_override = sm
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.position = Vector3(cc.x, Dungeon.COURT_SKY - 0.3, cc.y)
	dg.add_child(sky)
	var sun := SpotLight3D.new()
	sun.light_color = Color(1.0, 0.93, 0.8)
	sun.light_energy = 9.0
	sun.spot_range = Dungeon.COURT_SKY + 3.0
	sun.spot_angle = 24.0
	sun.spot_attenuation = 0.4
	sun.shadow_enabled = true
	sun.position = Vector3(cc.x + 0.8, Dungeon.COURT_SKY - 0.5, cc.y + 0.5)
	sun.rotation = Vector3(-PI * 0.5 + 0.08, 0, 0)
	dg.add_child(sun)
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.75, 0.85, 1.0)
	fill.light_energy = 1.0
	fill.omni_range = 7.5
	fill.position = Vector3(cc.x, 3.0, cc.y)
	dg.add_child(fill)
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/light_beam.gdshader")
	for b in [[-0.6, 0.4, 1.4], [0.7, -0.3, 1.1]]:
		var top := Vector3(cc.x + float(b[0]), Dungeon.COURT_SKY - 1.0, cc.y + float(b[1]))
		var end := Vector3(cc.x + float(b[0]) * 0.4 - 0.6, 0.05, cc.y + float(b[1]) * 0.4 - 0.3)
		var yv := (top - end).normalized()
		var x1 := (Vector3.RIGHT - yv * yv.dot(Vector3.RIGHT)).normalized()
		for xv: Vector3 in [x1, yv.cross(x1)]:
			var beam := MeshInstance3D.new()
			var bq := QuadMesh.new()
			bq.size = Vector2(float(b[2]), top.distance_to(end))
			beam.mesh = bq
			beam.material_override = bm
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			beam.transform = Transform3D(Basis(xv, yv, xv.cross(yv)), (top + end) * 0.5)
			dg.add_child(beam)
	spots.append(["well", Vector3(cc.x, 0, cc.y), 0.0])
	facades += 1


# --- the Minotaur's chamber ---------------------------------------------------------------------

## A ring of columns (MazePillar: he crashes into them, they crack and fall), the chest at the
## far side under the horns on an altar, bones heaped by the walls.
func _chamber(c: Dictionary) -> void:
	var cc: Vector2 = c.c
	var dir: Vector2 = c.dir
	var r: float = c.r
	var chest: Vector2 = cc + dir * (r - 2.3)
	_taken.append([chest, 1.3])
	spots.append(["chest", Vector3(cc.x, 0, cc.y), atan2(-dir.x, -dir.y)])
	for k in PILLARS:
		var d := dir.rotated(deg_to_rad(30.0 + 60.0 * k))
		var p := cc + d * PILLAR_RING
		var h: float = dg._ceil_y(p, dg.sdf(p)) + 0.05
		var pl := MazePillar.make(h, _rng.randf() * TAU)
		dg.add_child(pl)
		pl.position = Vector3(p.x, 0, p.y)
		pillars.append(pl)
		_taken.append([p, 0.8])
	var ap: Vector2 = dg._near_wall(cc, dir, 0.7)
	_altar(ap, atan2(dir.x, dir.y))
	# Two bronze braziers either side of the chest, a glow over the middle.
	var side := Vector2(-dir.y, dir.x)
	for sgn in [-1.0, 1.0]:
		_brazier(chest + side * sgn * 2.0 - dir * 0.3)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.7, 0.42)
	glow.light_energy = 1.4
	glow.omni_range = 9.0
	glow.position = Vector3(cc.x, 4.0, cc.y)
	dg.add_child(glow)
	for k in 2:
		var d := dir.rotated(deg_to_rad(_rng.randf_range(80.0, 130.0) * (1.0 if k == 0 else -1.0)))
		var hp: Vector2 = dg._near_wall(cc, d, 0.7)
		if not _blocked(hp, 0.6):
			_skull_heap(hp, 9)
			_taken.append([hp, 0.7])


func _brazier(p: Vector2) -> void:
	var top := 0.9
	var n := dg._prop("tomb/brazier", Vector3(p.x, 0, p.y), 1.1, _rng.randf() * TAU, false, true)
	if n:
		var bx := Placement._aabb(n)
		top = n.position.y + bx.end.y * n.scale.y - 0.08
	else:
		frustum(_props, Transform3D(Basis(), Vector3(p.x, 0, p.y)), 0.0, top, 0.25, 0.4, Color(0.45, 0.32, 0.15))
	_collide_box(p, 0.0, Vector3(0.7, top, 0.7))
	var f := DungeonEntrance.flames(0.85)
	f.position = Vector3(p.x, top, p.y)
	dg.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.68, 0.38)
	l.light_energy = 2.0
	l.omni_range = 9.0
	l.position = Vector3(p.x, top + 0.8, p.y)
	dg.add_child(l)
	_taken.append([p, 0.6])


# --- the lost ------------------------------------------------------------------------------------

## In most dead ends the remains of someone who never found the way out: a skull against the far
## wall, bones round it, now and then a dropped torch or a jar.
func _dead_ends() -> void:
	var courts: Array = dg.plan.courts.map(func(c): return int(c.cell))
	var halls: Array = dg.plan.bosses.map(func(b): return int(b.cell))
	for i: int in dg.plan.dead_ends:
		if courts.has(i) or halls.has(i) or i == int(dg.plan.start) or _rng.randf() < 0.25:
			continue
		var cell: Vector2 = dg.plan.nodes[i]
		var way: Vector2 = (dg.plan.nodes[dg.plan.links[i][0]] - cell).normalized()
		var p: Vector2 = dg._near_wall(cell, -way, 0.35)
		if _blocked(p, 0.5):
			continue
		var y: float = dg._floor_y(p, dg.sdf(p))
		var yaw := atan2(way.x, way.y) + _rng.randf_range(-0.5, 0.5)
		_skulls.append(Transform3D(Basis.from_euler(Vector3(-0.2, yaw, _rng.randf_range(-0.3, 0.3))), Vector3(p.x, y + 0.02, p.y)))
		for b in _rng.randi_range(3, 6):
			var o := Vector2(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.2, 0.9)).rotated(-yaw)
			var q := p + o
			_bones.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(q.x, y + 0.012, q.y)))
		if _rng.randf() < 0.4:
			var t := p + way * 0.9 + Vector2(-way.y, way.x) * _rng.randf_range(-0.6, 0.6)
			box(_props, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(t.x, y + 0.03, t.y)), Vector3.ZERO, Vector3(0.05, 0.05, 0.6), Color(0.2, 0.13, 0.08))
		_taken.append([p, 0.7])
		spots.append(["lost", Vector3(cell.x, 0, cell.y) + Vector3(way.x, 0, way.y) * 2.0, atan2(way.x, way.y)])
		facades += 1


## Bones here and there along the ways (one cell in six): someone who fell where he stood.
func _scatter_lost() -> void:
	var nodes: Array = dg.plan.nodes
	for i in Dungeon.MAZE_W * Dungeon.MAZE_H:
		if _rng.randf() > 0.17 or i == int(dg.plan.start):
			continue
		var cell: Vector2 = nodes[i]
		var a := _rng.randf() * TAU
		var p: Vector2 = dg._near_wall(cell, Vector2(cos(a), sin(a)), 0.5)
		if _blocked(p, 0.5):
			continue
		var y: float = dg._floor_y(p, dg.sdf(p))
		if _rng.randf() < 0.6:
			_skulls.append(Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.2), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))), Vector3(p.x, y + 0.02, p.y)))
		for b in _rng.randi_range(2, 5):
			var o := Vector2(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.7, 0.7))
			_bones.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(p.x + o.x, y + 0.012, p.y + o.y)))
		_taken.append([p, 0.5])


## Storage jars in the corners of about one cell in five, against a wall with no way through.
func _jars() -> void:
	var nodes: Array = dg.plan.nodes
	for i in Dungeon.MAZE_W * Dungeon.MAZE_H:
		if _rng.randf() > 0.22:
			continue
		var cell: Vector2 = nodes[i]
		var walls: Array = []
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			if not (dg.plan.links[i] as Array).any(func(o): return (nodes[o] - cell).normalized().dot(d) > 0.9):
				walls.append(d)
		if walls.is_empty():
			continue
		var d: Vector2 = walls[_rng.randi() % walls.size()]
		var p: Vector2 = dg._near_wall(cell + Vector2(-d.y, d.x) * _rng.randf_range(-0.9, 0.9), d, 0.55)
		if _blocked(p, 0.6) or dg.sdf(p) > -0.4:
			continue
		if dg._prop(M + "pithos", Vector3(p.x, 0, p.y), _rng.randf_range(1.2, 1.5), _rng.randf() * TAU, false, true):
			_collide_box(p, 0.0, Vector3(0.8, 1.4, 0.8))
			_taken.append([p, 0.6])
