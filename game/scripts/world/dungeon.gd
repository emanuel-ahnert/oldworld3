class_name Dungeon
extends Node3D
## A dungeon's inside (design/dungeons.md): built when the hero walks into its entrance
## (DungeonEntrance), far below it, and freed when he walks out again. While he is inside, the
## open world is paused and hidden (World.dungeon is set: see World.height_at, ZoneManager).
##
## The Goblin Lair: an entry tunnel from the daylight to a cave with a campfire, from where 2-4
## tunnels wind to boss chambers, each with its boss and a chest locked until he dies; about
## 100 m in all. Earth and rock, lit by torches; goblins in groups of 1-2 (rarely 3), all of
## champion strength, two levels above the zone.

const DEPTH := -800.0          ## m below the entrance
const CELL := 0.6              ## m: the grid the distance field is sampled on
const WALL_H := 3.6            ## m: where the walls end and the vault begins
const LEAN := 0.9              ## m the walls lean in at the top
const ROWS := 8                ## wall rows from the floor to the top
const TUNNEL_R := 2.4          ## m: half a tunnel's width
const ENTRY_R := 2.2           ## m: half the mouth's width (the daylight arch and the gate fit it)
const ENTRY_WIDE_R := 3.6      ## half the entry tunnel's width past the mouth: room to back off and kite
const HUB_R := 7.0
const BOSS_R := 6.2
const ENTRY := 18.0            ## m from the daylight to the cave (was 14: more safe room)
const SPAWN := Vector3(0, 0.1, -2.5)
const EXIT_Z := 1.3            ## local z past which (toward the daylight) the hero leaves

const KINDS := {
	"goblin_lair": {
		"name": "Goblin Lair", "type": "grassland",
		"mobs": {"goblin": 0.55, "goblin_brute": 0.25, "goblin_hexer": 0.2},
		"bosses": ["goblin_brute", "goblin"],
		"boss_names": ["Grubnak", "Skarza", "Murkmaw", "Gnashtooth", "Snaggle", "Rikkit", "Bograt", "Vilegut", "Nargh", "Sputz"],
		"boss_titles": ["the Fat", "Bonechewer", "the Sly", "Skullsplitter", "the Rat King", "Mudfang", "One-Eye", "the Greedy"],
		"front": 8.0,            # m in front of the entrance where the hero comes out
	},
	# The Unholy lands' (design/dungeons.md): under the mausoleum of a big graveyard, a built
	# crypt: straight corridors of cut stone, flagstones, cold green flames; the walking dead,
	# vampires and in every tomb chamber a vampire lord.
	"mausoleum": {
		"name": "Mausoleum", "type": "unholy",
		"mobs": {"zombie": 0.4, "ghoul": 0.35, "vampire": 0.25},
		"bosses": ["vampire_lord"],
		"boss_names": ["Varek", "Morvane", "Vladislav", "Casimir", "Lucan", "Corvin", "Draven", "Malachai", "Lothar", "Ambrose"],
		"boss_titles": ["the Pale", "the Bloodless", "of the Night", "the Undying", "Nightborn", "the Hungering", "Crimsonhand", "the Elder"],
		"straight": true, "stone": true,
		"flame": [Color(0.75, 1.0, 0.55), Color(0.15, 0.6, 0.25)], "light": Color(0.74, 0.92, 0.76),
		"ambient": Color(0.42, 0.48, 0.58), "fog": Color(0.015, 0.025, 0.03),
		"front": Graveyard.DOOR_Z + 4.0,
	},
}
const MODIFIERS := ["Burning", "Swift", "Shielded", "Thorned", "Winged"]

static var _busy := false
static var _mats := {}

var kind := "goblin_lair"
var zone: Zone
var index := 0                 ## which of the zone's dungeons
var round := 0                 ## the lair quest's round (Quests.lairs): its layout, dead bosses, chests
var plan: Dictionary
var level := 1                 ## the monsters' lowest level
var enemies: Array[Enemy] = []
var bosses: Array = []         ## Enemy or null (killed this round), by boss index
var chests: Array[Chest] = []
var torches: Array[Node3D] = []
var outside := Vector3.ZERO    ## where the hero stands outside when he leaves (world)
var outside_yaw := 0.0
var _outdoor_enemies: Array[Enemy] = []
var _env: Environment
var _prims := PackedFloat32Array()    ## [ax, az, bx, bz, ra, rb] per tunnel segment / cave (a == b)
var _noise: FastNoiseLite
var _bumps: FastNoiseLite
var _leaving := false
var _stone := false              ## a built crypt (cut stone, flagstones) instead of a dug cave
var _lean := LEAN
var _wall_noise := 0.5
var _bump_amp := 0.55
var _exit_hint := 0.0


