class_name Waterfront
extends RefCounted
## What stands by the water, built from simple shapes: bridges where roads cross rivers
## (Terrain._plan_bridges), a harbour town's pier with boats tied up at it (Terrain._plan_harbor).

const STONE_LANDS := ["mediterranean", "desert", "ancient"]
const WOOD := Color(0.66, 0.6, 0.53)        # (tints over the grey boards: old, sun-bleached)
const WOOD_DARK := Color(0.42, 0.36, 0.3)
const BARK := Color(0.9, 0.86, 0.8)         # (over the oak bark, already dark)
const STONE := Color(0.96, 0.9, 0.8)

static var _mats := {}
## Timber mapped along its grain (the bridges): set before _quad/_box, their faces get UVs with
## the texture's grain (planks.png: along u; bark: along v) along this; ZERO: no UVs (triplanar).
static var _grain := Vector3.ZERO
static var _grain_v := false
const GRAIN_TILE := Vector2(2.4, 3.7)       # (m a tile: along the grain, across it; planks ~22 cm)


static func _mat(kind: String) -> StandardMaterial3D:
	if not _mats.has(kind):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true            # (read as linear the wood came out pale beige)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.9
		if kind == "stone":
			# Coursed wall stone (tools/textures/stone.py): 9 courses of about 0.35 m.
			m.albedo_texture = load("res://assets/stone/masonry.png")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/stone/masonry_n.png")
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_triplanar_sharpness = 8.0
			m.uv1_scale = Vector3(0.32, 0.32, 0.32)
		elif kind == "wood":
			# Old weathered boards (generated, tools/pipeline/seamless.py), tinted by the vertex
			# colours; mapped on the mesh's own axes (a boat bobs: on the world's the grain swam).
			m.albedo_texture = load("res://assets/wood/planks.png")
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.42, 0.42, 0.42)
		elif kind == "planks_uv":
			m.albedo_texture = load("res://assets/wood/planks.png")       # (UVs along the grain: _grain)
		elif kind == "bark":
			m.albedo_texture = load("res://assets/wood/oak.png")          # (whole trunks: the piles)
		elif kind == "sail":
			m.roughness = 1.0
		_mats[kind] = m
	return _mats[kind]


## A quad a-b-c-d (in order round it), its normal facing `out` (cull is off: only the light's side).
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, out := Vector3.ZERO) -> void:
	var n := (b - a).cross(d - a).normalized()
	if out != Vector3.ZERO:
		if n.dot(out) < 0.0:
			n = -n
		else:
			# (wound to face `out`: seen from behind the engine turns the normal round, and a bridge's
			# deck came out dark; and its collision is one-sided)
			var swap := b
			b = d
			d = swap
	var g := Vector3.ZERO
	var t := Vector3.ZERO
	if _grain != Vector3.ZERO:
		g = _grain - n * _grain.dot(n)            # (the grain in the face's plane; end grain: across)
		if g.length() < 0.2:
			g = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT)
		g = g.normalized()
		t = n.cross(g)
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.set_normal(n)
		if g != Vector3.ZERO:
			var along: float = v.dot(g) / GRAIN_TILE.x
			var across: float = v.dot(t) / GRAIN_TILE.y
			st.set_uv(Vector2(across, along) if _grain_v else Vector2(along, across))
		st.add_vertex(v)


## A box from its centre, half sizes and axes (u along, v across, up).
static func _box(st: SurfaceTool, c: Vector3, u: Vector3, v: Vector3, w: Vector3, col: Color) -> void:
	for s: float in [-1.0, 1.0]:
		_quad(st, c + u * s - v - w, c + u * s + v - w, c + u * s + v + w, c + u * s - v + w, col, u * s)
		_quad(st, c + v * s - u - w, c + v * s + u - w, c + v * s + u + w, c + v * s - u + w, col, v * s)
		_quad(st, c + w * s - u - v, c + w * s + u - v, c + w * s + u + v, c + w * s - u + v, col, w * s)


