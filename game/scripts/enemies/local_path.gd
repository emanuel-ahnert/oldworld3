class_name LocalPath
## Ways round obstacles for the enemies (Enemy._steer) in the open world: an A* (Godot's
## AStarGrid2D, in C++) over a walk grid of CELL m cells, a cell blocked where an enemy's body
## would touch something solid (a fence section, a crate, a gravestone, a house, a trunk).
## Feeling ahead alone (the probes) walked them into the corners of graveyard fences and into
## pockets between crates, where every way ahead was blocked and they stood there.
##
## A grid covers SPAN m round a point snapped to SNAP m (start and goal near it), one per body
## size (RADII); made on first need from one physics query for everything in it, each shape's
## footprint painted onto the cells (widened by the body's radius), and kept until a zone comes
## or goes. (Testing each cell by a physics query while searching, in GDScript, took 20-90 ms a
## search; and a thin fence fell between two coarse cells.)

const CELL := 0.6
const SPAN := 96.0
const SNAP := 32.0
const RADII := [0.3, 0.45, 0.65, 0.9, 1.3]        ## body sizes the grids are made for (m, rounded up)
const MAX_GRIDS := 10
const LOW := 0.35                    ## m over the ground: lower than this doesn't block (a step)
const HIGH := 2.2                    ## m: higher than this doesn't either (a roof, a branch)
const MASK := 1 | Terrain.BORDER_LAYER | Terrain.FOE_LAYER | Terrain.LOW_LAYER
const PER_FRAME := 3                 ## searches a physics frame, all enemies together

static var _grids := {}              ## Vector3i(snap x, snap z, radius index) -> Dictionary
static var _frame := -1
static var _used := 0
static var _built := 0               ## grids made this frame (at most one)
static var stat_ms := 0.0            ## (test) the last grid's making


## Forget the grids (a zone loaded or unloaded: its obstacles came or went).
static func forget() -> void:
	_grids.clear()


static func _budget() -> bool:
	var f := Engine.get_physics_frames()
	if f != _frame:
		_frame = f
		_used = 0
		_built = 0
	return _used < PER_FRAME


static func _radius_index(r: float) -> int:
	for i in RADII.size():
		if r * 0.85 <= RADII[i]:
			return i
	return RADII.size() - 1


## The grid for a body of radius `r` round `at` (made if need be; empty: none may be made this
## frame).
static func _grid(at: Vector3, r: float) -> Dictionary:
	_budget()
	var ri := _radius_index(r)
	var key := Vector3i(roundi(at.x / SNAP), roundi(at.z / SNAP), ri)
	var g: Dictionary = _grids.get(key, {})
	if not g.is_empty():
		g.used = Engine.get_physics_frames()
		return g
	if _built > 0:
		return {}
	_built += 1
	if _grids.size() >= MAX_GRIDS:
		var old: Variant = null
		for k in _grids:
			if old == null or _grids[k].used < _grids[old].used:
				old = k
		_grids.erase(old)
	var us := Time.get_ticks_usec()
	g = _make(Vector2(key.x * SNAP - SPAN / 2.0, key.y * SNAP - SPAN / 2.0), RADII[ri])
	stat_ms = (Time.get_ticks_usec() - us) / 1000.0
	if OS.get_cmdline_user_args().has("--detour-log"):
		print("PATHGRID %s r%.2f made in %.1f ms" % [key, RADII[ri], stat_ms])     # test
	g.used = Engine.get_physics_frames()
	_grids[key] = g
	return g


static func _make(origin: Vector2, rad: float) -> Dictionary:
	var n := int(SPAN / CELL)
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, n, n)
	a.cell_size = Vector2.ONE
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.update()
	var g := {"astar": a, "origin": origin, "n": n}
	var space := World.root.get_world_3d().direct_space_state if World.root else null
	if space == null:
		return g
	# Everything solid in the square (tall enough to hold all heights), each of its shapes
	# painted on.
	var box := BoxShape3D.new()
	box.size = Vector3(SPAN, 2000.0, SPAN)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = MASK
	q.collide_with_areas = false
	q.transform = Transform3D(Basis(), Vector3(origin.x + SPAN / 2.0, 0.0, origin.y + SPAN / 2.0))
	for hit: Dictionary in space.intersect_shape(q, 8192):
		if hit.collider is CharacterBody3D:
			continue                      # (the hero, enemies, imps: they move)
		var body: RID = hit.rid
		var si: int = hit.shape
		var shape := PhysicsServer3D.body_get_shape(body, si)
		var xf := (PhysicsServer3D.body_get_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D) \
			* PhysicsServer3D.body_get_shape_transform(body, si)
		_paint(g, shape, xf, rad)
	return g