## The zone's dungeons: for each kind its zone type has (info.dungeons), a spot 150-350 m from
## the settlement on open, flat ground, clear of roads, lakes, shrines, pyramids and graveyards.
## Zone-local; computed with the terrain (before the vegetation, which leaves a clearing).
static func spots(terrain: Terrain, info: Dictionary, seed: int, avoid: Array[Vector3]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 170
	for k: String in info.get("dungeons", []):
		# The Mausoleum's big graveyard (40 m) further out, on more open ground.
		var big := k == "mausoleum"
		for tries in 1500:
			var a := rng.randf() * TAU
			var d := rng.randf_range(230.0, 380.0) if big else rng.randf_range(150.0, 350.0)
			var x := sin(a) * d
			var z := cos(a) * d
			if terrain.road_distance(x, z) < (36.0 if big else 25.0) or terrain.lake_distance(x, z) < (34.0 if big else 20.0):
				continue
			if terrain.normal_at(x, z).y < 0.93 or not terrain.open_ground(x, z, 24.0 if big else 14.0):
				continue
			if avoid.any(func(q): return Vector2(q.x - x, q.z - z).length() < (85.0 if big else 70.0)):
				continue
			if Settlement.shrine_spots(terrain).any(func(s): return Vector2(s.x - x, s.z - z).length() < 40.0):
				continue
			if out.any(func(o): return Vector2(o.pos.x - x, o.pos.z - z).length() < 120.0):
				continue
			out.append({"kind": k, "pos": Vector3(x, terrain.height_at(x, z), z), "yaw": atan2(-x, -z)})
			break
	return out


## (The zone's own seed: from the world's seed and its cell; the cell alone gave every world the
## same lairs.)
static func seed_of(z: Zone, i: int, p_round: int) -> int:
	return hash([z._seed, i, p_round, 911])


## The layout, from the seed: tunnels as polylines with a radius per point (the entry first),
## caves as circles (the hub first, then the boss chambers in tunnel order).
static func plan_of(seed: int, p_kind := "goblin_lair") -> Dictionary:
	var straight := bool(KINDS.get(p_kind, {}).get("straight", false))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var r := rng.randf()
	var n := 2 if r < 0.35 else (3 if r < 0.8 else 4)
	for attempt in 80:
		var p := _try_plan(rng, n if attempt < 60 else 2, false, straight)
		if not p.is_empty():
			return p
	return _try_plan(rng, 2, true, straight)


static func _dir(h: float) -> Vector2:
	return Vector2(sin(h), -cos(h))        # h = 0: -Z (into the lair)


## straight: a built crypt's corridors (the Mausoleum): little turning, one width.
static func _try_plan(rng: RandomNumberGenerator, n: int, force := false, straight := false) -> Dictionary:
	var entry: Array[Vector2] = [Vector2(0, 2.0)]
	var h := 0.0
	var done := 0.0
	while done < ENTRY - 0.1:
		var step := minf(4.5, ENTRY - done)
		h = clampf(h + rng.randf_range(-0.2, 0.2), -0.35, 0.35)
		entry.append(entry.back() + _dir(h) * step)
		done += step
	var hub: Vector2 = entry.back() + _dir(h) * (HUB_R * 0.75)
	# Narrow at the mouth, widening over the first stretch: no monsters are placed in the entry,
	# a wide one gives the hero room to pull them back and kite.
	var er: Array = []
	for i in entry.size():
		er.append(ENTRY_R if i == 0 else ENTRY_WIDE_R)
	var tunnels: Array = [{"pts": entry, "r": er}]
	var caves: Array = [{"c": hub, "r": HUB_R}]
	var budget := rng.randf_range(95.0, 108.0) - 14.0 - 2.0 * HUB_R     # (the side tunnels as long as before the entry grew from 14 m)
	var half_fan: float = [0.0, 0.0, 50.0, 80.0, 105.0][n]
	var dense: Array = []          # every tunnel's points 1 m apart (for the overlap test)
	dense.append(_densify(entry))
	for i in n:
		var base := h + deg_to_rad(lerpf(-half_fan, half_fan, float(i) / maxf(1.0, n - 1.0))) + rng.randf_range(-0.15, 0.15)
		var length := maxf(10.0, budget / n * rng.randf_range(0.85, 1.15) - BOSS_R)
		var pts: Array[Vector2] = [hub + _dir(base) * (HUB_R - 1.2)]
		var rads: Array = [TUNNEL_R]
		var hd := base
		var walked := 0.0
		while walked < length - 0.1:
			var step := minf(rng.randf_range(4.5, 6.5), length - walked)
			var bend := 0.12 if straight else 0.45
			hd = lerp_angle(hd + rng.randf_range(-bend, bend), base, 0.3)
			pts.append(pts.back() + _dir(hd) * step)
			rads.append(TUNNEL_R * (0.95 if straight else rng.randf_range(0.85, 1.2)))
			walked += step
		var boss: Vector2 = pts.back() + _dir(hd) * (BOSS_R - 1.2)
		if not force:
			var mine := _densify(pts)
			for other in dense:
				for q: Vector2 in other:
					for m: Vector2 in mine.slice(3):
						if m.distance_to(q) < 2.0 * TUNNEL_R + 2.5:
							return {}
					if boss.distance_to(q) < BOSS_R + TUNNEL_R + 2.5:
						return {}
			for c in caves:
				if boss.distance_to(c.c) < BOSS_R + float(c.r) + 3.0:
					return {}
				if c != caves[0]:
					for m: Vector2 in mine:
						if m.distance_to(c.c) < float(c.r) + TUNNEL_R + 2.5:
							return {}
			for m: Vector2 in mine.slice(4):
				if m.distance_to(hub) < HUB_R + TUNNEL_R:
					return {}      # curling back into the hub
			dense.append(mine)
		tunnels.append({"pts": pts, "r": rads})
		caves.append({"c": boss, "r": BOSS_R, "dir": _dir(hd)})
	return {"tunnels": tunnels, "caves": caves, "bosses": caves.slice(1)}


static func _densify(pts: Array) -> Array:
	var out: Array = []
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var k := maxi(1, ceili(a.distance_to(b)))
		for j in k:
			out.append(a.lerp(b, float(j) / k))
	out.append(pts.back())
	return out


func setup(p_zone: Zone, p_index: int) -> void:
	zone = p_zone
	index = p_index
	var spot: Dictionary = zone.dungeons[index]
	kind = String(spot.kind)
	round = World.player.quests.lair_round(Quests.key_of(zone.cell)) if World.player else 0
	plan = plan_of(seed_of(zone, index, round), kind)
	var k: Dictionary = KINDS.get(kind, KINDS.goblin_lair)
	_stone = bool(k.get("stone", false))
	_lean = 0.35 if _stone else LEAN
	_wall_noise = 0.16 if _stone else 0.5
	_bump_amp = 0.1 if _stone else 0.55
	level = 5 * zone.difficulty
	var basis := Basis(Vector3.UP, float(spot.yaw))
	var front: Vector3 = zone.position + Vector3(spot.pos) + basis * Vector3(0, 0, float(KINDS.get(kind, KINDS.goblin_lair).front))
	outside = Vector3(front.x, World.height_at(front.x, front.z) + 0.3, front.z)
	outside_yaw = float(spot.yaw) + PI     # facing away from the entrance (units face -Z)
	name = "Dungeon"


## The name shown on entering and in the quest.
static func title(p_kind: String) -> String:
	return String(KINDS.get(p_kind, KINDS.goblin_lair).name)


# --- building -----------------------------------------------------------------------------

func build() -> void:
	var t0 := Time.get_ticks_msec()
	_noise = FastNoiseLite.new()
	_noise.seed = seed_of(zone, index, round) + 1
	_noise.frequency = 0.22
	_noise.fractal_octaves = 2
	_bumps = FastNoiseLite.new()
	_bumps.seed = seed_of(zone, index, round) + 2
	_bumps.frequency = 0.45
	_bumps.fractal_octaves = 3
	for t in plan.tunnels:
		for i in t.pts.size() - 1:
			_prims.append_array([t.pts[i].x, t.pts[i].y, t.pts[i + 1].x, t.pts[i + 1].y, float(t.r[i]), float(t.r[i + 1])])
	for c in plan.caves:
		_prims.append_array([c.c.x, c.c.y, c.c.x, c.c.y, float(c.r), float(c.r)])
	_build_rock()
	_build_light()
	_build_props()
	_build_monsters()
	if OS.get_cmdline_user_args().has("--dungeon"):
		var floating := 0
		for t in torches:
			if t is OmniLight3D:
				continue                      # (the campfire's light)
			if sdf(Vector2(t.position.x, t.position.z)) < -1.3:
				floating += 1
		print("TORCHES %d, %d away from the walls" % [torches.size(), floating])      # test
	print("DUNGEON %s round %d: %d tunnels, %d monsters, %d torches, built in %d ms" % [kind, round, plan.bosses.size(), enemies.size(), torches.size(), Time.get_ticks_msec() - t0])


## The open space's distance field (negative inside): a smooth union of the tunnels' capsules
## and the caves' circles, with noise on the walls.
func sdf(q: Vector2) -> float:
	var d := 1e9
	var k := 1.6
	var i := 0
	while i < _prims.size():
		var ax := _prims[i]
		var az := _prims[i + 1]
		var bx := _prims[i + 2]
		var bz := _prims[i + 3]
		var px := q.x - ax
		var pz := q.y - az
		var ex := bx - ax
		var ez := bz - az
		var ll := ex * ex + ez * ez
		var h := clampf((px * ex + pz * ez) / ll, 0.0, 1.0) if ll > 1e-6 else 0.0
		var dx := px - ex * h
		var dz := pz - ez * h
		var r := lerpf(_prims[i + 4], _prims[i + 5], h)
		var di := sqrt(dx * dx + dz * dz) - r
		# Smooth minimum (polynomial): the tunnels open into the caves without a sharp edge.
		var m := maxf(k - absf(d - di), 0.0) / k
		d = minf(d, di) - m * m * k * 0.25
		i += 6
	return d + _noise.get_noise_2d(q.x, q.y) * _wall_noise


## Whether the straight way between two world points runs through the open (no rock between).
func open_between(a: Vector3, b: Vector3) -> bool:
	var la := to_local(a)
	var lb := to_local(b)
	var steps := maxi(2, ceili(Vector2(lb.x - la.x, lb.z - la.z).length() / 0.7))
	for k in range(1, steps):
		var q := la.lerp(lb, float(k) / steps)
		if sdf(Vector2(q.x, q.z)) > 0.0:
			return false
	return true


func _grad(q: Vector2) -> Vector2:
	var e := 0.3
	var g := Vector2(sdf(q + Vector2(e, 0)) - sdf(q - Vector2(e, 0)), sdf(q + Vector2(0, e)) - sdf(q - Vector2(0, e)))
	return g.normalized() if g.length() > 1e-5 else Vector2(1, 0)


## A point of the wall over contour point p at height y: leaning in toward the vault, lumpy in
## between (nothing at the floor and the top, where it meets the floor and the vault).
func _wall_point(p: Vector2, g: Vector2, y: float) -> Vector3:
	var t := clampf(y / WALL_H, 0.0, 1.0)
	var bump := _bumps.get_noise_3d(p.x, y * 0.8, p.y) * _bump_amp * sin(PI * t)
	var q := p + g * (-_lean * t * t + bump)
	return Vector3(q.x, y, q.y)


func _floor_y(q: Vector2, d: float) -> float:
	return _bumps.get_noise_2d(q.x * 0.7, q.y * 0.7) * 0.07 + 0.3 * smoothstep(-0.9, 0.2, d)


## The vault: a round arch over the tunnels (flat at its top, so no ridge along the middle) and
## a higher dome over the caves, lumpy.
func _ceil_y(q: Vector2, d: float) -> float:
	var x := maxf(0.0, -d - _lean)
	var a := minf(x / 1.7, 1.0)
	var arch := 1.3 * (1.0 - (1.0 - a) * (1.0 - a))
	var dome := 2.2 * smoothstep(1.7, 6.0, x)
	return WALL_H + arch + dome + _bumps.get_noise_2d(q.x * 1.3 + 40.0, q.y * 1.3) * 0.4 * smoothstep(0.0, 1.0, x)


## Floor, walls and vault as meshes (dirt floor, rock walls) with trimesh colliders for the
## walls and the vault (they stop the hero, the monsters and the camera); the floor is a plane.
func _build_rock() -> void:
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	var i := 0
	while i < _prims.size():
		var r := maxf(_prims[i + 4], _prims[i + 5]) + 2.0
		for j in [0, 2]:
			lo = Vector2(minf(lo.x, _prims[i + j] - r), minf(lo.y, _prims[i + j + 1] - r))
			hi = Vector2(maxf(hi.x, _prims[i + j] + r), maxf(hi.y, _prims[i + j + 1] + r))
		i += 6
	var nx := ceili((hi.x - lo.x) / CELL) + 1
	var nz := ceili((hi.y - lo.y) / CELL) + 1
	var d := PackedFloat32Array()
	d.resize(nx * nz)
	for z in nz:
		for x in nx:
			d[z * nx + x] = sdf(lo + Vector2(x, z) * CELL)
	var pt := func(x: int, z: int) -> Vector2: return lo + Vector2(x, z) * CELL
	# Floor and vault: height fields over the cells at the open space (and a little past the
	# walls, under and above them).
	var fl := SurfaceTool.new()
	fl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ce := SurfaceTool.new()
	ce.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in nz - 1:
		for x in nx - 1:
			var c := [z * nx + x, z * nx + x + 1, (z + 1) * nx + x + 1, (z + 1) * nx + x]
			# (Well past the walls: a small pillar of rock left by the noise had no vault over it,
			# and the camera rose through the hole.)
			if minf(minf(d[c[0]], d[c[1]]), minf(d[c[2]], d[c[3]])) > 3.0:
				continue
			var g := [Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x + 1, z + 1), Vector2i(x, z + 1)]
			var fv: Array[Vector3] = []
			var cv: Array[Vector3] = []
			for k in 4:
				var q: Vector2 = pt.call(g[k].x, g[k].y)
				fv.append(Vector3(q.x, _floor_y(q, d[c[k]]), q.y))
				cv.append(Vector3(q.x, _ceil_y(q, d[c[k]]), q.y))
			_quad(fl, fv, Vector3.UP)
			_quad(ce, cv, Vector3.DOWN)
	# Walls: the field's zero contour (marching squares), each piece raised into a strip of rows.
	var wl := SurfaceTool.new()
	wl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := {}
	var col := func(a: int, b: int) -> PackedVector3Array:
		# The wall column on the grid edge between points a and b (shared by both cells).
		var key := mini(a, b) * 4194304 + maxi(a, b)
		if columns.has(key):
			return columns[key]
		var ia := mini(a, b)
		var ib := maxi(a, b)
		var qa: Vector2 = pt.call(ia % nx, ia / nx)
		var qb: Vector2 = pt.call(ib % nx, ib / nx)
		var f := clampf(d[ia] / (d[ia] - d[ib]), 0.0, 1.0) if absf(d[ia] - d[ib]) > 1e-6 else 0.5
		var p := qa.lerp(qb, f)
		var gr := _grad(p)
		var out := PackedVector3Array()
		for row in ROWS + 1:
			var y := -0.3 + (WALL_H + 0.65) * float(row) / ROWS
			out.append(_wall_point(p, gr, y))
		columns[key] = out
		return out
	for z in nz - 1:
		for x in nx - 1:
			var c := [z * nx + x, z * nx + x + 1, (z + 1) * nx + x + 1, (z + 1) * nx + x]
			var code := 0
			for k in 4:
				if d[c[k]] < 0.0:
					code |= 1 << k
			if code == 0 or code == 15:
				continue
			# The cell's crossed edges (corner pairs), paired into contour pieces.
			var edges := []
			for k in 4:
				var a: int = c[k]
				var b: int = c[(k + 1) % 4]
				if (d[a] < 0.0) != (d[b] < 0.0):
					edges.append([a, b])
			if edges.size() == 4:
				# A saddle: by the cell's middle, either corners 1 and 3 are cut off (edges 0-1,
				# 2-3) or corners 0 and 2 (edges 3-0, 1-2).
				var mid := (d[c[0]] + d[c[1]] + d[c[2]] + d[c[3]]) * 0.25
				if (mid < 0.0) != (d[c[0]] < 0.0):
					edges = [edges[3], edges[0], edges[1], edges[2]]
			for e in range(0, edges.size(), 2):
				var ca: PackedVector3Array = col.call(edges[e][0], edges[e][1])
				var cb: PackedVector3Array = col.call(edges[e + 1][0], edges[e + 1][1])
				var mid2 := (Vector2(ca[0].x, ca[0].z) + Vector2(cb[0].x, cb[0].z)) * 0.5
				var inward := -_grad(mid2)
				for row in ROWS:
					_quad(wl, [ca[row], cb[row], cb[row + 1], ca[row + 1]], Vector3(inward.x, 0, inward.y))
	var floor_mesh := _finish(fl, "floor")
	var wall_mesh := _finish(wl, "wall")
	var ceil_mesh := _finish(ce, "ceiling")
	for m: ArrayMesh in [floor_mesh, wall_mesh, ceil_mesh]:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	for m: ArrayMesh in [wall_mesh, ceil_mesh]:
		var cs := CollisionShape3D.new()
		var shape := m.create_trimesh_shape()
		shape.backface_collision = true
		cs.shape = shape
		body.add_child(cs)
	var ground := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(hi.x - lo.x + 10.0, 1.0, hi.y - lo.y + 10.0)
	ground.shape = box
	ground.position = Vector3((lo.x + hi.x) * 0.5, -0.5, (lo.y + hi.y) * 0.5)
	body.add_child(ground)
	add_child(body)