## A log standing from `bottom` to `top` (a trunk cut to length), `sides` faces round, the bark's
## grain up it.
static func _log(st: SurfaceTool, bottom: Vector3, top: Vector3, r: float, col: Color, sides := 8) -> void:
	_grain = Vector3.UP
	_grain_v = true
	for k in sides:
		var a0 := TAU * k / sides
		var a1 := TAU * (k + 1) / sides
		var o0 := Vector3(cos(a0), 0, sin(a0)) * r
		var o1 := Vector3(cos(a1), 0, sin(a1)) * r
		_quad(st, bottom + o0, bottom + o1, top + o1, top + o0, col, (o0 + o1).normalized())
		_quad(st, top + o0, top + o1, top, top, col.lightened(0.15), Vector3.UP)        # (the sawn top, paler)
	_grain_v = false


static func _add(parent: Node3D, st: SurfaceTool, kind: String, collide: bool, name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat(kind)
	mi.name = name
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)
	return mi


## A bridge over a river (b: Terrain.bridges' entry) along its road from bank to bank (its
## path: it follows the road's bends), put together from pieces: a ramp up from each bank and,
## between them, as many spans as its length needs (stone ~7 m, timber ~5 m), so it fits any
## crossing. In the south and west stone: arches between piers standing in the river, the ramps
## solid down to the ground, parapets. Elsewhere timber: a plank deck on pairs of piles at every
## joint, cross-beams, rails on posts. Walkable (the hero; monsters wade the ford under it).
static func bridge(parent: Node3D, b: Dictionary, land: String) -> void:
	var stone := land in STONE_LANDS
	var terrain := parent as Terrain
	var path: PackedVector2Array = b.path
	var cum := PackedFloat32Array([0.0])
	for i in range(1, path.size()):
		cum.append(cum[i - 1] + path[i].distance_to(path[i - 1]))
	var total := cum[cum.size() - 1]
	var hw := float(b.width) * 0.5
	var h0 := float(b.h0) - 0.15
	var h1 := float(b.h1) - 0.15
	var top := float(b.top)
	var level := float(b.level)
	var thick := 0.9 if stone else 0.3
	# The pieces: ramps no steeper than ~1 in 4.5, the spans between them evenly.
	var r0 := clampf((top - h0) * 4.5, 3.0, total * 0.35)
	var r1 := clampf((top - h1) * 4.5, 3.0, total * 0.35)
	var mid := total - r0 - r1
	var nspan := maxi(1, roundi(mid / (7.0 if stone else 5.0)))
	var span := mid / nspan
	var joints: Array[float] = []
	for j in nspan + 1:
		joints.append(r0 + j * span)
	var deck := func(d: float) -> float:
		if d < r0:
			return lerpf(h0, top, smoothstep(0.0, 1.0, d / r0))
		if d > total - r1:
			return lerpf(top, h1, smoothstep(0.0, 1.0, (d - total + r1) / r1))
		return top
	var at := func(d: float) -> Array:                # [position (y 0), along, across]
		var i := 1
		while i < cum.size() - 1 and cum[i] < d:
			i += 1
		var seg := maxf(cum[i] - cum[i - 1], 0.001)
		var q := path[i - 1].lerp(path[i], clampf((d - cum[i - 1]) / seg, 0.0, 1.0))
		var t2 := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 2, 0)]).normalized()
		return [Vector3(q.x, 0, q.y), Vector3(t2.x, 0, t2.y), Vector3(-t2.y, 0, t2.x)]
	var under := func(d: float) -> float:
		var y: float = deck.call(d) - thick
		if not stone:
			return y
		var g := terrain.height_at((at.call(d)[0] as Vector3).x, (at.call(d)[0] as Vector3).z) if terrain else level
		if d <= r0 or d >= total - r1:
			return minf(y, g - 0.4)                   # the ramps solid down to the ground
		var t := fposmod(d - r0, span) / span         # the arch between two piers
		return minf(y, level + 0.5 + (top - thick - 0.25 - level - 0.5) * pow(sin(PI * t), 0.45))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := STONE if stone else WOOD
	var n := maxi(4, ceili(total / 0.8))
	for i in n:
		var da := total * i / n
		var db := total * (i + 1) / n
		var A: Array = at.call(da)
		var B: Array = at.call(db)
		var pa: Vector3 = A[0]
		var pb: Vector3 = B[0]
		var va: Vector3 = A[2]
		var vb: Vector3 = B[2]
		var ya: float = deck.call(da)
		var yb: float = deck.call(db)
		var ua: float = under.call(da)
		var ub: float = under.call(db)
		var up_a := Vector3(0, ya, 0)
		var up_b := Vector3(0, yb, 0)
		var plank := WOOD.lightened(0.1 * float(i % 3) / 2.0) if not stone else STONE.lightened(0.04)
		if not stone:
			_grain = va                            # (the deck's planks lie across it)
		_quad(st, pa - va * hw + up_a, pb - vb * hw + up_b, pb + vb * hw + up_b, pa + va * hw + up_a, plank, Vector3.UP)
		if not stone:
			_grain = pb - pa                       # (the stringers along its sides)
		for sg: float in [-1.0, 1.0]:
			_quad(st, pa + va * hw * sg + up_a, pb + vb * hw * sg + up_b, pb + vb * hw * sg + Vector3(0, ub, 0), pa + va * hw * sg + Vector3(0, ua, 0), col, va * sg)
		if not stone:
			_grain = va
		_quad(st, pa - va * hw + Vector3(0, ua, 0), pb - vb * hw + Vector3(0, ub, 0), pb + vb * hw + Vector3(0, ub, 0), pa + va * hw + Vector3(0, ua, 0), col.darkened(0.25), Vector3.DOWN)
		if not stone:
			_grain = pb - pa                       # (the rails along it)
		# Parapets (stone) or a top rail (timber), along each side.
		for sg: float in [-1.0, 1.0]:
			var ea := pa + va * (hw - 0.15) * sg
			var eb := pb + vb * (hw - 0.15) * sg
			var c := (ea + eb) * 0.5
			var half := (eb - ea) * 0.5 + Vector3(0, (yb - ya) * 0.5, 0)     # (up the ramps with the deck)
			if stone:
				_box(st, c + Vector3(0, (ya + yb) * 0.5 + 0.4, 0), half, va * 0.15, Vector3(0, 0.4, 0), STONE.darkened(0.08))
			else:
				_box(st, c + Vector3(0, (ya + yb) * 0.5 + 0.95, 0), half, va * 0.06, Vector3(0, 0.06, 0), WOOD_DARK)
	if not stone:
		# Rail posts every ~2 m; at every joint between pieces a pair of piles down into the bed
		# and a beam across under the deck.
		var logs := SurfaceTool.new()
		logs.begin(Mesh.PRIMITIVE_TRIANGLES)
		var posts := maxi(2, roundi(total / 2.0))
		_grain = Vector3.UP                        # (the posts: grain up them)
		for k in posts + 1:
			var d := total * k / posts
			var P: Array = at.call(d)
			var y: float = deck.call(d)
			for sg: float in [-1.0, 1.0]:
				_box(st, (P[0] as Vector3) + (P[2] as Vector3) * (hw - 0.15) * sg + Vector3(0, y + 0.5, 0), (P[1] as Vector3) * 0.07, (P[2] as Vector3) * 0.07, Vector3(0, 0.5, 0), WOOD_DARK)
		for d: float in joints:
			var P: Array = at.call(d)
			var p3: Vector3 = P[0]
			var y: float = deck.call(d)
			var g := terrain.height_at(p3.x, p3.z) if terrain else level - 1.0
			var bottom := minf(g, level) - 1.2
			for sg: float in [-1.0, 1.0]:
				# The piles: whole trunks, cut off under the beam.
				var foot := p3 + (P[2] as Vector3) * (hw - 0.25) * sg
				_log(logs, foot + Vector3(0, bottom, 0), foot + Vector3(0, y - 0.3, 0), 0.19, BARK)
			_grain = P[2]                          # (the cross-beam: grain across the bridge)
			_box(st, p3 + Vector3(0, y - 0.42, 0), (P[1] as Vector3) * 0.14, (P[2] as Vector3) * (hw + 0.1), Vector3(0, 0.12, 0), WOOD_DARK)
		_add(parent, logs, "bark", true, "BridgePiles")
	else:
		# The piers between the arches, from the riverbed up into the deck, cutwaters to the flow.
		for j in range(1, joints.size() - 1):
			var P: Array = at.call(joints[j])
			var p3: Vector3 = P[0]
			var g := terrain.height_at(p3.x, p3.z) if terrain else level - 1.0
			var bottom := minf(g, level) - 1.0
			var y: float = deck.call(joints[j]) - thick
			_box(st, p3 + Vector3(0, (y + bottom) * 0.5, 0), (P[1] as Vector3) * 0.6, (P[2] as Vector3) * (hw + 0.1), Vector3(0, (y - bottom) * 0.5, 0), STONE.darkened(0.05))
	_grain = Vector3.ZERO
	_add(parent, st, "stone" if stone else "planks_uv", true, "Bridge")