## One shape's footprint on the cells: what of it stands between LOW and HIGH over the ground.
static func _paint(g: Dictionary, shape: RID, xf: Transform3D, rad: float) -> void:
	var data = PhysicsServer3D.shape_get_data(shape)
	match PhysicsServer3D.shape_get_type(shape):
		PhysicsServer3D.SHAPE_HEIGHTMAP, PhysicsServer3D.SHAPE_WORLD_BOUNDARY:
			return                        # (the ground itself)
		PhysicsServer3D.SHAPE_CYLINDER, PhysicsServer3D.SHAPE_CAPSULE, PhysicsServer3D.SHAPE_SPHERE:
			var cr: float = float(data) if (data is float or data is int) else float(data.radius)
			var ch: float = cr * 2.0 if (data is float or data is int) else float(data.height)
			var up := xf.basis.y
			if up.normalized().y > 0.9:
				# Standing upright (a trunk, a post, a well): a round footprint.
				var c := xf.origin
				var k := up.length()
				if not _in_band(c.y - ch * 0.5 * k, c.y + ch * 0.5 * k, c.x, c.z):
					return
				var rr := cr * Vector2(xf.basis.x.x, xf.basis.x.z).length()
				_paint_disc(g, Vector2(c.x, c.z), rr + rad)
				return
			_paint_points(g, _box_points(xf, Vector3(cr, ch * 0.5, cr)), rad)
		PhysicsServer3D.SHAPE_BOX:
			_paint_points(g, _box_points(xf, data as Vector3), rad)
		PhysicsServer3D.SHAPE_CONVEX_POLYGON:
			var pts := PackedVector3Array()
			for p: Vector3 in data:
				pts.append(xf * p)
			_paint_points(g, pts, rad)
		PhysicsServer3D.SHAPE_CONCAVE_POLYGON:
			# A mesh (a cave mouth): its upright faces, one by one (the floor's are walked on).
			var faces: PackedVector3Array = data.faces
			for i in range(0, faces.size() - 2, 3):
				var a := xf * faces[i]
				var b := xf * faces[i + 1]
				var c := xf * faces[i + 2]
				if absf((b - a).cross(c - a).normalized().y) > 0.7:
					continue
				_paint_points(g, PackedVector3Array([a, b, c]), rad)