## A quad as two triangles, wound so that its front faces `facing` (Godot: clockwise in front).
static func _quad(st: SurfaceTool, v: Array, facing: Vector3) -> void:
	for tri in [[v[0], v[1], v[2]], [v[0], v[2], v[3]]]:
		var a: Vector3 = tri[0]
		var b: Vector3 = tri[1]
		var c: Vector3 = tri[2]
		if (c - a).cross(b - a).dot(facing) < 0.0:
			var tmp := b
			b = c
			c = tmp
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)


func _finish(st: SurfaceTool, part: String) -> ArrayMesh:
	st.index()
	st.generate_normals()
	st.set_material(_material(part, _stone))
	return st.commit()


static func _material(part: String, stone := false) -> ShaderMaterial:
	var key := part + ("_stone" if stone else "")
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cave.gdshader")
	m.set_shader_parameter("rock_tex", load("res://assets/terrain/cliff.png"))
	m.set_shader_parameter("dirt_tex", load("res://assets/terrain/dirt.png"))
	m.set_shader_parameter("part", {"floor": 0, "wall": 1, "ceiling": 2}[part])
	m.set_shader_parameter("crypt", stone)
	_mats[key] = m
	return m


## Light: torches along the walls (alternating sides every ~8 m, round the caves), the
## daylight at the start, and the camera's own environment (dark, warm, a little haze).
func _build_light() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.0, 0.0, 0.0)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var kd: Dictionary = KINDS.get(kind, KINDS.goblin_lair)
	_env.ambient_light_color = kd.get("ambient", Color(0.5, 0.42, 0.36))
	_env.ambient_light_energy = 0.1
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_light_color = kd.get("fog", Color(0.03, 0.022, 0.016))
	_env.fog_density = 0.045
	_env.fog_sky_affect = 0.0
	_env.glow_enabled = true
	_env.glow_intensity = 0.5
	_env.glow_bloom = 0.05
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 0.95
	_env.adjustment_contrast = 1.08
	var side := 1.0
	for ti in plan.tunnels.size():
		var pts: Array = _densify(plan.tunnels[ti].pts)
		var gap := 7.0 if ti == 0 else 8.0
		var at := 4.0 if ti == 0 else 6.0       # (3 m in was still in the cave: a torch hung in the air)
		while at < pts.size() - 2:
			var q: Vector2 = pts[int(at)]
			var ahead: Vector2 = pts[mini(int(at) + 1, pts.size() - 1)] - q
			_wall_torch(q, Vector2(-ahead.y, ahead.x).normalized() * side)
			side = -side
			at += gap
	for ci in plan.caves.size():
		var c: Dictionary = plan.caves[ci]
		var n := 4 if ci == 0 else 3
		for k in n:
			var a := TAU * (k + 0.5) / n + (0.3 if ci == 0 else 0.0)
			_wall_torch(c.c, Vector2(cos(a), sin(a)), float(c.r) + 2.0)
	# The daylight at the start, where the hero came in (and leaves): an arched opening glowing
	# with the sky and the sunlit land outside (a soft white blob looked like fog), beams of
	# light falling in through it, the rock round it lit.
	var day := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(4.6, 4.0)
	day.mesh = q
	var dm := ShaderMaterial.new()
	dm.shader = load("res://shaders/daylight.gdshader")
	day.material_override = dm
	day.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	day.position = Vector3(0, 1.9, 2.75)
	day.rotation.y = PI                  # facing -Z, into the lair
	add_child(day)
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/light_beam.gdshader")
	for b in [[-0.9, -0.6, 1.0], [0.3, 0.4, 1.3], [1.1, 1.3, 0.8]]:
		var top := Vector3(float(b[0]), 3.0, 2.5)
		var end := Vector3(float(b[1]), 0.05, -3.2)
		var y := (top - end).normalized()
		var x1 := (Vector3.RIGHT - y * y.dot(Vector3.RIGHT)).normalized()
		for x: Vector3 in [x1, y.cross(x1)]:
			var beam := MeshInstance3D.new()
			var bq := QuadMesh.new()
			bq.size = Vector2(float(b[2]), top.distance_to(end))
			beam.mesh = bq
			beam.material_override = bm
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			beam.transform = Transform3D(Basis(x, y, x.cross(y)), (top + end) * 0.5)
			add_child(beam)
	var dl := OmniLight3D.new()
	dl.light_color = Color(0.86, 0.9, 1.0)
	dl.light_energy = 3.6
	dl.omni_range = 13.0
	dl.position = Vector3(0, 2.4, 1.2)
	add_child(dl)
	# An unseen wall in front of the light: leaving is refused in combat, and the hero then
	# walked through the glow into the rock behind it. (The zone border's layer: it stops the
	# hero and the monsters, not the camera.)
	var gate := StaticBody3D.new()
	gate.collision_layer = Terrain.BORDER_LAYER
	gate.collision_mask = 0
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(9.0, 6.0, 0.4)
	gs.shape = gb
	gate.add_child(gs)
	gate.position = Vector3(0, 2.5, 2.1)
	add_child(gate)