## A harbour town's pier (terrain.harbor): planks on posts from the beach out into the sea, a
## ramp up from the sand; bollards; boats tied up along it, one drawn up on the beach. Its wood
## mapped along the grain as a timber bridge's: the deck's planks across it, not along.
static func harbor(parent: Node3D, terrain: Terrain, rng: RandomNumberGenerator) -> void:
	var hb := terrain.harbor
	if hb.is_empty():
		return
	var dir: Vector2 = hb.dir
	var root: Vector2 = hb.root
	var tip: Vector2 = hb.tip
	var u := Vector3(dir.x, 0, dir.y)
	var v := Vector3(-dir.y, 0, dir.x)
	var deck_y := Terrain.SEA_LEVEL + 1.1
	var hw := 1.6
	var plen := root.distance_to(tip)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := int(plen / 1.0)
	for i in steps:
		var t0 := float(i) / steps
		var t1 := float(i + 1) / steps
		var p0 := root.lerp(tip, t0)
		var p1 := root.lerp(tip, t1)
		# (on the sand the planks' tops lie flush with it, where the ramp starts: no lip to
		# climb; a lip of 0.25 m had the hero jump onto the pier)
		var g0 := terrain.height_at(p0.x, p0.y) + (0.15 if t0 > 0.1 else lerpf(-0.08, 0.15, t0 / 0.1))
		var g1 := terrain.height_at(p1.x, p1.y) + (0.15 if t1 > 0.1 else lerpf(-0.08, 0.15, t1 / 0.1))
		var y0 := maxf(deck_y, g0) if t0 > 0.1 else maxf(g0, lerpf(g0, deck_y, t0 / 0.1))
		var y1 := maxf(deck_y, g1) if t1 > 0.1 else maxf(g1, lerpf(g1, deck_y, t1 / 0.1))
		var a := Vector3(p0.x, y0, p0.y)
		var c := Vector3(p1.x, y1, p1.y)
		var plank := WOOD.lightened(0.1 * (i % 3) - 0.05)
		_grain = v                                 # (its planks lie across it, as a timber bridge's)
		_box(st, (a + c) * 0.5, (c - a) * 0.5, v * hw, Vector3(0, 0.1, 0), plank)
		_grain = Vector3.UP                        # (posts and bollards: grain up them)
		if i % 4 == 2 and t0 > 0.1:
			for s: float in [-1.0, 1.0]:
				var floor_y := terrain.height_at(p0.x, p0.y) - 0.5
				var post := a + v * (hw - 0.15) * s
				_box(st, Vector3(post.x, (y0 + floor_y) * 0.5 + 0.2, post.z), u * 0.15, v * 0.15, Vector3(0, (y0 - floor_y) * 0.5 + 0.2, 0), WOOD_DARK)
		if i % 10 == 6 and t0 > 0.2:
			for s: float in [-1.0, 1.0]:
				_box(st, a + v * (hw - 0.25) * s + Vector3(0, 0.35, 0), u * 0.14, v * 0.14, Vector3(0, 0.25, 0), WOOD_DARK.darkened(0.3))
	_grain = Vector3.ZERO
	_add(parent, st, "planks_uv", true, "Pier")
	# The boats: tied up on both sides, one with a sail at the end, one on the sand.
	var paints := [Color(0.16, 0.36, 0.66), Color(0.7, 0.2, 0.16), Color(0.2, 0.5, 0.36), Color(0.85, 0.72, 0.25)]
	var spots := [[0.45, 1.0, false], [0.62, -1.0, false], [0.8, 1.0, false], [0.97, -1.0, true]]
	for sp: Array in spots:
		var p := root.lerp(tip, float(sp[0]))
		var side := float(sp[1])
		var big: bool = sp[2]
		var at := Vector3(p.x, Terrain.SEA_LEVEL + (0.42 if big else 0.3), p.y) + v * side * (hw + (2.2 if big else 1.4))     # (afloat: half the hull out)
		var boat := Bob.new()
		boat.add_child(_boat(paints[rng.randi() % paints.size()], big))
		boat.position = at
		boat.rotation.y = atan2(u.x, u.z) + rng.randf_range(-0.12, 0.12) + (0.5 * side if big else 0.0)    # (the sailer swung on its line: its sail seen from the shore)
		boat.phase = rng.randf() * TAU
		parent.add_child(boat)
	# A rowboat drawn up on the beach beside the pier, tipped a little.
	var bp := root - dir * 3.0 + Vector2(v.x, v.z) * 6.0
	var beached := _boat(paints[rng.randi() % paints.size()], false)
	var top := terrain.height_at(bp.x, bp.y)
	for k in 8:                      # (on the highest sand under it: none pokes into the hull)
		var o := Vector2.from_angle(k * TAU / 8.0) * 1.8
		top = maxf(top, terrain.height_at(bp.x + o.x, bp.y + o.y))
	beached.position = Vector3(bp.x, top + 0.3, bp.y)
	beached.rotation = Vector3(0, atan2(u.x, u.z) + 0.6, 0.12)
	parent.add_child(beached)