static func _box_points(xf: Transform3D, h: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				out.append(xf * Vector3(h.x * sx, h.y * sy, h.z * sz))
	return out


## Whether something from `lo` to `hi` (m, world) stands in the way at (x, z).
static func _in_band(lo: float, hi: float, x: float, z: float) -> bool:
	var ground := World.height_at(x, z)
	return hi > ground + LOW and lo < ground + HIGH


## The footprint of `pts` (their outline seen from above) widened by `rad`.
static func _paint_points(g: Dictionary, pts: PackedVector3Array, rad: float) -> void:
	var lo := INF
	var hi := -INF
	var flat := PackedVector2Array()
	var mid := Vector2.ZERO
	for p in pts:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
		flat.append(Vector2(p.x, p.z))
		mid += Vector2(p.x, p.z)
	mid /= pts.size()
	if not _in_band(lo, hi, mid.x, mid.y):
		return
	var hull := Geometry2D.convex_hull(flat)
	if hull.size() > 1:
		hull.remove_at(hull.size() - 1)   # (convex_hull repeats the first point)
	if hull.is_empty():
		return
	var bb := Rect2(hull[0], Vector2.ZERO)
	for p in hull:
		bb = bb.expand(p)
	bb = bb.grow(rad)
	var a: AStarGrid2D = g.astar
	var o: Vector2 = g.origin
	var n: int = g.n
	var x0 := maxi(0, floori((bb.position.x - o.x) / CELL))
	var x1 := mini(n - 1, floori((bb.end.x - o.x) / CELL))
	var z0 := maxi(0, floori((bb.position.y - o.y) / CELL))
	var z1 := mini(n - 1, floori((bb.end.y - o.y) / CELL))
	var r2 := rad * rad
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			if a.is_point_solid(Vector2i(cx, cz)):
				continue
			var c := Vector2(o.x + (cx + 0.5) * CELL, o.y + (cz + 0.5) * CELL)
			var hit := hull.size() >= 3 and Geometry2D.is_point_in_polygon(c, hull)
			if not hit:
				for i in hull.size():
					var e0 := hull[i]
					var e1 := hull[(i + 1) % hull.size()]
					if c.distance_squared_to(Geometry2D.get_closest_point_to_segment(c, e0, e1)) <= r2:
						hit = true
						break
			if hit:
				a.set_point_solid(Vector2i(cx, cz), true)


static func _paint_disc(g: Dictionary, c: Vector2, rr: float) -> void:
	var a: AStarGrid2D = g.astar
	var o: Vector2 = g.origin
	var n: int = g.n
	var x0 := maxi(0, floori((c.x - rr - o.x) / CELL))
	var x1 := mini(n - 1, floori((c.x + rr - o.x) / CELL))
	var z0 := maxi(0, floori((c.y - rr - o.y) / CELL))
	var z1 := mini(n - 1, floori((c.y + rr - o.y) / CELL))
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			if Vector2(o.x + (cx + 0.5) * CELL, o.y + (cz + 0.5) * CELL).distance_squared_to(c) <= rr * rr:
				a.set_point_solid(Vector2i(cx, cz), true)


static func _to_cell(g: Dictionary, p: Vector3) -> Vector2i:
	var o: Vector2 = g.origin
	return Vector2i(floori((p.x - o.x) / CELL), floori((p.z - o.y) / CELL))


static func _to_world(g: Dictionary, c: Vector2i) -> Vector3:
	var o: Vector2 = g.origin
	var x := o.x + (c.x + 0.5) * CELL
	var z := o.y + (c.y + 0.5) * CELL
	return Vector3(x, World.height_at(x, z), z)


static func _inside(g: Dictionary, c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < int(g.n) and c.y < int(g.n)


## A free cell at or near `c` (within 3): a body pressed to a wall stands in its widened footprint.
static func _free_near(g: Dictionary, c: Vector2i) -> Vector2i:
	var a: AStarGrid2D = g.astar
	if _inside(g, c) and not a.is_point_solid(c):
		return c
	for ring in range(1, 4):
		for dz in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				var q := c + Vector2i(dx, dz)
				if _inside(g, q) and not a.is_point_solid(q):
					return q
	return Vector2i(-1, -1)


## Whether the straight line between two cells crosses only free ones.
static func _line(g: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	var s: AStarGrid2D = g.astar
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in range(1, steps):
		var t := float(i) / steps
		var c := Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)))
		if s.is_point_solid(c):
			return false
	return true


## Whether the straight way from `a` to `b` is free for a body of radius `r` (true when unknown:
## no grid yet, or out of it).
static func line_free(a: Vector3, b: Vector3, r: float) -> bool:
	if World.dungeon:
		return true
	var g := _grid(a, r)
	if g.is_empty():
		return true
	var ca := _free_near(g, _to_cell(g, a))
	var cb := _to_cell(g, b)
	if ca.x < 0 or not _inside(g, cb):
		return true
	return _line(g, ca, cb)


## A way from `from` toward `goal` round the obstacles: {ok, found, pts}: the waypoints (the last
## the goal, or the nearest reachable point to it), smoothed to straight runs. `ok` false: not
## this frame (ask again).
static func find(from: Vector3, goal: Vector3, r: float) -> Dictionary:
	var none := {"ok": false, "found": false, "pts": PackedVector3Array()}
	if World.dungeon or not _budget():
		return none
	var g := _grid(from, r)
	if g.is_empty():
		return none
	_used += 1
	var a: AStarGrid2D = g.astar
	var n: int = g.n
	var s := _free_near(g, _to_cell(g, from))
	var e := _to_cell(g, goal)
	var clipped := not _inside(g, e)
	e = _free_near(g, Vector2i(clampi(e.x, 0, n - 1), clampi(e.y, 0, n - 1)))
	var out := PackedVector3Array()
	if s.x < 0 or e.x < 0:
		return {"ok": true, "found": false, "pts": out}
	var ids := a.get_id_path(s, e, true)
	if ids.size() < 2:
		return {"ok": true, "found": false, "pts": out}
	var found := ids[ids.size() - 1] == e and not clipped
	# Pressed against something (its own cell is in the widened footprint): out to the free cell
	# first. Straight for the next point it cut the corner of the crate it stood at, and stuck.
	if s != _to_cell(g, from):
		out.append(_to_world(g, s))
	# Smoothed: from each cell, on along the way while the straight line stays free.
	var i := 0
	while i < ids.size() - 1:
		var j := i + 1
		while j + 1 < ids.size() and _line(g, ids[i], ids[j + 1]):
			j += 1
		out.append(_to_world(g, ids[j]))
		i = j
	if found:
		out[out.size() - 1] = Vector3(goal.x, out[out.size() - 1].y, goal.z)
	return {"ok": true, "found": found, "pts": out}