## A torch on the wall: from `c` along `dir` to the wall, at 2 m height.
func _wall_torch(c: Vector2, dir: Vector2, reach := 5.0) -> void:
	var p := c
	var found := false
	for k in int(reach / 0.15):           # no wall within reach (an opening): no torch
		if sdf(p + dir * 0.15) > 0.0:
			found = true
			break
		p += dir * 0.15
	if not found:
		return
	var g := _grad(p)
	var w := _wall_point(p, g, 2.0)
	var kd: Dictionary = KINDS.get(kind, KINDS.goblin_lair)
	var t := DungeonEntrance.torch(9.5, kd.get("light", Color(1.0, 0.72, 0.45)), kd.get("flame", []))
	add_child(t)
	t.position = w - Vector3(g.x, 0, g.y) * 0.12
	t.rotation.y = atan2(-g.x, -g.y)       # +Z of the torch out of the wall, into the cave
	torches.append(t)


## The hub's campfire and crates, boulders by the walls, bones and crates in the boss chambers.
func _build_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_of(zone, index, round), "props"])
	var hub: Vector2 = plan.caves[0].c
	if _stone:
		_build_crypt_props(rng)
		return
	var fire := _prop("campfire", Vector3(hub.x, 0, hub.y), 1.3, rng.randf() * TAU)
	if fire:
		var f := DungeonEntrance.flames(1.2)
		f.position.y = 0.15
		fire.get_parent().add_child(f)
		f.position = Vector3(hub.x, 0.15, hub.y)
		var fl := OmniLight3D.new()
		fl.light_color = Color(1.0, 0.66, 0.38)
		fl.light_energy = 2.4
		fl.omni_range = 12.0
		fl.position = Vector3(hub.x, 1.0, hub.y)
		add_child(fl)
		torches.append(fl)
	for ci in plan.caves.size():
		var c: Dictionary = plan.caves[ci]
		for k in (4 if ci == 0 else 2):
			var a := rng.randf() * TAU
			var p := _near_wall(c.c, Vector2(cos(a), sin(a)), 0.9)
			var cr := _prop("crate", Vector3(p.x, 0, p.y), rng.randf_range(0.75, 1.0), rng.randf() * TAU)
			if cr:
				Placement.add_box_collision(cr)
	for ti in range(1, plan.tunnels.size()):
		var pts: Array = _densify(plan.tunnels[ti].pts)
		var at := rng.randf_range(3.0, 7.0)
		while at < pts.size() - 1:
			var q: Vector2 = pts[int(at)]
			var ahead: Vector2 = pts[mini(int(at) + 1, pts.size() - 1)] - q
			var s := Vector2(-ahead.y, ahead.x).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
			var p := _near_wall(q, s, 0.2)
			_prop("boulder", Vector3(p.x, -0.3, p.y), rng.randf_range(1.2, 2.2), rng.randf() * TAU, true)
			at += rng.randf_range(6.0, 11.0)