## A boat (its keel along +z): a rowboat (4 m, two thwarts) or a fishing boat with a mast and a
## lateen sail (7 m). Painted along the top strake, tarred wood below.
static func _boat(paint: Color, sail: bool) -> Node3D:
	var root := Node3D.new()
	var length := 7.0 if sail else 4.2
	var beam := 2.2 if sail else 1.5
	var depth := 0.9 if sail else 0.6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ns := 14
	var nr := 8
	var ring := func(i: int) -> Array:
		var x := -0.5 + float(i) / ns
		var w := beam * 0.5 * pow(maxf(0.0, 1.0 - pow(x * 2.0, 2.0)), 0.55)
		var sheer := 0.25 * pow(x * 2.0, 2.0)
		var out: Array = []
		for k in nr + 1:
			var th := PI * float(k) / nr
			out.append(Vector3(w * cos(th), sheer + 0.2 - depth * sin(th) * (0.4 + 0.6 * (1.0 - absf(x * 2.0))), x * length))
		return out
	var prev: Array = ring.call(0)
	for i in range(1, ns + 1):
		var cur: Array = ring.call(i)
		for k in nr:
			var band := k == 0 or k == nr - 1
			var col := paint if band else (Color(0.9, 0.88, 0.82) if sail else WOOD.darkened(0.2))
			var c0: Vector3 = prev[k]
			var c1: Vector3 = prev[k + 1]
			var out := Vector3((c0.x + c1.x) * 0.5, minf(0.0, (c0.y + c1.y) * 0.5), 0).normalized()
			_quad(st, prev[k], cur[k], cur[k + 1], prev[k + 1], col, out)
		prev = cur
	# Floorboards across the hull, above the waterline (open, the sea or the beach's sand
	# showed inside it): at each ring the hull's width at that height.
	var fy := -0.25 if sail else -0.15
	var floor_w := func(i: int) -> float:
		var x := -0.5 + float(i) / ns
		var w := beam * 0.5 * pow(maxf(0.0, 1.0 - pow(x * 2.0, 2.0)), 0.55)
		var g := depth * (0.4 + 0.6 * (1.0 - absf(x * 2.0)))
		var sn := (0.25 * pow(x * 2.0, 2.0) + 0.2 - fy) / maxf(g, 0.001)
		return w * sqrt(1.0 - sn * sn) * 0.97 if sn < 1.0 else 0.0
	for i in ns:
		var za := (-0.5 + float(i) / ns) * length
		var zb := (-0.5 + float(i + 1) / ns) * length
		var wa: float = floor_w.call(i)
		var wb: float = floor_w.call(i + 1)
		if wa + wb > 0.0:
			_quad(st, Vector3(-wa, fy, za), Vector3(wa, fy, za), Vector3(wb, fy, zb), Vector3(-wb, fy, zb), WOOD.darkened(0.35), Vector3.UP)
	# Thwarts.
	for z: float in ([-0.8, 0.6] if not sail else [-1.6, 0.0, 1.8]):
		_box(st, Vector3(0, 0.05, z), Vector3(beam * 0.4, 0, 0), Vector3(0, 0.04, 0), Vector3(0, 0, 0.16), WOOD)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat("wood")
	root.add_child(mi)
	if sail:
		var ms := SurfaceTool.new()
		ms.begin(Mesh.PRIMITIVE_TRIANGLES)
		_box(ms, Vector3(0, 3.2, 0.9), Vector3(0.07, 0, 0), Vector3(0, 3.2, 0), Vector3(0, 0, 0.07), WOOD_DARK)
		# The yard, slanting, and the triangular sail under it.
		var y0 := Vector3(0, 1.6, 3.0)
		var y1 := Vector3(0, 6.6, -2.2)
		_box(ms, (y0 + y1) * 0.5, Vector3(0.05, 0, 0), (y1 - y0) * 0.5, Vector3(0.05, 0, 0).cross((y1 - y0).normalized()), WOOD_DARK)
		var foot := Vector3(0.15, 0.9, -1.8)
		var col := Color(0.93, 0.89, 0.78)
		for v in [y0 + Vector3(0.08, 0, 0), y1 + Vector3(0.08, 0, 0), foot]:
			ms.set_color(col)
			ms.set_normal(Vector3.RIGHT)
			ms.add_vertex(v)
		var mm := MeshInstance3D.new()
		mm.mesh = ms.commit()
		mm.material_override = _mat("sail")
		root.add_child(mm)
	return root


## A boat riding the swell: a slow rise and fall and a little roll.
class Bob extends Node3D:
	var phase := 0.0
	var _base := Vector3.INF

	func _process(_dt: float) -> void:
		if _base == Vector3.INF:
			_base = position
		var t := Time.get_ticks_msec() / 1000.0 + phase
		position.y = _base.y + sin(t * 0.9) * 0.08
		rotation.z = sin(t * 0.7) * 0.04
		rotation.x = sin(t * 0.55 + 1.0) * 0.025