## The crypt's: a green fire in a stone brazier in the hall, gravestones along the walls of the
## corridors and round the tomb chambers.
func _build_crypt_props(rng: RandomNumberGenerator) -> void:
	var kd: Dictionary = KINDS[kind]
	var hub: Vector2 = plan.caves[0].c
	var block := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.2, 0.7, 1.2)
	block.mesh = bm
	block.material_override = _material("wall", true)
	block.position = Vector3(hub.x, 0.35, hub.y)
	add_child(block)
	var f := DungeonEntrance.flames(1.1, kd.flame)
	f.position = Vector3(hub.x, 0.75, hub.y)
	add_child(f)
	var fl := OmniLight3D.new()
	fl.light_color = kd.light
	fl.light_energy = 2.2
	fl.omni_range = 12.0
	fl.position = Vector3(hub.x, 1.6, hub.y)
	add_child(fl)
	torches.append(fl)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bm.size
	cs.shape = bs
	body.add_child(cs)
	body.position = block.position
	add_child(body)
	for ci in plan.caves.size():
		var c: Dictionary = plan.caves[ci]
		for k in (5 if ci == 0 else 4):
			var a := TAU * (k + rng.randf_range(0.2, 0.8)) / (5 if ci == 0 else 4)
			var p := _near_wall(c.c, Vector2(cos(a), sin(a)), 0.5)
			var g := _prop("gravestone", Vector3(p.x, 0, p.y), rng.randf_range(0.9, 1.3), atan2(c.c.x - p.x, c.c.y - p.y) + PI, false, true)
			if g:
				Placement.add_box_collision(g)
	for ti in range(1, plan.tunnels.size()):
		var pts: Array = _densify(plan.tunnels[ti].pts)
		var at := rng.randf_range(3.0, 6.0)
		while at < pts.size() - 1:
			var q: Vector2 = pts[int(at)]
			var ahead: Vector2 = pts[mini(int(at) + 1, pts.size() - 1)] - q
			var sd := Vector2(-ahead.y, ahead.x).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
			var p := _near_wall(q, sd, 0.4)
			var g := _prop("gravestone", Vector3(p.x, 0, p.y), rng.randf_range(0.8, 1.2), atan2(-sd.x, -sd.y), false, true)
			if g:
				Placement.add_box_collision(g)
			at += rng.randf_range(5.0, 9.0)


## From c along dir up to `keep` m short of the wall.
func _near_wall(c: Vector2, dir: Vector2, keep: float) -> Vector2:
	var p := c
	for k in 80:
		if sdf(p + dir * (0.15 + keep)) > 0.0:
			break
		p += dir * 0.15
	return p


func _prop(name: String, pos: Vector3, size: float, yaw: float, nature := false, by_height := false) -> Node3D:
	var path := ("res://assets/nature/%s.glb" if nature else "res://assets/props/%s.glb") % name
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = load(path).instantiate()
	add_child(n)
	var box := Placement._aabb(n)
	var s := size / maxf(box.size.y if by_height else maxf(box.size.x, box.size.z), 0.001)
	n.scale = Vector3.ONE * s
	n.rotation.y = yaw
	var c := box.get_center()
	var off := Basis(Vector3.UP, yaw) * Vector3(-c.x * s, 0, -c.z * s)
	n.position = Vector3(pos.x + off.x, pos.y - box.position.y * s, pos.z + off.z)
	return n


## Monsters: groups of 1-2 (rarely 3) every ~10 m along the tunnels and one in the hub, all of
## champion strength, levels 5d..5d+1; a named boss in each boss chamber (5d+2) with his chest
## behind him, locked until he dies. Bosses killed this round stay dead (Quests.lairs).
func _build_monsters() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_of(zone, index, round), "monsters"])
	var info: Dictionary = KINDS[kind]
	var spots: Array = [[plan.caves[0].c + Vector2(rng.randf_range(-2, 2), rng.randf_range(-3.5, -2)), Vector2(0, 1)]]
	for ti in range(1, plan.tunnels.size()):
		var pts: Array = _densify(plan.tunnels[ti].pts)
		var at := rng.randf_range(9.0, 11.0)          # (nearer, they joined the hub's fight)
		while at < pts.size() - 3:
			var q: Vector2 = pts[int(at)]
			var ahead: Vector2 = (pts[mini(int(at) + 1, pts.size() - 1)] - q).normalized()
			spots.append([q, ahead])
			at += rng.randf_range(10.0, 13.0)
	if OS.get_cmdline_user_args().has("--dungeon-bosses"):
		spots.clear()                    # test: only the bosses
	for sp in spots:
		var r := rng.randf()
		var n := 1 if r < 0.45 else (2 if r < 0.9 else 3)
		var members: Array[Enemy] = []
		var across := Vector2(-sp[1].y, sp[1].x)
		for m in n:
			var k := _pick(info.mobs, rng)
			var off: Vector2 = across * (float(m) - (n - 1) * 0.5) * 1.6 + sp[1] * rng.randf_range(-0.6, 0.6)
			var q: Vector2 = sp[0] + off
			members.append(_spawn(k, level + rng.randi_range(0, 1), q, "", "", "champion", rng))
		for e in members:
			e.group = members
	var dead: Array = World.player.quests.lair_dead(Quests.key_of(zone.cell), round) if World.player else []
	# Names and titles drawn without repeats (a lair had two bosses "the Fat").
	var names: Array = info.boss_names.duplicate()
	var titles: Array = info.boss_titles.duplicate()
	for bi in plan.bosses.size():
		var c: Dictionary = plan.bosses[bi]
		var dir: Vector2 = c.dir
		var name := "%s %s" % [names.pop_at(rng.randi() % names.size()), titles.pop_at(rng.randi() % titles.size())]
		var mod: String = MODIFIERS[rng.randi() % MODIFIERS.size()]
		var bk: String = info.bosses[rng.randi() % info.bosses.size()]
		if OS.get_cmdline_user_args().has("--dungeon"):
			print("BOSS %d: %s (%s, %s)" % [bi, name, mod, bk])      # test (--dungeon)
		var boss: Enemy = null
		if not dead.has(bi):
			boss = _spawn(bk, level + 2, c.c, name, mod, "boss", rng)
			boss.rotation.y = atan2(dir.x, dir.y)        # facing back down the tunnel (-Z forward)
			var g: Array[Enemy] = [boss]
			boss.group = g
			boss.set_meta("boss_index", bi)
		bosses.append(boss)
		var ch := Chest.new()
		ch.setup("lair:%s:%d:%d:%d" % [Quests.key_of(zone.cell), index, round, bi], level + 2, null)
		ch.rich = true
		if boss:
			ch.locked_by = boss
		var cp: Vector2 = c.c + dir * (BOSS_R - 2.3)
		ch.position = Vector3(cp.x, 0, cp.y)
		ch.rotation.y = atan2(-dir.x, -dir.y)            # its front (+Z) toward the tunnel
		add_child(ch)
		chests.append(ch)


static func _pick(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var r := rng.randf()
	for k in weights:
		r -= float(weights[k])
		if r <= 0.0:
			return k
	return weights.keys()[0]


func _spawn(k: String, lvl: int, q: Vector2, champion_name: String, mod: String, rank: String, rng: RandomNumberGenerator) -> Enemy:
	var e := Enemy.new()
	var local := Vector3(q.x, 0.05, q.y)
	e.setup(k, lvl, to_global(local), champion_name, mod, rank)
	e.no_respawn = true
	e.prepare()
	add_child(e)
	e.position = local
	e.home = to_global(local)
	e.rotation.y = rng.randf() * TAU
	enemies.append(e)
	return e


# --- going in and out -----------------------------------------------------------------------

## The hero walked into a zone's dungeon entrance: fade out, build the inside, put him in it.
static func enter(z: Zone, i: int) -> void:
	if _busy or World.dungeon != null or World.player == null:
		return
	_busy = true
	var d := Dungeon.new()
	d.setup(z, i)
	d._enter()


func _enter() -> void:
	var p := World.player
	var fade := await _fade(true)
	World.root.add_child(self)
	global_position = Vector3(outside.x, DEPTH, outside.z)
	build()
	World.dungeon = self
	_outdoor_enemies = World.enemies
	World.enemies = enemies
	World.zones.process_mode = Node.PROCESS_MODE_DISABLED
	World.zones.visible = false
	if Clutter.instance:
		Clutter.instance.visible = false
		Clutter.instance.process_mode = Node.PROCESS_MODE_DISABLED
	if DayNight.instance:
		DayNight.instance.set_indoor(true)
	p.camera.environment = _env
	if p.camp:
		p.break_camp()
	p.set_target(null)
	p.global_position = to_global(SPAWN)
	p.velocity = Vector3.ZERO
	p.rotation.y = 0.0
	p.cam_yaw = 0.0
	var hud = World.root.get("hud")
	if hud:
		hud.show_zone(title(kind), "Dungeon — monsters of level %d–%d, %d boss%s" % [level, level + 2, plan.bosses.size(), "" if plan.bosses.size() == 1 else "es"])
	for q in p.quests.sync_lair(zone, index, plan.bosses.size()):
		p.message.emit("%s: complete! Return to the inn." % q.title)
	p.quests_changed.emit()
	p.saved_point.emit()
	await _unfade(fade)
	_busy = false


## Out again (walking into the daylight): fade, back in front of the entrance.
func leave() -> void:
	if _leaving or _busy:
		return
	_leaving = true
	_busy = true
	var fade := await _fade(true)
	_restore(true)
	await _unfade(fade)
	# (Freed only now: freed in _restore, this coroutine died with it before clearing _busy, and
	# the entrance never let the hero in again.)
	_busy = false
	queue_free()


## The world back as it was; with `teleport` the hero in front of the entrance (dying inside
## he wakes at his checkpoint instead: Player._respawn).
func _restore(teleport: bool) -> void:
	var p := World.player
	World.dungeon = null
	World.enemies = _outdoor_enemies
	World.zones.process_mode = Node.PROCESS_MODE_INHERIT
	World.zones.visible = true
	if Clutter.instance:
		Clutter.instance.visible = true
		Clutter.instance.process_mode = Node.PROCESS_MODE_INHERIT
	if DayNight.instance:
		DayNight.instance.set_indoor(false)
	if p:
		p.camera.environment = null
		p.set_target(null)
		if teleport:
			p.global_position = Vector3(outside.x, World.height_at(outside.x, outside.z) + 0.3, outside.z)
			p.velocity = Vector3.ZERO
			p.rotation.y = outside_yaw
			p.cam_yaw = 0.0
			p.saved_point.emit()
	var hud = World.root.get("hud")
	if hud and zone:
		hud.show_zone(zone.zone_name, "%s — difficulty %d" % [zone.info.name, zone.difficulty])
	# Out of play until it is freed (its monsters would see the hero far above: distances are
	# measured flat).
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


## Dying inside: out without the walk (Player._respawn puts the hero at his checkpoint).
func leave_now() -> void:
	_leaving = true
	_restore(false)
	_busy = false
	queue_free()


static func _fade(_out: bool) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 90
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, 0)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(r)
	World.root.add_child(layer)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 1.0, 0.35)
	await tw.finished
	await World.root.get_tree().process_frame
	return layer


static func _unfade(layer: CanvasLayer) -> void:
	await World.root.get_tree().process_frame
	var r := layer.get_child(0) as ColorRect
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, 0.5)
	await tw.finished
	layer.queue_free()


func _physics_process(_dt: float) -> void:
	var p := World.player
	if p == null or World.dungeon != self or _leaving:
		return
	var l := to_local(p.global_position)
	# Fell out somehow (a gap in the rock): back to the start.
	if l.y < -6.0:
		p.global_position = to_global(SPAWN)
		p.velocity = Vector3.ZERO
	if l.z > EXIT_Z and absf(l.x) < 3.5 and not p.stats.dead:
		if p.stats.in_combat():
			if Combatant.now() > _exit_hint:
				_exit_hint = Combatant.now() + 3.0
				p.message.emit("You can't leave while in combat")
		else:
			leave()


## A boss died: counts for the lair quest (Quests.lairs; returns the quests now complete),
## unlocks his chest.
func boss_killed(e: Enemy) -> Array:
	var bi := int(e.get_meta("boss_index", -1))
	if bi < 0:
		return []
	World.player.message.emit("%s is slain! His treasure chest is open." % e.champion)
	return World.player.quests.lair_boss(zone, bi, round, plan.bosses.size())


## The minimap inside: the tunnels and caves, the daylight, chests, monsters.
func minimap_shapes() -> Dictionary:
	return {"tunnels": plan.tunnels, "caves": plan.caves}
