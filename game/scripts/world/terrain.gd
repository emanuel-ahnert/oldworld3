class_name Terrain
extends Node3D
## Heightmap terrain of one zone (design/world.md, section 2). Centered on the origin, Y up.
## Generated from a seed: the same seed always gives the same terrain.

const SIZE := 1344.0         ## zone size in meters (was 512, then 1024; a whole number of CHUNKs)
const HALF := SIZE / 2
const STEP := 2.0            ## meters between height samples
const N := 673               ## samples per side (SIZE / STEP + 1)
const CHUNK := 32            ## quads per chunk side (64 m)
const COLL_TILES := 8        ## the ground's collision in 8 x 8 heightmaps (84 quads, 168 m each)
const PLAZA_RADIUS := 22.0        ## flat settlement area (the bare-earth plaza is smaller)
const ROAD_WIDTH := 4.0
const RIBBON := 1.35 * 1.28       ## a river's strip of water, each side, in its half widths (over its banks, ragged up to 28% out)
const LAKE_WATER := 1.45          ## a lake's water: a disc of this times its radius, at its level

var heights := PackedFloat32Array()
var dirt := PackedFloat32Array()     ## 0..1 per sample: roads and plaza
## m per sample inside (+) or outside (-) the line where `dirt` is a half, for the shader: it works the
## fade out per pixel. (`dirt` itself fades within 1.5 m, the samples lie 2 m apart: drawn from them, the
## edges of a slanting road were a row of teeth, each like the last.)
var road_in := PackedFloat32Array()
const ROAD_IN_MAX := 6.0
const ROAD_IN_BASE := 10.0           ## (added in the mesh's UV.x: under 1 there means a mesh without it)
var roads: Array[PackedVector2Array] = []
var shore := PackedFloat32Array()    ## 0..1 per sample: sand at lake shores
var lakes: Array[Dictionary] = []    ## {center: Vector2, radius, level}
var crossings: Array[Vector2] = []   ## zone-local points on the border where roads lead through
## The zone's own landscape (_plan_features, from its seed): the rim pushed in by `_intrude`
## (spurs of the border mountains), and maybe a ridge across it, a river through it, or in the
## Mediterranean a volcano.
var ridges: Array[Dictionary] = []   ## {pts: PackedVector2Array, height, width}
var rivers: Array[Dictionary] = []   ## {pts: PackedVector2Array (every ~4 m), levels: PackedFloat32Array, width}
var volcano: Dictionary = {}         ## {center: Vector2, radius, height, crater, floor}
var _intrude: FastNoiseLite
var _mtn := PackedFloat32Array()     ## per sample: m of mountain on the ground (border range, ridges)
var _crag: FastNoiseLite
var _crag_origin := Vector2.ZERO
var _rdist := PackedFloat32Array()   ## per sample: distance to the nearest river's bank (INF: none near)
var _rlevel := PackedFloat32Array()  ## per sample: that river's water level
var material: ShaderMaterial
var zone: Zone
var frozen := false
## The zone's settlements and castles (_plan_sites, by its story: Stories), zone-local; the first is
## the hub the roads meet in (a zone without a story has just that one, in its middle):
## {pos: Vector2, r: m to its wall, flat: m of level ground, plaza: m of bare earth, kind, friendly}.
var sites: Array[Dictionary] = []

## The land borders, one per side (+x, -x, +z, -z; null: the sea) and the corners' lakes (zone-local:
## {center, radius, ph}), shared with the zones round it (ZoneBorder).
var borders: Array[ZoneBorder] = [null, null, null, null]
var massifs: Array[Vector2] = []     ## the corners that are massifs, behind their cliff (massif_in)
var _ring := {}                      ## samples behind it: how far up its face (0..1)
var _ring_n: FastNoiseLite
var corner_lakes: Array[Dictionary] = []
var _bwd := PackedFloat32Array()     ## per sample: m from the borders' water (- in it; INF: none near; empty: none at all)
var _bwl := PackedFloat32Array()     ## per sample: that water's level


## Generates the zone's terrain. Hills come from world-space noise (continuous across zones);
## roads, lakes and the rim from the zone; crossings are shared with the neighbor zone.
func generate(seed: int, p_zone: Zone = null, world_seed := 1) -> void:
	compute(seed, p_zone, world_seed)
	build()


## The data part (heights, roads, crossings, lakes): no rendering or physics objects, so it can
## run on a worker thread while the game renders (see ZoneManager).
func compute(seed: int, p_zone: Zone = null, world_seed := 1) -> void:
	zone = p_zone
	var origin := Vector2(zone.position.x, zone.position.z) if zone else Vector2.ZERO
	var cell := zone.cell if zone else Vector2i.ZERO
	frozen = zone != null and bool(zone.info.get("frozen_lakes", false))
	var hills := FastNoiseLite.new()
	hills.seed = world_seed
	hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	hills.frequency = 1.0 / 150.0
	hills.fractal_octaves = 4
	var big := FastNoiseLite.new()
	big.seed = world_seed + 1
	big.frequency = 1.0 / 380.0
	big.fractal_octaves = 2
	# Mountains on the border rim: ridged noise gives peaks, ridges and saddles. World
	# coordinates, so both zones meet at the same height on their common border.
	var ridge := FastNoiseLite.new()
	ridge.seed = world_seed + 7
	ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.frequency = 1.0 / 130.0
	ridge.fractal_octaves = 4
	var foot := FastNoiseLite.new()           # the foothills' own lumps
	foot.seed = world_seed + 13
	foot.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	foot.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	foot.frequency = 1.0 / 75.0
	foot.fractal_octaves = 3
	# Crags on the mountains: fine ridged noise (broken crests, gullies, ledges), only where
	# there are mountains; world coordinates (the same on both sides of a border).
	_crag = FastNoiseLite.new()
	_crag.seed = world_seed + 11
	_crag.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_crag.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_crag.frequency = 1.0 / 34.0
	_crag.fractal_octaves = 3
	_crag_origin = origin
	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	_plan_coast(cell, world_seed, origin)
	if ocean:
		_compute_ocean(origin)
		return
	_make_crossings(cell, world_seed)
	_plan_harbor()
	_plan_sites(seed)
	_make_roads(rng)
	# The landscape's own rng (the lakes' sequence stays as it was).
	var frng := RandomNumberGenerator.new()
	frng.seed = seed * 31 + 977
	_intrude = FastNoiseLite.new()
	_intrude.seed = seed + 5
	_intrude.frequency = 1.0 / 170.0
	_intrude.fractal_octaves = 2
	_plan_features(frng, zone.type if zone else "grassland")
	if mouths_only and (rivers.is_empty() or not rivers[0].get("lake", false)):
		return                              # (test: --mouth-survey)
	_river_field()
	if OS.get_cmdline_user_args().has("--feature-log"):
		print("FEATURES %s ridges %d rivers %d volcano %s" % [cell, ridges.size(), rivers.size(), volcano])
	heights.resize(N * N)
	dirt.resize(N * N)
	road_in.resize(N * N)
	_mtn.resize(N * N)
	_mtn.fill(0.0)
	# (the sites' places and heights, in packed arrays: read for every sample)
	var at := PackedVector2Array()
	var site_h := PackedFloat32Array()
	var site_r := PackedFloat32Array()
	var site_flat := PackedFloat32Array()
	var site_plaza := PackedFloat32Array()
	for st in sites:
		var sp: Vector2 = st.pos
		at.append(sp)
		site_h.append(hills.get_noise_2d(sp.x + origin.x, sp.y + origin.y) * 8.0 + float(st.get("rise", 0.0)))
		site_r.append(float(st.r) - VILLAGE_R)
		site_flat.append(float(st.flat))
		site_plaza.append(float(st.plaza))
	var center_h := site_h[0]
	var near_road := _road_field()
	for j in N:
		for i in N:
			var x := -SIZE / 2 + i * STEP
			var z := -SIZE / 2 + j * STEP
			# The nearest site: m from its middle, as from a village's (a bigger one's counted from as
			# far outside it).
			var si := 0
			var sd := INF                                  # m from its middle
			var d := INF
			for k in at.size():
				var dx := x - at[k].x
				var dz := z - at[k].y
				var dd := sqrt(dx * dx + dz * dz)
				if dd - site_r[k] < d:
					d = dd - site_r[k]
					sd = dd
					si = k
			var h := hills.get_noise_2d(x + origin.x, z + origin.y) * 8.0
			var b := big.get_noise_2d(x + origin.x, z + origin.y) * 0.5 + 0.5
			h += b * b * 28.0 * smoothstep(70.0, 220.0, d)
			# Flat settlement area in the middle.
			h = lerpf(site_h[si], h, smoothstep(site_flat[si], site_flat[si] + 37.0, sd))
			# Roads: pull the terrain toward a smoothed height and paint dirt.
			var rd := near_road[j * N + i]
			var road := 1.0 - smoothstep(ROAD_WIDTH * 0.5, ROAD_WIDTH * 0.5 + 1.5, rd)
			h = lerpf(h, h * 0.85 + lerpf(site_h[si], center_h, smoothstep(site_flat[si], site_flat[si] + 60.0, sd)) * 0.15, road * 0.5)
			# Border rim: cliffs and hills toward the zone edge, with a gap where a road leads
			# through to a crossing; at a crossing both zones meet at the same height.
			# The rim's line pushed in here and there (spurs and bays of the border mountains);
			# on the border itself it stays full height, the same on both zones.
			var intr := clampf(_intrude.get_noise_2d(x, z) * 2.0, 0.0, 1.0) * INTRUDE
			if not _rdist.is_empty():
				intr *= smoothstep(25.0, 110.0, _rdist[j * N + i])     # no spurs in a river's valley
			if not volcano.is_empty():
				# Nor round the volcano and its lava lake (beyond its foot).
				intr *= smoothstep(float(volcano.radius) * 1.15, float(volcano.radius) * 1.7, Vector2(x, z).distance_to(volcano.center))
			intr *= smoothstep(70.0, 190.0, d)                  # (no spur over a village out there)
			# (none right by a border: the spurs are each zone's own, the ground there both zones')
			intr *= smoothstep(0.0, 110.0, HALF - maxf(absf(x), absf(z)))
			var r := ridge.get_noise_2d(x + origin.x, z + origin.y) * 0.5 + 0.5      # 0..1, sharp crests
			# A mountain range, not a wall: slopes rising over 230 m with their own lumps and
			# spurs, the high range over the last 170 m up to the border, peaks and saddles of
			# very different heights along it. Slopes stay climbable: the border's invisible wall
			# (_build_border) closes the zone.
			var r2 := foot.get_noise_2d(x + origin.x, z + origin.y) * 0.5 + 0.5
			# Each side by how much of a range its border is there (ZoneBorder.mtn).
			var slopes := 0.0
			var tops := 0.0
			var gap := Vector2(5.0, 16.0)                  # m from the road: its floor .. the full slope
			# (m from the road; on the line itself from the crossing: behind it the two zones' roads
			# bend each its own way, and a gate's or pass's wide gap didn't meet)
			var gd := rd
			for side in 4:
				var bd := borders[side]
				if bd == null:
					continue
				var e := x if side == 0 else (-x if side == 1 else (z if side == 2 else -z))
				if e > HALF - 24.0:
					var off := minf(absf((z if side < 2 else x) - bd.cross), ROAD_FIELD)
					gd = lerpf(off, minf(gd, ROAD_FIELD), smoothstep(0.0, 24.0, HALF - e))
				if e + intr <= HALF - 230.0:
					continue
				var along := j if side < 2 else i
				slopes = maxf(slopes, bd.mtn[along] * pow(smoothstep(HALF - 230.0, HALF, e + intr), 1.6))
				tops = maxf(tops, bd.mtn[along] * pow(smoothstep(HALF - 170.0, HALF, e), 1.9))
				if bd.kind == ZoneBorder.Kind.MOUNTAIN:
					# (a gorge between cliffs, a pass over an open saddle, a gate across a vale)
					var near := 1.0 - smoothstep(60.0, 170.0, Vector2(x, z).distance_to(_crossing(side)))
					gap = gap.lerp({"pass": Vector2(6.0, 60.0), "gate": Vector2(9.0, 70.0), "arch": Vector2(5.5, 17.0)}.get(bd.style, Vector2(4.0, 10.0)), near)
			var rim := slopes * (14.0 + pow(r2, 1.4) * 40.0)
			rim += tops * (22.0 + pow(r, 1.8) * 70.0)   # the high range at the border
			rim += _crags(x, z, rim)
			h += rim * smoothstep(gap.x, gap.y, gd)
			_mtn[j * N + i] = rim * smoothstep(gap.x, gap.y, gd)
			for side in 4:
				var bd := borders[side]
				if bd == null:
					continue
				var cd := Vector2(x, z).distance_to(_crossing(side))
				if cd > 170.0:
					continue
				var w := 0.0
				if bd.kind != ZoneBorder.Kind.MOUNTAIN:
					w = 1.0 - smoothstep(12.0, 150.0, cd)              # (open land: all round it)
				elif bd.style == "pass":
					w = (1.0 - smoothstep(0.0, 170.0, cd)) * (1.0 - smoothstep(6.0, 45.0, gd))
				elif bd.style == "gate":
					w = (1.0 - smoothstep(0.0, 90.0, cd)) * (1.0 - smoothstep(10.0, 45.0, gd))
				else:
					w = (1.0 - smoothstep(0.0, 70.0, cd)) * (1.0 - smoothstep(4.0, 18.0, gd))
				h = lerpf(h, bd.cross_h, w)
			h = _border_valley(x, z, i, j, h)
			if minf(absf(x), absf(z)) > HALF - ZoneBorder.RING - 30.0:
				var up := smoothstep(0.0, 5.0, massif_in(x, z))
				if up > 0.0:
					# The corner's cliff, all round it.
					_ring[j * N + i] = up
					var step_ := ZoneBorder.CLIFF * (1.0 + 0.3 * _ring_n.get_noise_2d((x + origin.x) * 0.5, (z + origin.y) * 0.5)) * up
					h += step_
					_mtn[j * N + i] += step_
			heights[j * N + i] = h
			var pl := site_plaza[si]
			dirt[j * N + i] = maxf(road, 1.0 - smoothstep(pl, pl + 5.0, sd))
			if site_r[si] > 0.0 and sd < VILLAGE_R + 3.0:
				# (a town's ground and a castle's: trodden bare between the houses, a few green spots)
				dirt[j * N + i] = maxf(dirt[j * N + i], clampf(0.92 + hills.get_noise_2d(x * 9.0 + 300.0, z * 9.0) * 1.1, 0.25, 1.0))
			road_in[j * N + i] = clampf(maxf(ROAD_WIDTH * 0.5 + 0.75 - rd, pl + 2.5 - sd), -ROAD_IN_MAX, ROAD_IN_MAX)
			if site_r[si] > 0.0 and sd < VILLAGE_R + 3.0:
				road_in[j * N + i] = maxf(road_in[j * N + i], (dirt[j * N + i] - 0.5) * 9.0)
	shore.resize(N * N)
	shore.fill(0.0)
	_apply_coast(origin)
	_grade_roads()
	_apply_features()
	if OS.get_cmdline_user_args().has("--feature-log") and not volcano.is_empty():
		var vc: Vector2 = volcano.center
		print("VOLCANO h center %.1f  r/2 %.1f  rim %.1f  outside %.1f floor %s" % [height_at(vc.x, vc.y), height_at(vc.x + volcano.radius * 0.5, vc.y), height_at(vc.x + volcano.crater * 1.3, vc.y), height_at(vc.x + volcano.radius * 1.1, vc.y), volcano.get("floor")])
	_carve_border_water()
	_carve_lakes(rng)
	_dig_moats()
	_river_levees()
	_plan_bridges()


## The node part (material, meshes, water, collision): on the main thread.
func build() -> void:
	_build_material()
	Zone.breathe()
	_build_meshes()
	Zone.breathe()
	_build_water()
	_build_moats()
	Zone.breathe()
	_build_sea()
	_build_rivers()
	_build_border_water()
	_build_volcano()
	_build_bridges()
	BorderWorks.build(self)
	_build_collision()


## One crossing per border, at a place both zones derive from the same hash, so the road
## continues on the other side (crossings from hash(seed, zoneA, zoneB)).
func _make_crossings(cell: Vector2i, world_seed: int) -> void:
	crossings.clear()
	corner_lakes.clear()
	massifs.clear()
	_ring = {}
	_ring_n = FastNoiseLite.new()
	_ring_n.seed = world_seed + 31
	_ring_n.frequency = 1.0 / 38.0
	_ring_n.fractal_octaves = 3
	for side in 4:
		borders[side] = null
		var d: Vector2i = SIDES[side]
		if ZoneTypes.is_ocean(cell + d, world_seed):
			continue                              # (a coast: no pass, no road)
		borders[side] = ZoneBorder.between(cell, cell + d, world_seed)
		crossings.append(_crossing(side))
	for d: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i.ZERO]:
		if ZoneBorder.corner(cell + d, world_seed) == "mountain":
			massifs.append(Vector2(d.x * 2 + 1, d.y * 2 + 1) * HALF)
	for side in 4:
		if borders[side] and borders[side].kind == ZoneBorder.Kind.RIVER and borders[side].lake_end != 0.0:
			var l := borders[side].lake()
			l["center"] = border_point(side, borders[side].lake_end * ZoneBorder.LAKE_AT, 0.0)
			l["side"] = side
			corner_lakes.append(l)


const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## Where the road leads through on a side (zone-local).
func _crossing(side: int) -> Vector2:
	var d := SIDES[side]
	return Vector2(HALF * d.x, borders[side].cross) if d.x != 0 else Vector2(borders[side].cross, HALF * d.y)


## The castles' moats: [{pts (the walls' outline, zone-local), box, level}]; the water lies MOAT_IN m out
## from the walls, Castle.MOAT_W broad.
var moats: Array[Dictionary] = []
const MOAT_IN := 2.6


func _dig_moats() -> void:
	for s in sites:
		if not s.has("plan") or s.plan.place != "moat":
			continue
		var pts := PackedVector2Array()
		var box := Rect2(s.pos, Vector2.ZERO)
		for q: Vector2 in s.plan.pts:
			pts.append(q + Vector2(s.pos))
			box = box.expand(pts[pts.size() - 1])
		box = box.grow(MOAT_IN + Castle.MOAT_W + 4.0)
		var m := {"pts": pts, "box": box, "level": height_at(s.pos.x, s.pos.y) - Castle.MOAT_LOW}
		_each_sample(box.position, box.end, func(k: int, p: Vector2):
			var d := _moat_sd(m, p)
			if d > -2.0:
				return
			var deep := smoothstep(2.0, 4.6, -d)
			heights[k] -= Castle.MOAT_DEEP * deep
			dirt[k] = maxf(dirt[k], deep * 0.6))
		moats.append(m)


## m from a moat's water's edge less 2 (negative in it).
static func _moat_sd(m: Dictionary, p: Vector2) -> float:
	var pts: PackedVector2Array = m.pts
	var d := INF
	for i in pts.size():
		d = minf(d, _seg_dist(p, pts[i], pts[(i + 1) % pts.size()]))
	if Geometry2D.is_point_in_polygon(p, pts):
		d = -d
	return absf(d - MOAT_IN - Castle.MOAT_W * 0.5) - Castle.MOAT_W * 0.5 - 2.0


func _in_moat(x: float, z: float) -> float:
	for m in moats:
		if (m.box as Rect2).has_point(Vector2(x, z)):
			return _moat_sd(m, Vector2(x, z)) + 2.0
	return INF


func _build_moats() -> void:
	for m in moats:
		var wide := Geometry2D.offset_polygon(m.pts, MOAT_IN + Castle.MOAT_W + 1.5, Geometry2D.JOIN_ROUND)
		if wide.is_empty():
			continue
		var poly: PackedVector2Array = wide[0]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q in poly:
			st.set_normal(Vector3.UP)
			st.set_uv(q * 0.1)
			st.add_vertex(Vector3(q.x, 0, q.y))
		var ids := Geometry2D.triangulate_polygon(poly)
		for t in range(0, ids.size(), 3):
			var a := poly[ids[t]]
			var b := poly[ids[t + 1]]
			var c := poly[ids[t + 2]]
			var flip := (b - a).cross(c - a) < 0.0
			st.add_index(ids[t])
			st.add_index(ids[t + 2] if flip else ids[t + 1])
			st.add_index(ids[t + 1] if flip else ids[t + 2])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = water_material("lake")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.y = float(m.level)
		mi.name = "Moat"
		add_child(mi)


## Two or three shallow lakes on flat ground, away from the settlement, roads and the edge
## (design/world.md, section 2). The hero can wade through them (at most about 1.2 m deep).
func _carve_lakes(rng: RandomNumberGenerator) -> void:
	lakes.clear()
	_mouth_lake()
	var want := rng.randi_range(5, 9) + lakes.size()     # (zones four times the area of the first ones)
	var tries := 0
	while lakes.size() < want and tries < 600:
		tries += 1
		var c := Vector2(rng.randf_range(-HALF + 66, HALF - 66), rng.randf_range(-HALF + 66, HALF - 66))
		var r := rng.randf_range(16.0, 28.0)
		if town_d(c.x, c.y) < 90.0 or _road_distance(c) < r * 1.5 + 6.0:
			continue
		if site_near(c.x, c.y).kind != "village" and town_d(c.x, c.y) < 90.0 + r * 1.6:
			continue
		if border_water(c.x, c.y) < r * 1.6 + 30.0 or in_belt(c.x, c.y, r * 1.5):
			continue
		if river_distance(c.x, c.y) < r * 1.6 + 16.0 or _in_volcano(c, r + 20.0) or sea_distance(c.x, c.y) < r * 1.6 + 40.0:
			continue
		var bad := false
		for l in lakes:
			if c.distance_to(l.center) < r + float(l.radius) + 40.0:
				bad = true
		# Water level below the lowest point of the surrounding rim, so it never spills over;
		# steep slopes are left out.
		var lo_h := INF
		var hi_h := -INF
		for k in 16:
			var a := TAU * k / 16.0
			for rr: float in [1.0, 1.5]:
				var q := c + Vector2(cos(a), sin(a)) * r * rr
				var hq := height_at(q.x, q.y)
				lo_h = minf(lo_h, hq)
				hi_h = maxf(hi_h, hq)
		if hi_h - lo_h > 6.0:
			bad = true
		if bad:
			continue
		var level := lo_h - 0.4
		var ph := Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		_carve_lake(c, r, level, ph)


## The lake a river ends in (no coast to run to): round its mouth, its water at the river's
## level or lower (never above the ground round it), the river's last stretch led down to it.
func _mouth_lake() -> void:
	if rivers.is_empty() or not rivers[0].get("lake", false):
		return
	var rv: Dictionary = rivers[0]
	var pts: PackedVector2Array = rv.pts
	var levels: PackedFloat32Array = rv.levels
	var c := pts[pts.size() - 1]
	var lr := RandomNumberGenerator.new()
	lr.seed = hash([c.x, c.y])
	var r := lr.randf_range(32.0, 44.0)
	# The lowest ground round it, not counting the river's own channel where it comes in (its bed
	# lies 1.25 m under its water: the lake was put under that, and the river came in 1.3 m over
	# its lake, the end of its water hanging in the air over the lake: you looked under it).
	var lo_h := INF
	for k in 24:
		var a := TAU * k / 24.0
		var q := c + Vector2(cos(a), sin(a)) * r * 1.5
		var sk := _sample(q.x, q.y)
		if _rdist[sk] < _rwl[sk] * 1.2:
			continue
		lo_h = minf(lo_h, height_at(q.x, q.y))
	var level := minf(levels[levels.size() - 1], lo_h - 0.4)
	_carve_lake(c, r, level, Vector3(lr.randf() * TAU, lr.randf() * TAU, lr.randf() * TAU))
	rv["lake_i"] = lakes.size() - 1
	# Its water runs on into the lake's (a disc, _build_water), drawn over it, to the first point
	# where its strip lies in the disc all the way across: there the lake's takes it on. (Ended
	# where the ground first lay under the lake's level, a river coming in at a slant left a wedge
	# of bare ground below the water between its end and the disc's edge, a hole in the water: you
	# looked under it.) From where its strip first reaches the disc it is at the lake's level (any
	# higher, its edges stood up out of the lake).
	var l: Dictionary = lakes[lakes.size() - 1]
	var rw := r * LAKE_WATER
	var wids: PackedFloat32Array = rv.wids
	var it := -1
	var iw := -1
	for i in range(maxi(2, pts.size() - 40), pts.size()):
		var w := wids[i] * RIBBON
		var across := (pts[mini(i + 1, pts.size() - 1)] - pts[i - 1]).orthogonal().normalized() * w
		if it < 0 and Geometry2D.get_closest_point_to_segment(c, pts[i] - across, pts[i] + across).distance_to(c) < rw + 1.0:
			it = i
		var end := (pts[i] - pts[i - 1]).orthogonal().normalized() * w        # (its end: square to its last stretch)
		if maxf((pts[i] + end).distance_to(c), (pts[i] - end).distance_to(c)) < rw - 1.0:
			iw = i
			break
	if iw < 0:
		iw = pts.size() - 1
	if it < 0 or it > iw:
		it = iw
	var e := pts[iw - 1]
	var d0 := (e - pts[iw - 2]).normalized()
	var keep := iw + 1
	pts.resize(keep)
	levels.resize(keep)
	wids.resize(keep)
	rv["wids"] = wids
	# Where the lake lies lower (its rim lower than the river), its last 60 m before that come down
	# to the lake's level, and its bed is dug down with them, as deep under its water as before.
	# (Kept over its old bed, the river came in a metre and more over its lake and fell into it at
	# its last point, white water, the end of its water hanging over the lake: you looked under it.
	# Led straight down without digging, it ran under the ground: a dry channel.)
	var n := mini(15, it)
	var from := levels[it - n]
	for i in range(1, n + 1):
		var k := it - n + i
		levels[k] = minf(minf(levels[k], lerpf(from, level, float(i) / n)), levels[k - 1])
	for k in range(it, keep):
		levels[k] = level
	rv["pts"] = pts
	rv["levels"] = levels
	for k: int in _river_touched:
		var sg := _rseg[k]
		if sg < it - n or sg >= iw:
			continue
		var drop := _rlevel[k] - lerpf(levels[sg], levels[sg + 1], _rt[k])
		if drop > 0.01 and frozen:
			# (flat right under its ice from bank to bank, as in _apply_features: dug less toward its
			# banks the ground stood through the ice, a staircase along the grid)
			var q := (_rdist[k] + _rwl[k]) / _rwl[k]
			var bed := _rlevel[k] - drop - ICE_BED + maxf(q - 1.0, 0.0) * 2.4
			heights[k] = lerpf(minf(heights[k], bed), heights[k], smoothstep(1.0, 2.2, q))
		elif drop > 0.01:
			# (in its bed all of it, its banks less toward their top: they still hide its water's
			# edge; never deeper than its deepest under its water)
			var f := 1.0 - smoothstep(0.0, _rwl[k] * 0.3, _rdist[k])
			heights[k] = minf(heights[k], maxf(heights[k] - drop * f, _rlevel[k] - drop - 1.4))
	# Its channel on into the lake's bed for a few metres: the lake's water is only a hand deep at
	# its shore, and where the river came in that rim showed as a strip of sand between them.
	var ca := pts[iw - 1]
	var cb := pts[iw] + (pts[iw] - ca).normalized() * (26.0 if frozen else 14.0)
	var cw := wids[iw] * (1.6 if frozen else 1.3)
	for j in range(clampi(int((minf(ca.y, cb.y) - cw + HALF) / STEP), 0, N - 1), clampi(int((maxf(ca.y, cb.y) + cw + HALF) / STEP) + 1, 0, N - 1) + 1):
		for i in range(clampi(int((minf(ca.x, cb.x) - cw + HALF) / STEP), 0, N - 1), clampi(int((maxf(ca.x, cb.x) + cw + HALF) / STEP) + 1, 0, N - 1) + 1):
			var cq := Vector2(-HALF + i * STEP, -HALF + j * STEP)
			var cd := _seg_dist(cq, ca, cb) / cw
			var ck := j * N + i
			if frozen:
				if cd < 1.0:                       # (flat under the ice, _river_ice)
					heights[ck] = minf(heights[ck], level - ICE_BED + maxf(cd - 0.8, 0.0) * 5.0)
			elif cd < 1.0 and heights[ck] < level + 0.6:
				var bed := level - 0.15 - 1.0 * (1.0 - cd * cd)
				heights[ck] = minf(heights[ck], lerpf(bed, heights[ck], smoothstep(level - 0.1, level + 0.6, heights[ck])))
	# Its water level grid (made with the river, before these levels) from the levels now; past
	# its end in the lake, the lake's. (Its old levels there: ripples and wading in the air over
	# its water.) Its bed stays: the levels keep over it (digging it out under the last stretch
	# left a deeper, darker block of water).
	for k: int in _river_touched:
		var sg := _rseg[k]
		_rlevel[k] = levels[keep - 1] if sg >= keep - 1 else lerpf(levels[sg], levels[sg + 1], _rt[k])
	var i0 := clampi(int((c.x - r * 1.4 + HALF) / STEP), 0, N - 1)
	var i1 := clampi(int((c.x + r * 1.4 + HALF) / STEP), 0, N - 1)
	var j0 := clampi(int((c.y - r * 1.4 + HALF) / STEP), 0, N - 1)
	var j1 := clampi(int((c.y + r * 1.4 + HALF) / STEP), 0, N - 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var q := Vector2(-HALF + i * STEP, -HALF + j * STEP)
			if q.distance_to(c) < r * _shape(l, q - c) * 1.15 and (q - e).dot(d0) > 2.0:
				_rdist[j * N + i] = 999.0


func _carve_lake(c: Vector2, r: float, level: float, ph: Vector3) -> void:
	lakes.append({"center": c, "radius": r, "level": level, "ph": ph})
	var i0 := clampi(int((c.x - r * 1.6 + SIZE / 2) / STEP), 0, N - 1)
	var i1 := clampi(int((c.x + r * 1.6 + SIZE / 2) / STEP), 0, N - 1)
	var j0 := clampi(int((c.y - r * 1.6 + SIZE / 2) / STEP), 0, N - 1)
	var j1 := clampi(int((c.y + r * 1.6 + SIZE / 2) / STEP), 0, N - 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var p := Vector2(-SIZE / 2 + i * STEP, -SIZE / 2 + j * STEP)
			var d := p.distance_to(c) / (r * _shape(lakes[-1], p - c))
			var k := j * N + i
			if d < 1.0:
				heights[k] = minf(heights[k], (level - ICE_BED) if frozen else (level - 1.2 * (1.0 - d * d) - 0.15))
			elif d < 1.5:
				# (on from the bed's edge, through the water's level: a step of 0.4 m at the edge put the
				# shoreline on the 2 m grid, a staircase)
				var bank := level - 0.15 + (d - 1.0) * 2.4
				heights[k] = lerpf(minf(heights[k], bank), heights[k], smoothstep(1.0, 1.5, d))
			shore[k] = maxf(shore[k], 1.0 - smoothstep(0.85, 1.25, d))


## Irregular shoreline: the lake's radius varies with the direction.
func _shape(l: Dictionary, v: Vector2) -> float:
	var a := v.angle()
	var ph: Vector3 = l.ph
	return 1.0 + 0.2 * sin(3.0 * a + ph.x) + 0.1 * sin(5.0 * a + ph.y) + 0.06 * sin(8.0 * a + ph.z)


func is_water(x: float, z: float) -> bool:
	if border_water(x, z) < 0.0 or river_distance(x, z) < 0.0 or in_sea(x, z) or (not moats.is_empty() and _in_moat(x, z) < 0.0):
		return true
	for l in lakes:
		if Vector2(x, z).distance_to(l.center) < float(l.radius) * 1.1:
			return true
	return false


## The water surface's height over a point (zone-local), or NAN on dry land (or ice): where a
## lake's water lies above the ground. In frozen lands the lakes and rivers are ice, the sea
## isn't (it was taken for ice too: the hero walked out along its bed under the water).
func water_level(x: float, z: float) -> float:
	# (the borders' rivers and lakes run too deep and fast to freeze)
	if border_water(x, z) < 3.0:
		var bl := _bwl[_sample(x, z)]
		if bl > height_at(x, z):
			return bl
	var rl := NAN if frozen else river_level(x, z)
	if not is_nan(rl):
		return rl
	if in_sea(x, z):
		return SEA_LEVEL
	if frozen:
		return NAN
	for l in lakes:
		if Vector2(x, z).distance_to(l.center) < float(l.radius) * LAKE_WATER and float(l.level) > height_at(x, z):
			return float(l.level)
	if not moats.is_empty():
		for m in moats:
			if (m.box as Rect2).has_point(Vector2(x, z)) and _moat_sd(m, Vector2(x, z)) < 0.0 and float(m.level) > height_at(x, z):
				return float(m.level)
	return NAN


## Distance from a point to the nearest lake's shore (negative inside a lake).
func lake_distance(x: float, z: float) -> float:
	var best := minf(border_water(x, z), minf(river_distance(x, z), sea_distance(x, z)))
	for l in lakes:
		var v := Vector2(x, z) - Vector2(l.center)
		best = minf(best, v.length() - float(l.radius) * _shape(l, v))
	return best if moats.is_empty() else minf(best, _in_moat(x, z))


func _build_water() -> void:
	if frozen:
		var ice := _ice_material()
		for l in lakes:
			var mi := MeshInstance3D.new()
			mi.mesh = _ice_sheet(l)
			mi.material_override = ice
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(l.center.x, float(l.level), l.center.y)
			mi.name = "Ice"
			add_child(mi)
		return
	var mat := water_material("lake")
	# The lake a river runs into takes its flow on: from its mouth a stream fanning out and
	# slowing over some 20 m, its waves and flecks carried on from the river's (the same
	# coordinates: m along it, m across it), churned white where it comes in (shaders/water).
	var inflow := {}
	for rv in rivers:
		if rv.get("lake", false) and rv.has("lake_i") and int(rv.lake_i) < lakes.size():
			var rf := _river_flow(rv)
			var rp: PackedVector2Array = rv.pts
			var n := rp.size() - 1
			var fl: Vector2 = rf.flows[n]
			var wids: PackedFloat32Array = rv.wids
			var lk: Dictionary = lakes[int(rv.lake_i)]
			var mouth := rp[n] - Vector2(lk.center)
			inflow[int(rv.lake_i)] = [Vector4(mouth.x, mouth.y, fl.normalized().x, fl.normalized().y),
				Vector4(float(rf.alongs[n]), fl.length(), wids[n] * RIBBON,
					1.0 + float(rf.steep[n]))]
	for li in lakes.size():
		var l: Dictionary = lakes[li]
		var mi := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = float(l.radius) * LAKE_WATER
		disc.bottom_radius = float(l.radius) * LAKE_WATER
		disc.height = 0.02
		disc.radial_segments = 48
		disc.cap_bottom = false
		mi.mesh = disc
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# (its top a centimetre under its level: a river runs on over it at that level to where the
		# lake's water takes its flow on, the river's drawn there; over it, the lake's still water
		# cut the river's off at the disc's edge)
		mi.position = Vector3(l.center.x, float(l.level) - 0.02, l.center.y)
		mi.name = "Lake"
		_set_murk(mi, Vector3(l.center.x, 0, l.center.y))
		if inflow.has(li):
			mi.set_instance_shader_parameter("inflow", inflow[li][0])
			mi.set_instance_shader_parameter("inflow2", inflow[li][1])
		add_child(mi)


static func _ice_material() -> StandardMaterial3D:
	var ice := StandardMaterial3D.new()
	ice.albedo_texture = load("res://assets/terrain/ice.png") if ResourceLoader.exists("res://assets/terrain/ice.png") else null
	ice.albedo_color = Color(0.85, 0.92, 1.0)
	ice.uv1_triplanar = true
	ice.uv1_world_triplanar = true
	ice.uv1_scale = Vector3(0.12, 0.12, 0.12)
	ice.roughness = 0.15
	ice.metallic_specular = 0.8
	ice.vertex_color_use_as_albedo = true
	ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice.cull_mode = BaseMaterial3D.CULL_DISABLED
	return ice


## A frozen river's ice: over the terrain's own grid, at the river's level at each sample, fading
## out toward its banks and its end (their distance field: no folds at its bends), into a lake's
## ice, and lying a little over the sea at its mouth.
func _river_ice() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ids := {}                       # sample -> its vertex
	var alpha := {}
	var near := {}                      # sample -> [m from the bank, its level]
	for k: int in _river_touched:
		if _rdist[k] < STEP * 2.0 and _rlevel[k] > -900.0:
			near[k] = [_rdist[k], _rlevel[k]]
	# On into a lake, along the channel dug into its bed (_end_lake; the river's own distances
	# stop at the lake).
	for rv in rivers:
		if rv.get("lake", false):
			var pts: PackedVector2Array = rv.pts
			var n := pts.size()
			var ca := pts[n - 2]
			var cb := pts[n - 1] + (pts[n - 1] - ca).normalized() * 26.0
			var w: float = float(rv.wids[n - 1]) * 1.15
			var lv: float = rv.levels[n - 1]
			var m := Vector2.ONE * (w + STEP * 2.0)
			_each_sample(ca.min(cb) - m, ca.max(cb) + m, func(k: int, p: Vector2):
				var d := _seg_dist(p, ca, cb) - w
				if d < STEP * 2.0 and (not near.has(k) or d < near[k][0]):
					near[k] = [d, lv if not near.has(k) else near[k][1]])
	for k: int in near:
		var p := Vector2(-HALF + (k % N) * STEP, -HALF + (k / N) * STEP)
		var a := smoothstep(ICE_IN, ICE_IN + ICE_FADE, -float(near[k][0]))      # (as the lakes': on the bank's first rise it was cut along the grid)
		for l in lakes:
			var v := p - Vector2(l.center)
			a *= smoothstep(-ICE_IN - ICE_FADE - 3.0, -ICE_IN - ICE_FADE, v.length() - float(l.radius) * _shape(l, v))
		var y := float(near[k][1]) + 0.01
		if not _seas.is_empty():
			y += 0.08 * (1.0 - smoothstep(0.0, 12.0, _coast_sd(p + _crag_origin).x))
		ids[k] = ids.size()
		alpha[k] = a
		st.set_color(Color(1, 1, 1, a))
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(p.x, y, p.y))
	var any := false
	for k: int in ids:
		if k % N == N - 1 or not (ids.has(k + 1) and ids.has(k + N) and ids.has(k + N + 1)):
			continue
		if maxf(maxf(alpha[k], alpha[k + 1]), maxf(alpha[k + N], alpha[k + N + 1])) <= 0.0:
			continue
		any = true
		for q: int in [k, k + 1, k + N, k + 1, k + N + 1, k + N]:
			st.add_index(ids[q])
	if not any:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "River"
	var ice := _ice_material()
	ice.render_priority = 1                # (over the sea's water at its mouth)
	mi.material_override = ice
	add_child(mi)


## A frozen lake's ice: a sheet in the lake's own irregular outline (_shape), its edge ICE_IN m
## inside the flat lake bed and fading out over ICE_FADE m. (A round disc showed only where it
## cut through the rising banks: a blocky edge along the terrain's 2 m grid.)
const ICE_IN := 2.4
const ICE_FADE := 2.2
const ICE_BED := 0.05              ## a frozen lake's or river's bed, m under its ice (one walks on the bed)


func _ice_sheet(l: Dictionary) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 120
	var r := float(l.radius)
	var inner := []
	var outer := []
	for k in n:
		var a := TAU * k / n
		var dir := Vector2(cos(a), sin(a))
		var edge := r * _shape(l, dir) - ICE_IN
		inner.append(dir * maxf(edge - ICE_FADE, 0.5))
		outer.append(dir * maxf(edge, 1.0))
	var white := Color(1, 1, 1, 1)
	var clear := Color(1, 1, 1, 0)
	var put := func(v: Vector2, c: Color) -> void:
		st.set_color(c)
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(v.x, 0.0, v.y))
	for k in n:
		var k2 := (k + 1) % n
		put.call(Vector2.ZERO, white)
		put.call(inner[k], white)
		put.call(inner[k2], white)
		put.call(inner[k], white)
		put.call(outer[k], clear)
		put.call(outer[k2], clear)
		put.call(inner[k], white)
		put.call(outer[k2], clear)
		put.call(inner[k2], white)
	return st.commit()


## What stands round the plaza (Settlement): [x, z, radius]; a road keeps clear of them: the
## inn north of the plaza (the road from the north crossing ran under it), the merchant's
## stall and the merchant, the notice board, the wizard, the gambler, the well, the tanner and
## his hide rack and vats.
const TOWN_KEEP := [[0.0, -30.0, 13.5], [11.0, -17.0, 3.0], [8.0, -18.5, 1.2], [-9.0, -19.0, 3.0],
	[-15.0, -2.0, 1.2], [13.0, 7.0, 1.2], [6.0, -6.0, 2.0], [-12.0, 10.0, 1.2], [-15.0, 12.5, 3.0]]
const PLAZA_EDGE := 12.0           ## m: roads begin on the bare plaza (it is 10-15 m round)


## The way a road leaves the plaza for direction `dir`: the nearest angle (steps of 6°) whose
## first stretch, from the plaza's edge out to 36 m, keeps clear of TOWN_KEEP.
func _road_exit(dir: Vector2, site: Dictionary) -> Vector2:
	if site.has("gate"):
		return site.gate                 # (a castle has the one)
	if not site.friendly:
		return dir
	for k in 31:
		var turn := deg_to_rad(6.0 * ceilf(k / 2.0) * (1.0 if k % 2 == 1 else -1.0))
		var d := dir.rotated(turn)
		var a := d * PLAZA_EDGE
		var b := d * 36.0
		var clear := true
		for kp: Array in TOWN_KEEP:
			var p := Vector2(float(kp[0]), float(kp[1]))
			var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			if p.distance_to(a + (b - a) * t) < float(kp[2]) + ROAD_WIDTH * 0.5 + 1.0:
				clear = false
				break
		if clear:
			if String(site.kind) == "town":
				# (a town's gate every 25° at most: two roads the same way leave by the same one)
				var ways: Array = site.get_or_add("ways", [])
				for w: Vector2 in ways:
					if absf(w.angle_to(d)) < 0.44:
						return w
				ways.append(d)
			return d
	return dir


## The roads: from each crossing to the nearest site that takes travellers in (a friendly one),
## and from every other site to the hub.
func _make_roads(rng: RandomNumberGenerator) -> void:
	roads.clear()
	for cr in crossings:
		var inward := Vector2(-signf(cr.x), 0) if absf(cr.x) >= SIZE / 2 - 0.1 else Vector2(0, -signf(cr.y))
		# (over a border's river: straight over its bridge)
		var straight := 20.0
		for side in 4:
			if borders[side] and borders[side].kind == ZoneBorder.Kind.RIVER and _crossing(side).is_equal_approx(cr):
				straight = 52.0
		var to := 0
		for i in range(1, sites.size()):
			if sites[i].friendly and cr.distance_to(sites[i].pos) < cr.distance_to(sites[to].pos):
				to = i
		# Out of the plaza (from its bare earth, so road and plaza meet) at a way clear of the
		# inn and the plaza's stalls and people, straight out of the settlement, then winding to
		# the crossing; straight out of the crossing for its last 20 m.
		var out := _way_out(to, cr)
		var pts := PackedVector2Array([out[1], cr + inward * straight])
		pts = _wind(pts, rng)
		pts.append(cr)
		pts.insert(0, out[0])
		roads.append(_round_sites(_off_the_sea(pts), 1))
	for i in range(1, sites.size()):
		var a := _way_out(0, sites[i].pos)
		var b := _way_out(i, sites[0].pos)
		var pts := _wind(PackedVector2Array([a[1], b[1]]), rng)
		pts.insert(0, a[0])
		pts.append(b[0])
		roads.append(_round_sites(_off_the_sea(pts), 2))
	if not harbor.is_empty():
		# Down to the harbour: from the plaza to the pier's foot on the shore.
		var out := _way_out(0, harbor.root)
		var root: Vector2 = harbor.root
		var hp := PackedVector2Array([out[0], out[1]])
		var mid := (out[1] + root) * 0.5
		hp.append(mid + (root - mid).orthogonal().normalized() * rng.randf_range(-6.0, 6.0))
		hp.append(root)
		roads.append(hp)


## A road that would run through a settlement or a castle on its way goes round it: every point
## within its level ground pushed out of it, the way round filled in. `ends`: how many of the road's
## ends lie in a settlement (1: its first, 2: both); there its two last points stay.
func _round_sites(pts: PackedVector2Array, ends: int) -> PackedVector2Array:
	var hit := false
	var last := pts.size() - (1 if ends == 2 else 0)
	for s in sites:
		var keep := float(s.flat) + 4.0
		for i in range(1, last - 1):
			hit = hit or _seg_dist(s.pos, pts[i], pts[i + 1]) < keep - 3.0
	if not hit:
		return pts
	var head := pts[0]
	var tail := pts[pts.size() - 1]
	var mid := pts.slice(1, last)
	mid = _resample(mid, 6.0)
	for s in sites:
		var keep := float(s.flat) + 4.0
		var out := PackedVector2Array()
		for i in mid.size():
			var v := mid[i] - Vector2(s.pos)
			if v.length() < keep and i > 0 and (i < mid.size() - 1 or ends == 1):
				v = (v if v.length() > 0.5 else Vector2(0.5, 0)).normalized() * keep
				var was := out[out.size() - 1] - Vector2(s.pos)
				var turn := was.angle_to(v)
				if was.length() < keep + 14.0 and absf(turn) > 0.14:
					var n := ceili(absf(turn) / 0.1)
					for q in range(1, n):
						out.append(Vector2(s.pos) + Vector2.from_angle(was.angle() + turn * q / n) * keep)
				out.append(Vector2(s.pos) + v)
			else:
				out.append(mid[i])
		mid = out
	# (the corners where it meets the circle eased)
	for pass_ in 3:
		var e := mid.duplicate()
		for i in range(1, mid.size() - 1):
			e[i] = (mid[i - 1] + mid[i] * 2.0 + mid[i + 1]) * 0.25
		mid = e
	mid.insert(0, head)
	if ends == 2:
		mid.append(tail)
	return mid


## Site i's end of a road to `to`: [where it begins on the plaza, where it is out of the houses].
func _way_out(i: int, to: Vector2) -> PackedVector2Array:
	var st := sites[i]
	var c: Vector2 = st.pos
	var dir := _road_exit((to - c).normalized(), st)
	return PackedVector2Array([c + dir * (float(st.plaza) + 2.0), c + dir * (float(st.flat) + 2.0)])


static func _wind(pts: PackedVector2Array, rng: RandomNumberGenerator) -> PackedVector2Array:
	for _pass in 4:
		var next := PackedVector2Array()
		for k in pts.size() - 1:
			var a := pts[k]
			var c := pts[k + 1]
			var mid := (a + c) * 0.5
			var side := Vector2(-(c - a).y, (c - a).x).normalized()
			next.append(a)
			next.append(mid + side * rng.randf_range(-0.18, 0.18) * a.distance_to(c))
		next.append(pts[pts.size() - 1])
		pts = next
	return pts


const VILLAGE_R := Palisade.RADIUS
## kind -> [m to its wall, m of level ground, m of bare earth in the middle]
const SITE_SIZE := {"village": [VILLAGE_R, PLAZA_RADIUS + 8.0, 10.0], "town": [112.0, 118.0, 10.0], "castle": [64.0, 72.0, 10.0]}
const SITE_BORDER := 262.0          ## m from the zone's border to a site's wall at least (its mountains' slopes end 230 m in)
const SITE_GAP := 210.0              ## m between two sites' walls at least


## Where the zone's sites are, by its story: the hub off the middle on one side, a "far" one across
## the zone from it, a "side" one beside that line. A harbour's hub stays in the middle (its road and
## pier), and so does the one settlement of a zone without a story.
func _plan_sites(seed: int) -> void:
	sites.clear()
	var story := Stories.data(zone.story if zone else "")
	var want: Array = story.get("sites", [{"kind": "village", "friendly": true, "at": "middle"}])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "sites"])
	var a := rng.randf() * TAU
	for w: Dictionary in want:
		var size: Array = SITE_SIZE[w.kind]
		var reach := HALF - SITE_BORDER - float(size[0])
		var at := Vector2.ZERO
		if sites.is_empty():
			if w.at != "middle" and harbor.is_empty():
				var off := rng.randf_range(0.35, 0.75) * reach if want.size() > 1 else rng.randf_range(0.0, 0.5) * reach
				for k in 24:
					at = Vector2.from_angle(a) * off
					if _site_free(at, float(size[0])):
						break
					a = rng.randf() * TAU
					at = Vector2.ZERO
		else:
			var hub: Vector2 = sites[0].pos
			var best := -INF
			for k in 300:
				var p := Vector2(rng.randf_range(-reach, reach), rng.randf_range(-reach, reach))
				if not _site_free(p, float(size[0])):
					continue
				var gap := INF
				for s in sites:
					gap = minf(gap, p.distance_to(s.pos) - float(s.r) - float(size[0]))
				# (the far one as far off as it goes; the others anywhere with room)
				var score := gap if w.at == "far" else minf(gap, SITE_GAP) * 2.0 - absf(p.distance_to(hub) - 380.0) * 0.3
				if gap < SITE_GAP * 0.6:
					score -= 1000.0
				if score > best:
					best = score
					at = p
			if best < -500.0 or best == -INF:
				continue                        # (no room for it: a zone mostly of sea)
		sites.append({"pos": at, "r": size[0], "flat": size[1], "plaza": size[2], "kind": String(w.kind), "friendly": bool(w.friendly), "own": w})
	# The castles: what each is like (Castle.plan), its one gate toward the hub (the hub's own toward
	# the nearest crossing), its hill or its moat.
	for i in sites.size():
		var s := sites[i]
		if s.kind != "castle":
			continue
		var to := sites[0].pos as Vector2
		if i == 0:
			to = Vector2(s.pos) + Vector2(0, 1)
			for cr in crossings:
				if to.distance_to(s.pos) < 2.0 or cr.distance_to(s.pos) < to.distance_to(s.pos):
					to = cr
		var dir := (to - Vector2(s.pos)).normalized()
		if s.friendly:
			dir = _road_exit(dir, s)
		s["gate"] = dir
		s["plan"] = Castle.plan(hash([seed, "castle", i]), zone.type if zone else "grassland", dir, s.friendly, s.get("own", {}))
		s["rise"] = s.plan.rise
		if s.plan.place == "moat":
			s["flat"] = 86.0


func _site_free(p: Vector2, r: float) -> bool:
	return _seas.is_empty() or _coast_sd(p + _crag_origin).x > r + 70.0


## m from the nearest site, counted as from a village's middle (a bigger one's wall further out);
## `friendly`: of those that take the hero in only.
func town_d(x: float, z: float, friendly := false) -> float:
	var best := INF
	for s in sites:
		if friendly and not s.friendly:
			continue
		best = minf(best, Vector2(x, z).distance_to(s.pos) - float(s.r) + VILLAGE_R)
	return best


## Whether no tree grows at a place: in a settlement, or on its wall's line.
func in_town(x: float, z: float) -> bool:
	for s in sites:
		var d := Vector2(x, z).distance_to(s.pos)
		if String(s.kind) == "village":
			if d < PLAZA_RADIUS + 18.0 or absf(d - float(s.r)) < 3.5:
				return true
		elif d < float(s.r) + 8.0:
			return true
	return false


## Whether no grass grows there: a village's plaza, all of a town or castle.
func trodden(x: float, z: float) -> bool:
	for s in sites:
		if Vector2(x, z).distance_to(s.pos) < (PLAZA_RADIUS if String(s.kind) == "village" else float(s.r) + 1.0):
			return true
	return false


## The nearest site to a place.
func site_near(x: float, z: float) -> Dictionary:
	var best := INF
	var out := {}
	for s in sites:
		var d := Vector2(x, z).distance_to(s.pos) - float(s.r)
		if d < best:
			best = d
			out = s
	return out


func hub() -> Vector2:
	return sites[0].pos if not sites.is_empty() else Vector2.ZERO


## The way from a place to the hub, as a model's yaw (its front, +Z, toward the town).
func to_hub(x: float, z: float) -> float:
	return atan2(hub().x - x, hub().y - z)


## A road that winds into the sea or right along its edge (nearer the shore than SEA_NEAR) bent
## inland there, to SEA_KEEP from it, and eased into its course on both sides; any other as it is.
const SEA_NEAR := 24.0
const SEA_KEEP := 42.0


func _off_the_sea(pts: PackedVector2Array) -> PackedVector2Array:
	if _seas.is_empty():
		return pts
	var fine := _resample(pts, 8.0)
	var near := false
	for p in fine:
		near = near or _coast_sd(p + _crag_origin).x < SEA_NEAR
	if not near:
		return pts
	var last := fine.size() - 1
	for pass_i in 60:
		for i in range(1, last):
			var w := fine[i] + _crag_origin
			var sd := _coast_sd(w).x
			if sd < SEA_KEEP:
				# (inland: the way the distance from the shore grows)
				var up := Vector2(_coast_sd(w + Vector2(6, 0)).x - _coast_sd(w - Vector2(6, 0)).x, _coast_sd(w + Vector2(0, 6)).x - _coast_sd(w - Vector2(0, 6)).x)
				fine[i] += up.normalized() * minf(SEA_KEEP - sd, 10.0)
		var eased := fine.duplicate()
		for i in range(4, last - 3):                      # (its ends stay straight: the plaza, the pass)
			eased[i] = (fine[i - 1] + fine[i] * 2.0 + fine[i + 1]) * 0.25
		fine = eased
	return fine


## The roads' slopes made gentle (before the rivers and ridges, which mind the roads themselves):
## the land's hills and the coast's cliff tops rise as they like, and a road ran 11 m up a cliff
## top within 20 m and down again behind it. Each road gets a height along it that climbs at most
## ROAD_GRADE, mostly by going lower through a hill, a little by filling a dip; the ground beside
## it goes along and fades back to its own height the further out the more was moved. Its course
## stays. Nothing moves at the plaza, on the border (both lands meet there) and on the shore.
const ROAD_GRADE := 0.1
const GRADE_FILL := 0.25             ## 0: hills cut through only .. 1: dips filled only

func _grade_roads() -> void:
	# Per sample: the change of the road points near it, the nearest counting by far the most (so
	# at a step the cut above doesn't pull the ground below it down too), and their weights.
	var sum := PackedFloat32Array()
	var weight := PackedFloat32Array()
	sum.resize(N * N)
	weight.resize(N * N)
	var any := false
	for r in roads.size() - (0 if harbor.is_empty() else 1):          # (not the one down to the pier)
		var pts := _resample(roads[r], 2.0)
		var n := pts.size()
		var own := PackedFloat32Array()
		var at := PackedFloat32Array([0.0])                             # m along it
		for i in n:
			own.append(height_at(pts[i].x, pts[i].y))
			if i > 0:
				at.append(at[i - 1] + pts[i].distance_to(pts[i - 1]))
		var lo := own.duplicate()
		var hi := own.duplicate()
		for i in range(1, n):
			lo[i] = minf(lo[i], lo[i - 1] + (at[i] - at[i - 1]) * ROAD_GRADE)
			hi[i] = maxf(hi[i], hi[i - 1] - (at[i] - at[i - 1]) * ROAD_GRADE)
		for i in range(n - 2, -1, -1):
			lo[i] = minf(lo[i], lo[i + 1] + (at[i + 1] - at[i]) * ROAD_GRADE)
			hi[i] = maxf(hi[i], hi[i + 1] - (at[i + 1] - at[i]) * ROAD_GRADE)
		var flat := ROAD_WIDTH * 0.5 + 1.5
		var by := PackedFloat32Array()
		var out := PackedFloat32Array()                                  # how far out the ground moves
		for i in n:
			by.append(lerpf(lo[i], hi[i], GRADE_FILL) - own[i])
			out.append(flat + 4.0 + absf(by[i]) * 3.2 if absf(by[i]) > 0.05 else 0.0)
		for i in n:
			var near := 0.0
			for m in range(maxi(0, i - 20), mini(n, i + 21), 2):
				near = maxf(near, out[m])
			if near <= 0.0:
				continue
			any = true
			var c := pts[i]
			var v := by[i]
			var reach := maxf(out[i], flat + 4.0)
			_each_sample(c - Vector2(near, near), c + Vector2(near, near), func(k: int, p: Vector2):
				var d2 := p.distance_squared_to(c)
				var w := 1.0 / ((d2 + 1.0) * (d2 + 1.0))
				weight[k] += w
				sum[k] += w * v * (1.0 - smoothstep(flat, reach, sqrt(d2))))
	if not any:
		return
	for j in N:
		for i in N:
			var k := j * N + i
			if sum[k] == 0.0:
				continue
			var by := sum[k] / weight[k]
			var p := Vector2(-HALF + i * STEP, -HALF + j * STEP)
			for s in sites:
				by *= smoothstep(float(s.flat), float(s.flat) + 22.0, p.distance_to(s.pos))
			by *= smoothstep(4.0, 60.0, HALF - maxf(absf(p.x), absf(p.y)))
			if not _coast.is_empty():
				by *= smoothstep(4.0, 20.0, _coast[k])
				if by < 0.0:                                                 # (never down to the sea)
					by = minf(0.0, maxf(by, SEA_LEVEL + 1.2 - heights[k]))
			heights[k] += by


## Per sample the distance to the nearest road, INF further than ROAD_FIELD m from any (what the ground
## does by a road ends before that). Each stretch visits only the samples near it: every sample
## measured against every stretch was the most of a zone's making.
const ROAD_FIELD := 72.0
func _road_field() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(N * N)
	out.fill(INF)
	for pts in roads:
		for q in pts.size() - 1:
			var a := pts[q]
			var ab := pts[q + 1] - a
			var len2 := ab.length_squared()
			var lo := a.min(pts[q + 1]) - Vector2(ROAD_FIELD, ROAD_FIELD)
			var hi := a.max(pts[q + 1]) + Vector2(ROAD_FIELD, ROAD_FIELD)
			var i0 := clampi(floori((lo.x + HALF) / STEP), 0, N - 1)
			var i1 := clampi(ceili((hi.x + HALF) / STEP), 0, N - 1)
			for j in range(clampi(floori((lo.y + HALF) / STEP), 0, N - 1), clampi(ceili((hi.y + HALF) / STEP), 0, N - 1) + 1):
				for i in range(i0, i1 + 1):
					var p := Vector2(-HALF + i * STEP, -HALF + j * STEP)
					var d := p.distance_to(a + ab * clampf((p - a).dot(ab) / len2, 0.0, 1.0))
					if d < out[j * N + i] and d < ROAD_FIELD:
						out[j * N + i] = d
	return out


func _road_distance(p: Vector2) -> float:
	var best := INF
	for pts in roads:
		for k in pts.size() - 1:
			var a := pts[k]
			var b := pts[k + 1]
			var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			best = minf(best, p.distance_to(a + (b - a) * t))
	return best


func road_distance(x: float, z: float) -> float:
	return _road_distance(Vector2(x, z))


## Terrain height at world position (bilinear).
func height_at(x: float, z: float) -> float:
	var fx := clampf((x + SIZE / 2) / STEP, 0.0, N - 1.001)
	var fz := clampf((z + SIZE / 2) / STEP, 0.0, N - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var h00 := heights[j * N + i]
	var h10 := heights[j * N + i + 1]
	var h01 := heights[(j + 1) * N + i]
	var h11 := heights[(j + 1) * N + i + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func normal_at(x: float, z: float) -> Vector3:
	var hl := height_at(x - STEP, z)
	var hr := height_at(x + STEP, z)
	var hd := height_at(x, z - STEP)
	var hu := height_at(x, z + STEP)
	return Vector3(hl - hr, 2.0 * STEP, hd - hu).normalized()


static var _noise_tex: ImageTexture


## One tileable noise for all zones (the terrain shader's variety). Red: the noise; green: the
## same noise six times smaller, tiled (read with the red at one scale, it gives the fine grit
## a texture read of its own used to cost).
static func _noise() -> ImageTexture:
	if _noise_tex == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.012
		n.fractal_octaves = 4
		const S := 516                       # 6 x 86
		var img := n.get_seamless_image(S, S)
		img.convert(Image.FORMAT_L8)
		var small := img.duplicate() as Image
		small.resize(S / 6, S / 6, Image.INTERPOLATE_CUBIC)
		var a := img.get_data()
		var b := small.get_data()
		var rg := PackedByteArray()
		rg.resize(S * S * 2)
		var w := S / 6
		for y in S:
			var row := (y % w) * w
			for x in S:
				var i := y * S + x
				rg[i * 2] = a[i]
				rg[i * 2 + 1] = b[row + x % w]
		var out := Image.create_from_data(S, S, false, Image.FORMAT_RG8, rg)
		out.generate_mipmaps()
		_noise_tex = ImageTexture.create_from_image(out)
	return _noise_tex


## The ground's small lumps: a seamless normal map of noise (shaders/terrain: bump_tex), one
## for every zone.
static var _bump_tex: NoiseTexture2D
static func bump_texture() -> NoiseTexture2D:
	if _bump_tex == null:
		_bump_tex = NoiseTexture2D.new()
		_bump_tex.width = 256
		_bump_tex.height = 256
		_bump_tex.seamless = true
		_bump_tex.as_normal_map = true
		_bump_tex.bump_strength = 6.0
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.02
		fn.fractal_octaves = 3
		_bump_tex.noise = fn
	return _bump_tex


func _build_material() -> void:
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/terrain.gdshader")
	var g: Dictionary = zone.info.ground if zone else {"grass": "res://assets/terrain/grass.png", "dirt": "res://assets/terrain/dirt.png", "rock": "res://assets/terrain/rock.png"}
	for k in ["grass", "dirt"]:
		var path: String = g[k] if ResourceLoader.exists(g[k]) else "res://assets/terrain/%s.png" % k
		material.set_shader_parameter(k + "_tex", load(path))
		if k == "grass":
			material.set_shader_parameter("grass_tex_plain", load(path))
	material.set_shader_parameter("snow", float(zone.info.get("snow", 0.0)) if zone else 0.0)
	var top: String = g.get("rock_top", g.rock)
	material.set_shader_parameter("rock_arr", _rock_textures())
	material.set_shader_parameter("rock_kind", rock_kind(g.rock))
	material.set_shader_parameter("rock_top_tex", load(top if ResourceLoader.exists(top) else g.rock))
	material.set_shader_parameter("noise_tex", _noise())
	material.set_shader_parameter("bump_tex", bump_texture())
	material.set_shader_parameter("soil_tex", load("res://assets/terrain/dirt.png"))
	material.set_shader_parameter("sand_tex", load(g.get("sand", "res://assets/terrain/sand.png")))
	if zone and zone.type == "ocean":
		# A sea zone's beaches and islands: the sand of the land the sea lies in (the North's grey).
		var land: Dictionary = ZoneTypes.TYPES[ZoneTypes.land_type_at(zone.cell, Game.seed)].ground
		g = g.duplicate()           # (the zone type's own stays as it is)
		for k in ["sand", "shore_tint", "shore_base", "shore_detail"]:
			if land.has(k):
				g[k] = land[k]
		material.set_shader_parameter("sand_tex", load(g.get("sand", "res://assets/terrain/sand.png")))
	if g.has("shore_tint"):
		var st: Color = g.shore_tint
		material.set_shader_parameter("shore_tint", Vector3(st.r, st.g, st.b))
		material.set_shader_parameter("shore_base", g.shore_base)
		material.set_shader_parameter("shore_detail", g.shore_detail)
	material.set_shader_parameter("bare", float(zone.info.get("bare", 0.5)) if zone else 0.5)
	material.set_shader_parameter("snow_line", float(zone.info.get("snow_line", 1000.0)) if zone else 1000.0)
	material.set_shader_parameter("rock_tint", zone.info.get("rock_tint", Color.WHITE) if zone else Color.WHITE)
	if zone and zone.info.has("road_tint"):
		var rt: Color = zone.info.road_tint          # rgb: tint, a: saturation kept
		material.set_shader_parameter("road_tint", Vector3(rt.r, rt.g, rt.b))
		material.set_shader_parameter("road_sat", rt.a)
	if String(g.dirt).ends_with("road_dirt.png"):
		material.set_shader_parameter("dirt_tile", 2.6)            # (tools/textures/road_dirt.py: METRES, its height in the alpha)
		material.set_shader_parameter("road_relief", 0.028)
	if zone and zone.info.get("road_stones", false):
		material.set_shader_parameter("road_stones", Vector2(1.0, 0.4))     # (shaders/terrain: paving)
	material.set_shader_parameter("rock_moss", zone.info.get("rock_moss", Color(0, 0, 0, 0)) if zone else Color(0, 0, 0, 0))
	if zone and zone.info.has("grass_tint"):
		material.set_shader_parameter("grass_tint", zone.info.grass_tint)
	if zone and float(zone.info.get("snow", 0.0)) > 0.5:
		material.set_shader_parameter("grass_tile", 7.0)   # snow drifts are large
	if zone and zone.type != "ocean":
		# The lands behind the borders (seam).
		var tints := PackedVector4Array()
		var looks := PackedVector4Array()
		var rocks := PackedVector3Array()
		var mosses := PackedVector4Array()
		var ways := PackedVector4Array()
		var shores := PackedVector4Array()
		var lands := PackedVector4Array()
		var cliffs := PackedFloat32Array()
		for side in 4:
			var info: Dictionary = zone.info
			if borders[side]:
				info = ZoneTypes.TYPES[borders[side].lands[1 if side == 0 or side == 2 else 0]]
			var g2: Dictionary = info.ground
			var sc: Color = g2.get("shore_tint", Color(0.98, 0.9, 0.74))
			shores.append(Vector4(sc.r, sc.g, sc.b, float(g2.get("shore_base", 0.6))))
			var paved_: bool = info.get("road_stones", false)
			cliffs.append(-1.0 if g2.rock == zone.info.ground.rock else rock_kind(g2.rock))
			var same: bool = g2.dirt == zone.info.ground.dirt and paved_ == bool(zone.info.get("road_stones", false))
			lands.append(Vector4(float(LAND_TEX.find(g2.get("sand", LAND_TEX[4]))), float(g2.get("shore_detail", 0.45)),
				-2.0 if same else (-1.0 if paved_ else float(maxi(LAND_TEX.find(g2.dirt), 0))), 2.6 if g2.dirt == LAND_TEX[0] else 1.6))
			var path: String = info.ground.grass
			material.set_shader_parameter("near%d_tex" % side, load(path if ResourceLoader.exists(path) else "res://assets/terrain/grass.png"))
			var gt: Color = info.get("grass_tint", Color(1, 1, 1, 0))
			var rk: Color = info.get("rock_tint", Color.WHITE)
			var mo: Color = info.get("rock_moss", Color(0, 0, 0, 0))
			var sn := float(info.get("snow", 0.0))
			tints.append(Vector4(gt.r, gt.g, gt.b, gt.a))
			looks.append(Vector4(sn, float(info.get("bare", 0.5)), 7.0 if sn > 0.5 else 2.2, float(info.get("snow_line", 1000.0))))
			rk = rk.srgb_to_linear()                    # (rock_tint is a source_color, these are not)
			rocks.append(Vector3(rk.r, rk.g, rk.b))
			mosses.append(Vector4(mo.r, mo.g, mo.b, mo.a))
			var rt: Color = info.get("road_tint", Color(0.66, 0.56, 0.44, 0.5))
			ways.append(Vector4(rt.r, rt.g, rt.b, rt.a))
		material.set_shader_parameter("near_tint", tints)
		material.set_shader_parameter("near_look", looks)
		material.set_shader_parameter("near_rock", rocks)
		material.set_shader_parameter("near_moss", mosses)
		material.set_shader_parameter("near_road", ways)
		material.set_shader_parameter("near_shore", shores)
		material.set_shader_parameter("near_land", lands)
		material.set_shader_parameter("near_cliff", cliffs)
		material.set_shader_parameter("land_tex", _land_textures())


## The roads', shores' and rocks' textures of every land in one array (shaders/terrain: land_tex), for the
## other land's road and shore behind a border.
const LAND_TEX := ["res://assets/terrain/road_dirt.png", "res://assets/terrain/med_path.png", "res://assets/terrain/unholy_path.png",
	"res://assets/terrain/undead_path.png", "res://assets/terrain/sand.png", "res://assets/terrain/dirt.png"]
static var _land_tex: Texture2DArray
## The mountains' rock (tools/textures/rock_faces.py): ledges and massive rock, grey, then the deserts' red.
const ROCK_TEX := ["res://assets/terrain/rock_ledges.png", "res://assets/terrain/rock_massive.png",
	"res://assets/terrain/desert_ledges.png", "res://assets/terrain/desert_massive.png"]
static var _rock_tex: Texture2DArray


## A land's rock (its ground.rock): the first of its two layers in rock_arr.
static func rock_kind(rock: String) -> float:
	return 2.0 if rock.ends_with("desertrock.png") else 0.0


static func _rock_textures() -> Texture2DArray:
	if _rock_tex == null:
		_rock_tex = _texture_array(ROCK_TEX)
	return _rock_tex


static func _land_textures() -> Texture2DArray:
	if _land_tex == null:
		_land_tex = _texture_array(LAND_TEX)
	return _land_tex


static func _texture_array(paths: Array) -> Texture2DArray:
	var imgs: Array[Image] = []
	for path: String in paths:
		var im: Image = (load(path) as Texture2D).get_image()
		if im == null:
			return null                       # (headless)
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		if im.get_width() != 1024 or im.get_height() != 1024:
			im.resize(1024, 1024)
		im.generate_mipmaps()
		imgs.append(im)
	var arr := Texture2DArray.new()
	arr.create_from_images(imgs)
	return arr


## m from the edge between this land's ground and the other's behind the nearest border, + on this
## one's (INF: the same land, or none near). The edge winds round the border's line in tongues and
## patches, wide in a forest; the same noise the other way round on the other side: both zones agree.
const SEAM := 64.0
var _seam_n: FastNoiseLite
func seam(x: float, z: float) -> float:
	var in_ := HALF - maxf(absf(x), absf(z))
	if in_ > SEAM or zone == null:
		return INF
	var side := (0 if x > 0.0 else 1) if absf(x) > absf(z) else (2 if z > 0.0 else 3)
	var bd := borders[side]
	if bd == null or bd.lands[0] == bd.lands[1]:
		return INF
	if _seam_n == null:
		_seam_n = FastNoiseLite.new()
		_seam_n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_seam_n.seed = 77
		_seam_n.frequency = 1.0 / 54.0
		_seam_n.fractal_octaves = 4
		_seam_n.fractal_gain = 0.6
	var s := z if side < 2 else x
	var a := ZoneBorder.at(s)
	# (a river hides it: there it keeps to the water)
	var wide := lerpf(lerpf(34.0, 44.0, clampf(bd.wood[a] / 30.0, 0.0, 1.0)), 8.0, clampf(bd.wid[a] / 8.0, 0.0, 1.0)) * smoothstep(0.0, 50.0, HALF - absf(s))
	var n := _seam_n.get_noise_2d(x + zone.position.x, z + zone.position.z) * wide
	return in_ + (-n if side == 0 or side == 2 else n)


## Per sample, the level of the lake or river beside it (or -1e4): its banks come out wet just
## over the water (shaders/terrain); the sea's wash wets its beach from the shore distance.
func _inland_levels() -> PackedFloat32Array:
	var lv := PackedFloat32Array()
	lv.resize(N * N)
	lv.fill(-1e4)
	if frozen:
		for k in _bwd.size():
			if _bwd[k] < 9.0:
				lv[k] = _bwl[k] - maxf(_bwd[k] - 4.0, 0.0) * 0.6
		return lv
	# (fading out short of where the river's and the lakes' samples end: flat ground about the
	# water's level beside them came out wet to that edge, a staircase along the grid)
	for k: int in _river_touched:
		var wl := _rwl[k]
		var q := (_rdist[k] + wl) / maxf(wl, 0.1)
		if _rdist[k] < 900.0 and q < 1.9:
			lv[k] = _rlevel[k] - maxf(q - 1.4, 0.0) * 3.0
	for k in _bwd.size():
		if _bwd[k] < 9.0:
			lv[k] = _bwl[k] - maxf(_bwd[k] - 4.0, 0.0) * 0.6
	for l in lakes:
		var c: Vector2 = l.center
		var r := float(l.radius) * 1.6
		# (a loop of its own: a lambda would write to its own copy of the array)
		for j in range(clampi(int((c.y - r + HALF) / STEP), 0, N - 1), clampi(int((c.y + r + HALF) / STEP) + 1, 0, N - 1) + 1):
			for i in range(clampi(int((c.x - r + HALF) / STEP), 0, N - 1), clampi(int((c.x + r + HALF) / STEP) + 1, 0, N - 1) + 1):
				var dl := Vector2(-HALF + i * STEP, -HALF + j * STEP).distance_to(c) / float(l.radius)
				if dl < 1.6:
					lv[j * N + i] = maxf(lv[j * N + i], float(l.level) - maxf(dl - 1.3, 0.0) * 5.0)
	return lv


## How lush the meadow grows at a sample (0..1, 0.5 on even ground): more in hollows, less on
## ridges (the ground 6 m round against its own height). The terrain's vertex colour alpha and
## the dense grass on it (Clutter), both through shaders/meadow.
func _lush(i: int, j: int) -> float:
	var h := heights[j * N + i]
	var around := heights[j * N + mini(i + 3, N - 1)] + heights[j * N + maxi(i - 3, 0)] \
		+ heights[mini(j + 3, N - 1) * N + i] + heights[maxi(j - 3, 0) * N + i]
	return clampf(0.5 + (around * 0.25 - h) * 0.8, 0.0, 1.0)


## The same at a point (zone-local).
func lush_at(x: float, z: float) -> float:
	var i := clampi(roundi((x + SIZE / 2) / STEP), 0, N - 1)
	var j := clampi(roundi((z + SIZE / 2) / STEP), 0, N - 1)
	return _lush(i, j)


func _build_meshes() -> void:
	var chunks := (N - 1) / CHUNK
	var inland := _inland_levels()
	var has_coast := not _coast.is_empty()
	for cj in chunks:
		for ci in chunks:
			if (cj * chunks + ci) % 24 == 23:
				Zone.breathe(true)             # (each chunk a new mesh: a few at a time to the GPU)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for j in range(cj * CHUNK, cj * CHUNK + CHUNK + 1):
				for i in range(ci * CHUNK, ci * CHUNK + CHUNK + 1):
					var x := -SIZE / 2 + i * STEP
					var z := -SIZE / 2 + j * STEP
					st.set_color(Color(dirt[j * N + i], shore[j * N + i], _ash(x, z), _lush(i, j)))
					st.set_uv(Vector2(road_in[j * N + i] + ROAD_IN_BASE, clampf(seam(x, z), -14.0, 14.0) + 20.0))
					st.set_uv2(Vector2(_coast[j * N + i] if has_coast else 1e4, inland[j * N + i]))
					st.set_normal(normal_at(x, z))
					st.add_vertex(Vector3(x, heights[j * N + i], z))
			var w := CHUNK + 1
			for j in CHUNK:
				for i in CHUNK:
					var a := j * w + i
					st.add_index(a)
					st.add_index(a + 1)
					st.add_index(a + w)
					st.add_index(a + 1)
					st.add_index(a + w + 1)
					st.add_index(a + w)
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = material
			mi.name = "Chunk_%d_%d" % [ci, cj]
			add_child(mi)


## The zone's border: along each side an invisible wall for the monsters (FOE_LAYER: they keep to
## their zone), open for BORDER_GAP m round each crossing where the road leads through. The hero is
## stopped only by what stands there: the same wall up in a mountain range, a dense forest's
## thickets (solid WOOD_WALL m deep). A river he may swim, if he can.
const BORDER_GAP := 14.0
const BORDER_LAYER := 16
const FOE_LAYER := 64
const WOOD_WALL := 4.5
const WOOD_GAP := 6.0                ## m each side of the road left open between the thickets
## Things that stop walking but not sight (gravestones, iron fences): the hero and monsters
## collide with it, line of sight (collision layer 1) passes over and through.
const LOW_LAYER := 32


func _build_border(hero: StaticBody3D, foes: StaticBody3D) -> void:
	# Behind the corners' cliffs, all round (should anyone get up there).
	for c in massifs:
		const PARTS := 8
		var r := ZoneBorder.RING - 16.0
		var a0 := (-c).angle() - PI / 4.0
		for k in PARTS:
			for body: StaticBody3D in [hero, foes]:
				var cs := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(1.0, 400.0, r * PI / 2.0 / PARTS + 1.0)
				cs.shape = box
				var dir := Vector2.from_angle(a0 + PI / 2.0 * (k + 0.5) / PARTS)
				cs.position = Vector3(c.x + dir.x * r, 100.0, c.y + dir.y * r)
				cs.rotation.y = -dir.angle()
				body.add_child(cs)
	for side in 4:
		var bd := borders[side]
		var out := Vector2(SIDES[side])
		var put := func(body: StaticBody3D, from: float, to: float, deep: float) -> void:
			if to - from < 0.5:
				return
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(deep, 400.0, to - from) if side < 2 else Vector3(to - from, 400.0, deep)
			cs.shape = box
			var c := out * (HALF - deep * 0.5) + Vector2(absf(out.y), absf(out.x)) * (from + to) * 0.5
			cs.position = Vector3(c.x, 100.0, c.y)
			body.add_child(cs)
		if bd == null:
			put.call(hero, -HALF, HALF, 1.0)
			put.call(foes, -HALF, HALF, 1.0)
			continue
		put.call(foes, -HALF, bd.cross - BORDER_GAP, 1.0)
		put.call(foes, bd.cross + BORDER_GAP, HALF, 1.0)
		# Runs of samples with the same thing in the way: 1 mountains, 2 thickets.
		var was := 0
		var from := 0
		for i in N + 1:
			var what := 0
			if i < N:
				var s := -HALF + i * STEP
				if bd.wood[i] > 12.0:
					what = 2 if absf(s - bd.cross) >= WOOD_GAP else 0
				elif bd.mtn[i] > 0.35 and bd.wid[i] <= 0.0:      # (a river: he may swim it)
					what = 1 if absf(s - bd.cross) >= BORDER_GAP else 0
			if what != was or i == N:
				if was > 0:
					put.call(hero, -HALF + from * STEP, -HALF + mini(i, N - 1) * STEP, WOOD_WALL if was == 2 else 1.0)
				from = i
				was = what


func _build_collision() -> void:
	# In COLL_TILES x COLL_TILES heightmaps (sharing their edge rows), a few at a time: the zone's
	# whole heightmap in one (673 x 673 samples) the physics took on the main thread in one frame
	# of 100+ ms.
	_build_sea_wall()
	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	var q := (N - 1) / COLL_TILES                 # quads per tile side
	for tj in COLL_TILES:
		for ti in COLL_TILES:
			if (tj * COLL_TILES + ti) % 8 == 7:
				Zone.breathe(true)
			var data := PackedFloat32Array()
			data.resize((q + 1) * (q + 1))
			for j in q + 1:
				for i in q + 1:
					data[j * (q + 1) + i] = heights[(tj * q + j) * N + ti * q + i]
			var shape := HeightMapShape3D.new()
			shape.map_width = q + 1
			shape.map_depth = q + 1
			shape.map_data = data
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.scale = Vector3(STEP, 1.0, STEP)
			cs.position = Vector3(-HALF + (ti * q + q * 0.5) * STEP, 0.0, -HALF + (tj * q + q * 0.5) * STEP)
			body.add_child(cs)
	add_child(body)
	# The border's wall on its own layer (BORDER_LAYER): the hero and monsters stop at it, the
	# camera's arm doesn't (it would be pushed about near the border).
	var wall := StaticBody3D.new()
	wall.name = "BorderWall"
	wall.collision_layer = BORDER_LAYER
	wall.collision_mask = 0
	var foes := StaticBody3D.new()
	foes.name = "FoeWall"
	foes.collision_layer = FOE_LAYER
	foes.collision_mask = 0
	_build_border(wall, foes)
	add_child(wall)
	add_child(foes)


# --- the zone's landscape ----------------------------------------------------------------

static var water_debug := 0           ## test (--water-debug N): shaders/water debug_view
static var mouths_only := false        ## test (--mouth-survey): compute stops early in zones whose river ends in no lake
static var force_feature := ""       ## test (--feature ridge|river|volcano|none): every zone gets it
const INTRUDE := 200.0               ## m the rim reaches in at most (its spurs)
const FEATURE_SAFE := 170.0          ## m round the settlement kept clear of ridges and rivers
## Per zone type: chances of a ridge, a river, a volcano (the rest: none of them).
const FEATURES := {
	"grassland": [0.35, 0.45, 0.0], "north": [0.5, 0.25, 0.0], "desert": [0.45, 0.15, 0.0],
	"ancient": [0.3, 0.45, 0.0], "mediterranean": [0.25, 0.2, 0.4], "unholy": [0.45, 0.2, 0.0], "undead": [0.4, 0.25, 0.0],
}


func _plan_features(rng: RandomNumberGenerator, ztype: String) -> void:
	ridges.clear()
	rivers.clear()
	volcano = {}
	_rdist = PackedFloat32Array()
	var w: Array = FEATURES.get(ztype, FEATURES.grassland)
	var r := rng.randf()
	if force_feature != "":
		r = {"ridge": 0.0, "river": float(w[0]) + 0.0001, "volcano": float(w[0]) + float(w[1]) + 0.0001, "none": 2.0}.get(force_feature, r)
		if force_feature == "volcano":
			w = [w[0], w[1], 1.0]
	if r < float(w[0]):
		_plan_ridge(rng)
	elif r < float(w[0]) + float(w[1]):
		_plan_river(rng)
	elif r < float(w[0]) + float(w[1]) + float(w[2]):
		_plan_volcano(rng)


## A point on side `side` (0 +x, 1 -x, 2 +z, 3 -z), `inset` m in from the border, at `along`.
func _side_point(side: int, along: float, inset: float) -> Vector2:
	var e := HALF - inset
	match side:
		0:
			return Vector2(e, along)
		1:
			return Vector2(-e, along)
		2:
			return Vector2(along, e)
	return Vector2(along, -e)


## A winding line from a to b (midpoint displacement), kept FEATURE_SAFE m off the settlement.
func _wander(rng: RandomNumberGenerator, a: Vector2, b: Vector2, sway: float) -> PackedVector2Array:
	var pts := PackedVector2Array([a, b])
	for level in 4:
		var next := PackedVector2Array()
		for k in pts.size() - 1:
			var p := pts[k]
			var q := pts[k + 1]
			next.append(p)
			var m := (p + q) * 0.5
			var side := (q - p).orthogonal().normalized()
			m += side * rng.randf_range(-sway, sway) * p.distance_to(q)
			for s in sites:
				var keep := FEATURE_SAFE + float(s.r) - VILLAGE_R
				if m.distance_to(s.pos) < keep:
					m = s.pos + (m - s.pos).normalized() * keep
			next.append(m)
		next.append(pts[pts.size() - 1])
		pts = next
	return pts


## m from the line a-b to the nearest site, counted as from a village's middle.
func _sites_near(a: Vector2, b: Vector2) -> float:
	var best := INF
	for s in sites:
		best = minf(best, _seg_dist(s.pos, a, b) - float(s.r) + VILLAGE_R)
	return best


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var t := clampf((p - a).dot(b - a) / maxf((b - a).length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + (b - a) * t)


static func _line_dist(p: Vector2, pts: PackedVector2Array) -> float:
	var best := INF
	for k in pts.size() - 1:
		best = minf(best, _seg_dist(p, pts[k], pts[k + 1]))
	return best


## A mountain ridge: from one side across the zone to another (or most of the way: a spur),
## never through the settlement; the roads cross it at passes.
func _plan_ridge(rng: RandomNumberGenerator) -> void:
	var lands: Array[int] = []
	for k in 4:
		if _land_sides[k]:
			lands.append(k)
	for tries in 30:
		var sa := rng.randi() % 4
		var sb := (sa + 1 + rng.randi() % 3) % 4
		if not _land_sides[sa]:
			sa = lands[rng.randi() % lands.size()]
		var a := _side_point(sa, rng.randf_range(-HALF * 0.75, HALF * 0.75), 30.0)
		var b := _side_point(sb, rng.randf_range(-HALF * 0.75, HALF * 0.75), 30.0)
		if not _land_sides[sb] or rng.randf() < 0.35:
			b = a.lerp(b, rng.randf_range(0.55, 0.75))          # a spur that stops in the open
		if _sites_near(a, b) < FEATURE_SAFE + 40.0:
			continue
		ridges.append({"pts": _wander(rng, a, b, 0.18), "height": rng.randf_range(45.0, 75.0), "width": rng.randf_range(45.0, 70.0)})
		return


## A river: from the mountains on one side, winding, never through the settlement, down to the
## sea when the zone has a coast (its mouth a little out in it), else into a lake out in the
## open (_carve_lakes makes it); shallow enough to wade (fords where roads cross, and bridges).
func _plan_river(rng: RandomNumberGenerator) -> void:
	var lands: Array[int] = []
	var seas: Array[int] = []
	for k in 4:
		if _land_sides[k]:
			lands.append(k)
		else:
			seas.append(k)
	for tries in 40:
		var sa: int = lands[rng.randi() % lands.size()]
		var a := _side_point(sa, rng.randf_range(-HALF * 0.7, HALF * 0.7), 70.0)
		if borders[sa] and borders[sa].mtn[ZoneBorder.at(a.y if sa < 2 else a.x)] < 0.6:
			continue                           # (no mountains there to come from)
		if not _seas.is_empty() and _coast_sd(a + _crag_origin).x < 160.0:
			continue                           # (its spring in the mountains, not by the sea)
		var b: Vector2
		var to_lake := seas.is_empty()
		if not to_lake:
			# To the shore across the zone from a point on the sea's side, a little out to sea.
			var sb: int = seas[rng.randi() % seas.size()]
			var e := _side_point(sb, rng.randf_range(-HALF * 0.6, HALF * 0.6), 0.0)
			var inward := Vector2(-signf(e.x), 0) if absf(e.x) >= HALF - 0.1 else Vector2(0, -signf(e.y))
			var t := 0.0
			while t < HALF and _coast_sd(e + inward * t + _crag_origin).x < 0.0:
				t += 4.0
			if t >= HALF - 100.0:
				continue
			b = e + inward * maxf(t - 25.0, 0.0)
		else:
			# Into a lake out in the open: away from the settlement and the roads.
			var ang := rng.randf() * TAU
			b = Vector2(cos(ang), sin(ang)) * rng.randf_range(260.0, 460.0)
			if _road_distance(b) < 70.0:
				continue
		if _sites_near(a, b) < FEATURE_SAFE + 30.0 or a.distance_to(b) < 300.0:
			continue
		var raw := _wander(rng, a, b, 0.22)
		var pts := _meander(rng, _resample(raw, 4.0))
		# It ends where it first comes to the sea (it wound on over a bay and up the land behind it):
		# a little out in it, a frozen one at the shore.
		if not _seas.is_empty():
			var out := 2.0 if frozen else -25.0
			for i in range(30, pts.size()):
				if _coast_sd(pts[i] + _crag_origin).x < out:
					pts = pts.slice(0, i + 1)
					break
		# Its width varies along it (slow noise), about the river's own.
		var width := rng.randf_range(6.0, 9.0)
		var wn := FastNoiseLite.new()
		wn.seed = rng.randi()
		wn.frequency = 1.0 / 90.0
		var wids := PackedFloat32Array()
		for i in pts.size():
			wids.append(width * (1.0 + 0.3 * wn.get_noise_1d(i * 4.0)))
		rivers.append({"pts": pts, "levels": PackedFloat32Array(), "width": width, "wids": wids, "lake": to_lake, "seed": rng.randi()})
		return


## A line resampled to points `step` m apart (for the carving and the water's surface).
static func _resample(raw: PackedVector2Array, step: float) -> PackedVector2Array:
	var pts := PackedVector2Array([raw[0]])
	for k in raw.size() - 1:
		var p := raw[k]
		var q := raw[k + 1]
		var n := maxi(1, int(p.distance_to(q) / step))
		for i in range(1, n + 1):
			pts.append(p.lerp(q, float(i) / n))
	return pts


## A river's course made to meander: its wander's straight runs and kinks (a 43° turn at one
## point) smoothed out, then swung from side to side (noise along it, up to ~22 m, a swing every
## 100-150 m), not at its ends (its spring, its mouth), where it crosses a road, nor into the
## settlement.
func _meander(rng: RandomNumberGenerator, pts: PackedVector2Array) -> PackedVector2Array:
	for pass_i in 6:
		var sm := pts.duplicate()
		for i in range(1, pts.size() - 1):
			sm[i] = (pts[i - 1] + pts[i] * 2.0 + pts[i + 1]) * 0.25
		pts = sm
	var mn := FastNoiseLite.new()
	mn.seed = rng.randi()
	mn.frequency = 1.0 / 130.0
	mn.fractal_octaves = 2
	var total := (pts.size() - 1) * 4.0
	var out := PackedVector2Array()
	for i in pts.size():
		var tng := (pts[mini(i + 3, pts.size() - 1)] - pts[maxi(i - 3, 0)]).normalized()
		var s := i * 4.0
		var ends := smoothstep(0.0, 60.0, s) * smoothstep(0.0, 60.0, total - s)
		ends *= smoothstep(15.0, 55.0, _road_distance(pts[i]))   # (not swung along a road it crosses)
		var q := pts[i] + tng.orthogonal() * mn.get_noise_1d(s) * 32.0 * ends
		if town_d(q.x, q.y) < FEATURE_SAFE:
			q = pts[i]
		out.append(q)
	for pass_i in 2:
		var sm := out.duplicate()
		for i in range(1, out.size() - 1):
			sm[i] = (out[i - 1] + out[i] * 2.0 + out[i + 1]) * 0.25
		out = sm
	return _resample(_square_crossings(_resample(out, 4.0)), 4.0)


## A river (points 4 m apart) bent to cross each road nearly square (where the road crossed at a
## slant it ran tens of metres in the water, no bridge would span that): within ~14 m of the
## crossing on the road's normal, blending back into its course over the next ~40 m.
func _square_crossings(pts: PackedVector2Array) -> PackedVector2Array:
	for n in 8:
		var fixed := false
		for road in roads:
			for k in road.size() - 1:
				for m in pts.size() - 1:
					var hit: Variant = Geometry2D.segment_intersects_segment(road[k], road[k + 1], pts[m], pts[m + 1])
					if hit == null:
						continue
					var rd := (road[k + 1] - road[k]).normalized()
					if absf(rd.dot((pts[m + 1] - pts[m]).normalized())) < 0.35:
						continue                 # (square enough: over ~70°)
					var c: Vector2 = hit
					var nrm := rd.orthogonal()
					if nrm.dot(pts[m + 1] - pts[m]) < 0.0:
						nrm = -nrm
					var sc := m * 4.0 + pts[m].distance_to(c)
					var out := pts.duplicate()
					for i in range(1, pts.size() - 1):
						var ds := i * 4.0 - sc
						var w := 1.0 - smoothstep(14.0, 54.0, absf(ds))
						if w > 0.0:
							out[i] = pts[i].lerp(c + nrm * ds, w)
					for pass_i in 2:
						var sm := out.duplicate()
						for i in range(1, out.size() - 1):
							sm[i] = (out[i - 1] + out[i] * 2.0 + out[i + 1]) * 0.25
						out = sm
					pts = _resample(out, 4.0)
					fixed = true
					break
				if fixed:
					break
			if fixed:
				break
		if not fixed:
			break
	return pts


## A volcano (Mediterranean): a broad cone off to one side, away from the roads, its crater
## filled with glowing lava.
func _plan_volcano(rng: RandomNumberGenerator) -> void:
	for tries in 80:
		var a := rng.randf() * TAU
		var c := Vector2(cos(a), sin(a)) * rng.randf_range(230.0, 300.0)
		var rad := rng.randf_range(120.0, 150.0)
		if _road_distance(c) < rad + 20.0:
			continue
		if maxf(absf(c.x), absf(c.y)) + rad * 1.3 > HALF - 60.0:
			continue                    # its foot and lava lake clear of the border's mountains
		if not _seas.is_empty() and _coast_sd(c + _crag_origin).x < rad * 1.4 + 40.0:
			continue                    # (and of the sea)
		volcano = {"center": c, "radius": rad, "height": rng.randf_range(85.0, 110.0), "crater": rng.randf_range(18.0, 24.0)}
		# Lava flows down the flank (the first, the main one, away from the village: it feeds the
		# lava lake beyond the foot), each its own wander.
		var away := c.angle()
		var flows: Array = []
		for f in rng.randi_range(1, 3):
			var ang := away + (0.0 if f == 0 else rng.randf_range(-2.4, 2.4))
			flows.append({"angle": ang, "wiggle": rng.randf_range(0.08, 0.2), "phase": rng.randf() * TAU,
				"width": rng.randf_range(3.0, 4.5), "main": f == 0})
		volcano["flows"] = flows
		volcano["lake_r"] = rng.randf_range(16.0, 22.0)
		return


func _in_volcano(p: Vector2, margin := 0.0) -> bool:
	return not volcano.is_empty() and p.distance_to(volcano.center) < float(volcano.radius) + margin


## The volcano's ash on the ground (0..1): all of the cone, fading out round its foot.
func _ash(x: float, z: float) -> float:
	if volcano.is_empty():
		return 0.0
	var d := Vector2(x, z).distance_to(volcano.center)
	if d > float(volcano.radius) * 1.7:
		return 0.0                                  # (far off: no flow or lake reaches here)
	var a := 1.0 - smoothstep(float(volcano.radius) * 0.8, float(volcano.radius) * 1.05, d)
	if volcano.has("lake"):
		var lk: Dictionary = volcano.lake
		a = maxf(a, 1.0 - smoothstep(float(lk.radius) + 6.0, float(lk.radius) + 30.0, Vector2(x, z).distance_to(lk.center)))
	for fl in volcano.get("flow_pts", []):
		a = maxf(a, 1.0 - smoothstep(8.0, 22.0, _line_dist(Vector2(x, z), fl)))
	return a


## How much mountain stands here (m above the land around: the border's range, a ridge; the
## volcano counts as all mountain). Camps and monsters keep to the low land.
func mountain(x: float, z: float) -> float:
	if _in_volcano(Vector2(x, z), 15.0):
		return 100.0
	if _mtn.is_empty():
		return 0.0
	if border_water(x, z) < 14.0 or in_belt(x, z, 4.0):
		return 100.0                  # (nor by the borders' rivers, nor in their dense forests)
	return _mtn[_sample(x, z)]


## The minimap's mountains: one pixel per 8 m, see-through dark rock where the ground rises
## above the land around (stronger the higher), cached.
var _map_tex: ImageTexture


func minimap_texture() -> ImageTexture:
	if _map_tex or _mtn.is_empty():
		return _map_tex
	var n := (N - 1) / 4 + 1
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rock := Color(0.3, 0.33, 0.4) if frozen else Color(0.16, 0.14, 0.12)
	for j in n:
		for i in n:
			var m: float = _mtn[(j * 4) * N + i * 4]
			var a := clampf((m - 2.0) / 25.0, 0.0, 1.0)
			var k := (j * 4) * N + i * 4
			if not _coast.is_empty() and _coast[k] < 20.0 and heights[k] < SEA_LEVEL:
				img.set_pixel(i, j, Color(0.2, 0.4, 0.66, 0.95))           # the sea
			else:
				img.set_pixel(i, j, Color(rock.r, rock.g, rock.b, 0.15 + a * 0.4) if m > 2.0 else Color(0, 0, 0, 0))
				if belt(-HALF + i * 8.0, -HALF + j * 8.0) > 0.0:
					img.set_pixel(i, j, Color(0.08, 0.16, 0.07, 0.6))          # the dense forest
	_map_tex = ImageTexture.create_from_image(img)
	return _map_tex


## Whether a spot is low, flat land for `radius` m round it (a camp's tents, a group): no
## mountain, gentle slopes, no step in the ground.
func open_ground(x: float, z: float, radius: float) -> bool:
	var h0 := height_at(x, z)
	for r in [0.0, radius * 0.5, radius]:
		for k in (1 if r == 0.0 else 8):
			var a := TAU * k / 8.0
			var px: float = x + cos(a) * r
			var pz: float = z + sin(a) * r
			if mountain(px, pz) > 2.0 or normal_at(px, pz).y < 0.85 or absf(height_at(px, pz) - h0) > 3.0:
				return false
	return true


## Whether nothing grows here (the volcano's slopes).
func barren(x: float, z: float) -> bool:
	return _in_volcano(Vector2(x, z), -10.0)


## Adds ridges and the volcano to the heights and carves the rivers (after the base terrain,
## before the lakes). Only the samples near each feature are visited.
func _apply_features() -> void:
	for rd_ in ridges:
		var pts: PackedVector2Array = rd_.pts
		var hgt := float(rd_.height)
		var wid := float(rd_.width)
		var crest := FastNoiseLite.new()
		crest.seed = int(hgt * 1000.0)
		crest.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		crest.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		crest.frequency = 1.0 / 90.0
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for p in pts:
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
		# An end in the open (a spur's) tapers off; ends at the border run into the rim.
		var a_end := pts[0]
		var b_end := pts[pts.size() - 1]
		var a_open := absf(a_end.x) < HALF - 40.0 and absf(a_end.y) < HALF - 40.0
		var b_open := absf(b_end.x) < HALF - 40.0 and absf(b_end.y) < HALF - 40.0
		_each_sample(lo - Vector2(wid, wid), hi + Vector2(wid, wid), func(k: int, p: Vector2):
			var d := _line_dist(p, pts)
			if d >= wid:
				return
			var prof := pow(1.0 - smoothstep(0.0, wid, d), 1.4)
			var c := crest.get_noise_2d(p.x, p.y) * 0.5 + 0.5        # peaks and saddles along it
			var ends := 1.0
			if a_open:
				ends = minf(ends, smoothstep(0.0, 90.0, p.distance_to(a_end)))
			if b_open:
				ends = minf(ends, smoothstep(0.0, 90.0, p.distance_to(b_end)))
			var pass_ := smoothstep(6.0, 26.0, _road_distance(p))     # the roads go over passes
			if not _coast.is_empty():
				pass_ *= smoothstep(20.0, 140.0, _coast[k])          # (a headland: down to the shore)
			# (down again towards a border that is no mountain range, and none of it on the line itself:
			# the zone behind it knows nothing of this one's ridges)
			ends *= smoothstep(0.0, 45.0, HALF - maxf(absf(p.x), absf(p.y)))
			for side in 4:
				if borders[side] == null:
					continue
				var in_ := HALF - (p.x * SIDES[side].x + p.y * SIDES[side].y)
				if in_ < 230.0:
					ends *= lerpf(smoothstep(90.0, 230.0, in_), 1.0, smoothstep(0.1, 0.6, borders[side].mtn[ZoneBorder.at(p.y if side < 2 else p.x)]))
			if ends <= 0.0:
				return
			var add := prof * hgt * (0.55 + 0.6 * c) * ends
			heights[k] += (add + _crags(p.x, p.y, add)) * pass_
			_mtn[k] += (add + _crags(p.x, p.y, add)) * pass_)
	if not volcano.is_empty():
		var c: Vector2 = volcano.center
		var rad := float(volcano.radius)
		var hgt := float(volcano.height)
		var cr := float(volcano.crater)
		var base := height_at(c.x, c.y)
		var top := base + hgt
		var rim_r := cr * 1.35                       # the crater's rim: the highest ring
		var depth := cr * 0.9
		volcano["floor"] = top - depth
		# Not a perfect cone: its foot wanders in and out with the direction, lumps on the slope,
		# gullies run down it, the rim is jagged with a breach where the main flow pours out.
		var vn := FastNoiseLite.new()
		vn.seed = int(rad * 977.0)
		vn.frequency = 1.0 / 40.0
		vn.fractal_octaves = 3
		var breach := float(volcano.flows[0].angle) if volcano.has("flows") else 0.0
		var rad_out := rad * 1.18
		_each_sample(c - Vector2(rad_out, rad_out), c + Vector2(rad_out, rad_out), func(k: int, p: Vector2):
			var v := p - c
			var d := v.length()
			var ang := v.angle()
			var foot := rad * (1.0 + 0.1 * sin(ang * 3.0 + rad) + 0.06 * sin(ang * 7.0 + 1.3) + 0.08 * vn.get_noise_1d(ang * 60.0))
			if d >= foot:
				return
			var h: float
			var rr := rim_r * (1.0 + 0.08 * sin(ang * 5.0 + 2.0))
			if d > rr:
				var u := (foot - d) / (foot - rr)        # 0 at the foot .. 1 at the rim
				var g := 1.0 - smoothstep(0.0, 0.5, u)
				h = heights[k] * g + base * (1.0 - g) + hgt * pow(u, 1.7)
				# Gullies down the flanks (deeper midway), lumps of old flows.
				var warp := vn.get_noise_2d(p.x, p.y) * 1.6
				var gully := pow(absf(sin(ang * 13.0 + warp)), 6.0)
				h -= gully * 5.5 * sin(PI * u) * smoothstep(0.0, 0.2, u)
				h += vn.get_noise_2d(p.x * 2.2, p.y * 2.2) * 5.0 * sin(PI * minf(u * 1.2, 1.0))
				# The rim: jagged, lower where the breach lets the main flow out.
				var notch := exp(-pow(angle_difference(ang, breach) / 0.22, 2.0))
				h -= (vn.get_noise_1d(ang * 90.0) * 0.5 + 0.5) * 4.0 * smoothstep(0.8, 1.0, u)
				h -= notch * 7.0 * smoothstep(0.75, 1.0, u)
			else:
				h = top - depth * (1.0 - pow(d / rr, 2.0)) - exp(-pow(angle_difference(ang, breach) / 0.22, 2.0)) * 7.0 * smoothstep(0.6, 1.0, d / rr)
			heights[k] = h)
		# Small side cones (vents) on the flanks.
		var vents: int = 1 + (int(rad) % 2)
		for vi in vents:
			var va := breach + PI * 0.75 + vi * 1.9
			var vd := rad * (0.55 + 0.12 * vi)
			var vc := c + Vector2(cos(va), sin(va)) * vd
			var vr := 22.0 - vi * 4.0
			var vh := 14.0 - vi * 3.0
			_each_sample(vc - Vector2(vr, vr), vc + Vector2(vr, vr), func(k: int, p: Vector2):
				var dd := p.distance_to(vc)
				if dd >= vr:
					return
				var cone := vh * pow(1.0 - dd / vr, 1.5)
				if dd < vr * 0.25:
					cone -= (1.0 - dd / (vr * 0.25)) * vh * 0.35          # its little crater
				heights[k] += cone)
		_lava_features()
	for rv in rivers:
		var pts: PackedVector2Array = rv.pts
		# The water falls along the river: the ground under it, never rising downstream.
		var levels := PackedFloat32Array()
		var lvl := INF
		for i in pts.size():
			var p := pts[i]
			lvl = minf(lvl, height_at(p.x, p.y) - 1.0)
			# (nor over the ground beside it: along a mountain's foot it ran on a dam 15 m over the
			# meadow, bits of its water sticking out through it)
			var along := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			for x: float in [-2.2, -1.5, 1.5, 2.2]:
				var q := p + along.orthogonal() * float(rv.wids[i]) * x
				if maxf(absf(q.x), absf(q.y)) < HALF:
					lvl = minf(lvl, height_at(q.x, q.y) - 0.4)
			levels.append(lvl)
		# Smoothed (no steps), still never rising.
		for pass_i in 3:
			for i in range(1, levels.size() - 1):
				levels[i] = minf(levels[i], (levels[i - 1] + levels[i] * 2.0 + levels[i + 1]) / 4.0)
		if not _seas.is_empty():
			for i in levels.size():
				levels[i] = maxf(levels[i], SEA_LEVEL)          # (its mouth: at the sea's surface)
		# Its water starts where its course levels out: down from the border's mountains it fell a
		# metre in a metre (a tilted sheet of water up the slope); above, a dry ravine.
		var s0 := 0
		while s0 < pts.size() / 3:
			var e := mini(s0 + 5, pts.size() - 1)
			if (levels[s0] - levels[e]) / maxf(pts[s0].distance_to(pts[e]), 1.0) < 0.2:
				break
			s0 += 1
		if s0 > 0:
			pts = pts.slice(s0)
			levels = levels.slice(s0)
			rv["pts"] = pts
			rv["wids"] = (rv.wids as PackedFloat32Array).slice(s0)
			for k: int in _river_touched.keys():
				if _rseg[k] < s0:
					_river_touched.erase(k)
					_rdist[k] = 999.0
				else:
					_rseg[k] -= s0
		rv["levels"] = levels
		var touched := _river_touched
		for k: int in touched:
			_rlevel[k] = lerpf(levels[_rseg[k]], levels[mini(_rseg[k] + 1, levels.size() - 1)], _rt[k])
		for k: int in touched:
			var wl := _rwl[k]                   # (its width here: varying, its banks ragged)
			if _rdist[k] + wl >= wl * 2.2:
				continue
			var i_ := k % N
			var j_ := k / N
			var p := Vector2(-HALF + i_ * STEP, -HALF + j_ * STEP)
			var level := _rlevel[k]
			var q := (_rdist[k] + wl) / wl
			var ford := 1.0 - smoothstep(4.0, 10.0, _road_distance(p)) if q < 2.2 else 0.0     # shallow where a road crosses
			var depth := lerpf(1.1, 0.45, ford)
			var edge := ICE_BED if frozen else 0.15
			if q < 1.0:
				# (frozen: flat, just under its ice, to walk on, as the lakes' are)
				heights[k] = minf(heights[k], level - (0.0 if frozen else depth * (1.0 - q * q)) - edge)
			else:
				var bank := level - edge + (q - 1.0) * 2.4        # (no step at the edge: see _carve_lake)
				heights[k] = lerpf(minf(heights[k], bank), heights[k], smoothstep(1.0, 2.2, q))
			shore[k] = maxf(shore[k], 1.0 - smoothstep(0.8, 1.35, q))


## The river's banks raised where they lie under its water: its water's strip reaches past its
## bed (to 1.73 of its half width, the banks hiding its edge), and where the ground beside it
## lies lower (the river along a slope, or the ground by its lake dug out after it) the strip
## hung over it and ended in a hard cut. A low bank up to 0.5 m over the water there, past the
## strip's edge, back down to the ground beyond. After the lakes (they dig round the mouth).
func _river_levees() -> void:
	if rivers.is_empty():
		return
	for k: int in _river_touched:
		var wl := _rwl[k]
		if wl <= 0.0 or _rdist[k] > 900.0:
			continue
		var q := (_rdist[k] + wl) / wl
		if q < 1.0 or q >= 2.2:
			continue
		var level := _rlevel[k]
		var bank := minf(level - (ICE_BED if frozen else 0.15) + (q - 1.0) * 2.4, level + 0.5)
		# (none at its mouth: they closed round its end, a dam between it and the sea)
		var open := 0.0 if _seas.is_empty() else 1.0 - smoothstep(8.0, 30.0, _coast_sd(Vector2(-HALF + (k % N) * STEP, -HALF + (k / N) * STEP) + _crag_origin).x)
		heights[k] = maxf(heights[k], lerpf(bank, heights[k], maxf(smoothstep(1.8, 2.2, q), open)))


## The river's distance field (before the heights: the border's spurs keep out of its valley):
## per sample near it the distance to its bank, its nearest segment and where along it. Each
## segment visits only the samples within VALLEY of it.
const VALLEY := 120.0
var _rseg := PackedInt32Array()
var _rwl := PackedFloat32Array()     ## per sample: the river's half width there (its banks ragged)
var _rt := PackedFloat32Array()
var _river_touched := {}


func _river_field() -> void:
	_rdist = PackedFloat32Array()
	_river_touched = {}
	if rivers.is_empty():
		return
	var rv: Dictionary = rivers[0]
	var pts: PackedVector2Array = rv.pts
	var wids: PackedFloat32Array = rv.get("wids", PackedFloat32Array())
	if wids.size() != pts.size():
		wids.resize(pts.size())
		wids.fill(float(rv.width))
		rv["wids"] = wids
	# Its banks ragged: coves and spits along them (noise, ~20 m), not two smooth lines.
	var bank := FastNoiseLite.new()
	bank.seed = int(rv.get("seed", 0))
	bank.frequency = 0.05
	bank.fractal_octaves = 2
	_rdist.resize(N * N)
	_rdist.fill(INF)
	_rlevel.resize(N * N)
	_rseg.resize(N * N)
	_rt.resize(N * N)
	_rwl.resize(N * N)
	for sgi in pts.size() - 1:
		var a := pts[sgi]
		var b := pts[sgi + 1]
		var wa := wids[sgi]
		var wb := wids[sgi + 1]
		_each_sample(Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(VALLEY, VALLEY), Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(VALLEY, VALLEY), func(k: int, p: Vector2):
			var t := clampf((p - a).dot(b - a) / maxf((b - a).length_squared(), 1e-6), 0.0, 1.0)
			var dist := p.distance_to(a + (b - a) * t)
			var wl := lerpf(wa, wb, t)
			if dist < wl * 3.0:
				wl *= 1.0 + 0.28 * bank.get_noise_2d(p.x, p.y)
			var d := dist - wl
			if d < _rdist[k]:
				_rdist[k] = d
				_rseg[k] = sgi
				_rt[k] = t
				_rwl[k] = wl
				if d < wl * 1.3:
					_river_touched[k] = true)


## The crags on `mountain` m of mountain at a point: up to about a fifth of it (no more than
## 14 m), nothing on the flat; ridged, so crests break and gullies cut in.
func _crags(x: float, z: float, mountain: float) -> float:
	if mountain < 1.0 or _crag == null:
		return 0.0
	var n := _crag.get_noise_2d(x + _crag_origin.x, z + _crag_origin.y) * 0.5 + 0.5
	var fine := _crag.get_noise_2d((x + _crag_origin.x) * 3.1, (z + _crag_origin.y) * 3.1) * 0.5 + 0.5
	var amt := minf(mountain * 0.22, 14.0) * smoothstep(1.0, 12.0, mountain)
	return (n * n - 0.3) * amt + (fine - 0.5) * amt * 0.25


## Calls f(sample index, zone-local point) for every height sample in the box lo..hi.
func _each_sample(lo: Vector2, hi: Vector2, f: Callable) -> void:
	var i0 := clampi(int((lo.x + HALF) / STEP), 0, N - 1)
	var i1 := clampi(int((hi.x + HALF) / STEP) + 1, 0, N - 1)
	var j0 := clampi(int((lo.y + HALF) / STEP), 0, N - 1)
	var j1 := clampi(int((hi.y + HALF) / STEP) + 1, 0, N - 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			f.call(j * N + i, Vector2(-HALF + i * STEP, -HALF + j * STEP))


## Distance to the nearest river's bank (negative in it); INF without one.
func river_distance(x: float, z: float) -> float:
	if _rdist.is_empty():
		return INF
	return _rdist[_sample(x, z)]


## The river's water level over a point, or NAN when it isn't in a river.
func river_level(x: float, z: float) -> float:
	if _rdist.is_empty():
		return NAN
	var k := _sample(x, z)
	if _rdist[k] < float(rivers[0].width) * 0.3 and _rlevel[k] > height_at(x, z):
		return _rlevel[k]
	return NAN


## The river's flow over a point (zone-local, m/s), zero out of it: its current carries a
## swimmer along (Player).
func river_current(x: float, z: float) -> Vector2:
	if _rdist.is_empty() or is_nan(river_level(x, z)):
		return Vector2.ZERO
	var rv: Dictionary = rivers[0]
	if not rv.has("_flows"):
		rv["_flows"] = _river_flow(rv).flows
	var fl: PackedVector2Array = rv._flows
	var k := _sample(x, z)
	var sg := clampi(_rseg[k], 0, fl.size() - 1)
	return fl[sg].lerp(fl[mini(sg + 1, fl.size() - 1)], _rt[k])


## The sea's pull back to the shore on a swimmer (zone-local; 0..1 of his own swimming speed):
## none near the beach, from SEA_PULL.x m out on growing until past SEA_PULL.y it beats him, so
## he can't swim out far (in place of a wall).
const SEA_PULL := Vector2(12.0, 42.0)
func sea_pull(x: float, z: float) -> Vector2:
	if _coast.is_empty() or ocean or not in_sea(x, z):
		return Vector2.ZERO
	var out := -_coast[_sample(x, z)]
	if out < SEA_PULL.x:
		return Vector2.ZERO
	# (shoreward: up the distance to the shore, over a few metres for its noise)
	var e := STEP * 2.0
	var g := Vector2(_coast[_sample(x + e, z)] - _coast[_sample(x - e, z)], _coast[_sample(x, z + e)] - _coast[_sample(x, z - e)])
	if g.length_squared() < 1e-6:
		return Vector2.ZERO
	return g.normalized() * 1.35 * smoothstep(SEA_PULL.x, SEA_PULL.y, out)


## The nearest height sample's index.
## The sea's beach at (x, z), zone-local: 1 on its sand (and out at sea) .. 0 past it (its share of
## `shore`, without the lakes' and rivers' banks); 0 away from any coast. No trees, bushes,
## wild lavender or grass on it (Scatter, Clutter).
func beach_at(x: float, z: float) -> float:
	return _beach[_sample(x, z)] if not _beach.is_empty() else 0.0


func _sample(x: float, z: float) -> int:
	var i := clampi(roundi((x + HALF) / STEP), 0, N - 1)
	var j := clampi(roundi((z + HALF) / STEP), 0, N - 1)
	return j * N + i


## A river's run per point: how steeply it runs down there (0..1: white water and faster),
## its flow (m/s along it) and m along it from its spring. Per point, not per segment (its
## direction jumped where two met, and the waves and flecks dragged along it jumped with it, a
## line across the water at every joint), its steepness evened out over a few points (from one
## point to the next its pace jumped and each triangle stretched the pattern its own way). Into
## a lake it keeps its pace to the end (slowing to nothing there looked like it stalled): the
## lake takes it on (its inflow, _build_water).
func _river_flow(rv: Dictionary) -> Dictionary:
	var pts: PackedVector2Array = rv.pts
	var levels: PackedFloat32Array = rv.levels
	var raw := PackedFloat32Array()
	for i in pts.size():
		var i0 := maxi(i - 1, 0)
		var i1 := mini(i + 1, pts.size() - 1)
		var sl := (levels[i0] - levels[i1]) / maxf(pts[i0].distance_to(pts[i1]), 0.1)
		raw.append(smoothstep(0.08, 0.3, sl))
	var steep := PackedFloat32Array()
	var flows := PackedVector2Array()
	var alongs := PackedFloat32Array()
	var acc := 0.0
	for i in pts.size():
		var sum := 0.0
		var wsum := 0.0
		for o in range(-2, 3):
			var k := clampi(i + o, 0, pts.size() - 1)
			var w := 3.0 - absf(o)
			sum += raw[k] * w
			wsum += w
		steep.append(sum / wsum)
		var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		flows.append(t * (1.2 + 1.6 * steep[i]))
		if i > 0:
			acc += pts[i].distance_to(pts[i - 1])
		alongs.append(acc)
	return {"steep": steep, "flows": flows, "alongs": alongs}


## The rivers' water: a strip along each, at its level, a little wider than the bed (the banks
## hide its edge); in frozen lands ice (_river_ice).
## A river's strip of water: each point's edges, out to its half width each side (over its banks,
## ragged up to 28% out); on the inside of a tight bend no further than the bend's radius (they
## crossed over: the strip folded, and the fold showed as a line across the water, drawn twice).
## [lefts, rights].
func river_edges(rv: Dictionary) -> Array:
	var pts: PackedVector2Array = rv.pts
	var wids: PackedFloat32Array = rv.wids
	var lefts := PackedVector2Array()
	var rights := PackedVector2Array()
	for i in pts.size():
		var p := pts[i]
		var prev := pts[maxi(i - 1, 0)]
		var next := pts[mini(i + 1, pts.size() - 1)]
		var nrm := (next - prev).orthogonal().normalized()
		var w := wids[i] * RIBBON
		var wl := w
		var wr := w
		if i > 0 and i < pts.size() - 1:
			var turn := (p - prev).angle_to(next - p)
			if absf(turn) > 0.01:
				# (an edge point further in than seg / sin(turn / 2) lies behind its neighbours)
				var seg := minf(p.distance_to(prev), p.distance_to(next))
				var lim := minf(w, 0.8 * seg / maxf(sin(absf(turn) * 0.5), 0.01))
				if (next - p - (p - prev)).dot(nrm) > 0.0:
					wl = lim                 # (turning to the +normal side: that's the inside)
				else:
					wr = lim
		lefts.append(p + nrm * wl)
		rights.append(p - nrm * wr)
	return [lefts, rights]


func _build_rivers() -> void:
	if frozen and not rivers.is_empty():
		_river_ice()
		return
	for rv in rivers:
		var pts: PackedVector2Array = rv.pts
		var levels: PackedFloat32Array = rv.levels
		var wids: PackedFloat32Array = rv.wids
		var edges := river_edges(rv)
		var lefts: PackedVector2Array = edges[0]
		var rights: PackedVector2Array = edges[1]
		# Where it runs steeply down (from its spring in the mountains: a drop of a metre in a
		# metre), white water, and faster (a smooth sheet on a slope looked like glass).
		var rf := _river_flow(rv)
		var steep: PackedFloat32Array = rf.steep
		var flows: PackedVector2Array = rf.flows
		var alongs: PackedFloat32Array = rf.alongs
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
		# White water (the shader: UV.x) where it runs steeply down.
		var white := PackedFloat32Array()
		for i in pts.size():
			white.append(steep[i])
		# Each edge point's level, white water, flow and place along and across the river: those
		# of where it lies (its nearest point on the river's line), not of the point it was made
		# for. (On the inside of a tight bend the edges of several points come down on one spot,
		# each with its own; the triangles fanning out from there ran from one to the next, and
		# the water was cut by straight lines: a step in its level, its white water, its waves.)
		var verts := []
		for i in pts.size():
			for e: Vector2 in [lefts[i], rights[i]]:
				var best := INF
				var bj := i
				var bt := 0.0
				for j in range(maxi(i - 10, 0), mini(i + 10, pts.size() - 1)):
					var d := pts[j + 1] - pts[j]
					var t := clampf((e - pts[j]).dot(d) / maxf(d.length_squared(), 0.0001), 0.0, 1.0)
					var dist := e.distance_to(pts[j] + d * t)
					if dist < best:
						best = dist
						bj = j
						bt = t
				var on := pts[bj].lerp(pts[bj + 1], bt)
				var fl: Vector2 = flows[bj].lerp(flows[bj + 1], bt)
				var ft := fl.normalized()
				var across := (e - on).dot(Vector2(-ft.y, ft.x))
				var wfull := lerpf(wids[bj], wids[bj + 1], bt) * RIBBON
				verts.append({
					"pos": Vector3(e.x, lerpf(levels[bj], levels[bj + 1], bt), e.y),
					"uv": Vector2(lerpf(white[bj], white[bj + 1], bt), clampf(0.5 + 0.5 * across / wfull, 0.0, 1.0)),
					"flow": fl,
					"rc": Color(lerpf(alongs[bj], alongs[bj + 1], bt), across, 0.0, 0.0)})
		for i in pts.size() - 1:
			var v0: Dictionary = verts[i * 2]
			var v1: Dictionary = verts[i * 2 + 1]
			var v2: Dictionary = verts[i * 2 + 2]
			var v3: Dictionary = verts[i * 2 + 3]
			# Split along the diagonal that keeps both triangles the same way round (at a sharp bend
			# the quad is concave: the other one overlapped, drawn twice, a dark line across).
			var a0 := lefts[i]
			var a1 := rights[i]
			var a2 := lefts[i + 1]
			var a3 := rights[i + 1]
			var s1 := (a1 - a0).cross(a2 - a0)
			var s2 := (a3 - a1).cross(a2 - a1)
			var tris := [v0, v1, v2, v1, v3, v2]
			if s1 * s2 <= 0.0:
				tris = [v0, v1, v3, v0, v3, v2]
			for q: Dictionary in tris:
				st.set_uv(q.uv)              # (x: white water; y: across it, 0 on the left bank, 1 on the right)
				st.set_uv2(q.flow)
				st.set_custom(0, q.rc)
				st.set_normal(Vector3.UP)
				st.add_vertex(q.pos)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "River"
		# Its murk that of the lake it runs into, if any (taken at the zone's middle, it ran on
		# over the lake a shade darker or lighter than the lake's, taken at the lake: its end
		# a straight line across the water, near the zone's edge where the lands blend).
		var murk_at := Vector3.ZERO
		if rv.get("lake", false) and rv.has("lake_i") and int(rv.lake_i) < lakes.size():
			var lc: Vector2 = lakes[int(rv.lake_i)].center
			murk_at = Vector3(lc.x, 0, lc.y)
		_set_murk(mi, murk_at)
		mi.material_override = water_material("river")
		add_child(mi)


## A lake's or river's murk (shaders/water): its own land's (one value: no corners to blend).
func _set_murk(mi: MeshInstance3D, at: Vector3) -> void:
	var m := _murk_at(at)
	if m > 0.0:
		mi.set_instance_shader_parameter("murk4", Vector4(m, m, m, m))


## The volcano's crater: a pool of glowing lava, its light, and smoke rising.
func _build_volcano() -> void:
	if volcano.is_empty():
		return
	var c: Vector2 = volcano.center
	var lava := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = float(volcano.crater) * 0.9
	disc.bottom_radius = disc.top_radius
	disc.height = 0.05
	disc.radial_segments = 40
	lava.mesh = disc
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/lava.gdshader")
	lava.material_override = m
	lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fl := float(volcano.floor) + 2.5             # the lava a little above the bowl's floor
	lava.position = Vector3(c.x, fl, c.y)
	lava.name = "Lava"
	add_child(lava)
	_build_lava(m)
	lava.visible = not OS.get_cmdline_user_args().has("--no-lava")       # test
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.12)
	light.light_energy = 6.0
	light.omni_range = 70.0
	light.position = Vector3(c.x, fl + 8.0, c.y)
	add_child(light)
	# The smoke: a tall plume rising from the crater (shaders/plume).
	var plume := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(110.0, 220.0)
	qm.center_offset = Vector3(0, 110.0, 0)
	plume.mesh = qm
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/plume.gdshader")
	plume.material_override = pm
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.position = Vector3(c.x, fl - 2.0, c.y)
	plume.custom_aabb = AABB(Vector3(-120, -10, -120), Vector3(240, 260, 240))
	plume.name = "Plume"
	add_child(plume)


# --- the volcano's lava ------------------------------------------------------------------

## The lava flows (down the flank from the crater's rim, each in a shallow channel between low
## banks) and the lava lake (beyond the foot, fed by the main flow). Their paths, widths and the
## lava's surface go into `volcano` (flow_pts, flow_y, flow_w, lake).
func _lava_features() -> void:
	var c: Vector2 = volcano.center
	var rad := float(volcano.radius)
	var rim_r := float(volcano.crater) * 1.35
	var all_pts: Array = []
	var all_y: Array = []
	var all_w: Array = []
	for fl: Dictionary in volcano.flows:
		var ang := float(fl.angle)
		var reach := rad * (1.12 if fl.main else 0.95)
		var pts := PackedVector2Array()
		var d := rim_r + 1.0
		while d < reach:
			var a := ang + float(fl.wiggle) * sin(d / 22.0 + float(fl.phase)) + 0.05 * sin(d / 7.0)
			pts.append(c + Vector2(cos(a), sin(a)) * d)
			d += 4.0
		var wid := float(fl.width)
		var ys := PackedFloat32Array()
		for p in pts:
			ys.append(height_at(p.x, p.y) - 0.35)
		# The channel: a shallow trough, low banks (levees) either side.
		for sgi in pts.size() - 1:
			var a := pts[sgi]
			var b := pts[sgi + 1]
			var ya := ys[sgi]
			var yb := ys[sgi + 1]
			_each_sample(Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(wid * 2.0, wid * 2.0), Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(wid * 2.0, wid * 2.0), func(k: int, p: Vector2):
				var t := clampf((p - a).dot(b - a) / maxf((b - a).length_squared(), 1e-6), 0.0, 1.0)
				var q := p.distance_to(a + (b - a) * t) / wid
				var y := lerpf(ya, yb, t)
				if q < 1.0:
					heights[k] = minf(heights[k], y - 0.5 * (1.0 - q * q))
				elif q < 1.8:
					heights[k] = maxf(heights[k], lerpf(heights[k], y + 0.7, sin((q - 1.0) / 0.8 * PI) * 0.6)))
		all_pts.append(pts)
		all_y.append(ys)
		all_w.append(wid)
		if fl.main:
			# The lake: where the main flow ends, a bowl below the ground round it.
			var lc := pts[pts.size() - 1] + (pts[pts.size() - 1] - c).normalized() * float(volcano.lake_r) * 0.8
			var lr := float(volcano.lake_r)
			var lo_h := INF
			for kk in 16:
				var aa := TAU * kk / 16.0
				lo_h = minf(lo_h, height_at(lc.x + cos(aa) * lr, lc.y + sin(aa) * lr))
			var level := lo_h - 0.6
			volcano["lake"] = {"center": lc, "radius": lr, "level": level}
			_each_sample(lc - Vector2(lr * 1.6, lr * 1.6), lc + Vector2(lr * 1.6, lr * 1.6), func(k: int, p: Vector2):
				var q := p.distance_to(lc) / lr
				if q < 1.0:
					heights[k] = minf(heights[k], level - 1.5 * (1.0 - q * q) - 0.2)
				elif q < 1.6:
					var bank := level + 0.3 + (q - 1.0) * 2.0
					heights[k] = lerpf(minf(heights[k], bank), heights[k], smoothstep(1.0, 1.6, q)))
	volcano["flow_pts"] = all_pts
	volcano["flow_y"] = all_y
	volcano["flow_w"] = all_w


## Whether a point (zone-local, its height y) is in or right next to lava: the crater's pool, a
## flow, the lava lake (within LAVA_NEAR m of it, at most 3 m above its surface).
const LAVA_NEAR := 1.5


func lava_at(x: float, z: float, y: float) -> bool:
	if volcano.is_empty():
		return false
	var p := Vector2(x, z)
	var c: Vector2 = volcano.center
	if p.distance_to(c) > float(volcano.radius) * 1.6:
		return false
	var pool_y := float(volcano.floor) + 2.5
	if p.distance_to(c) < float(volcano.crater) * 0.9 + LAVA_NEAR and y < pool_y + 3.0:
		return true
	if volcano.has("lake"):
		var lk: Dictionary = volcano.lake
		if p.distance_to(lk.center) < float(lk.radius) + LAVA_NEAR and y < float(lk.level) + 3.0:
			return true
	var fps: Array = volcano.get("flow_pts", [])
	for i in fps.size():
		var pts: PackedVector2Array = fps[i]
		var ys: PackedFloat32Array = volcano.flow_y[i]
		var w := float(volcano.flow_w[i])
		for k in pts.size() - 1:
			var a := pts[k]
			var b := pts[k + 1]
			var t := clampf((p - a).dot(b - a) / maxf((b - a).length_squared(), 1e-6), 0.0, 1.0)
			if p.distance_to(a + (b - a) * t) < w + LAVA_NEAR and y < lerpf(ys[k], ys[k + 1], t) + 3.0:
				return true
	return false


## The lava's meshes: each flow a strip on its channel's surface, the lake a disc; glowing.
func _build_lava(m: ShaderMaterial) -> void:
	var fps: Array = volcano.get("flow_pts", [])
	for i in fps.size():
		var pts: PackedVector2Array = fps[i]
		var w := float(volcano.flow_w[i]) * 1.1
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in pts.size() - 1:
			var a := pts[k]
			var b := pts[k + 1]
			var na := (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).orthogonal().normalized() * w
			var nb := (pts[mini(k + 2, pts.size() - 1)] - pts[k]).orthogonal().normalized() * w
			# On the channel's bed, a little above it (the strip follows the ground).
			var ya := height_at(a.x, a.y) + 0.25
			var yb := height_at(b.x, b.y) + 0.25
			var v0 := Vector3(a.x + na.x, ya, a.y + na.y)
			var v1 := Vector3(a.x - na.x, ya, a.y - na.y)
			var v2 := Vector3(b.x + nb.x, yb, b.y + nb.y)
			var v3 := Vector3(b.x - nb.x, yb, b.y - nb.y)
			for v in [v0, v1, v2, v1, v3, v2]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "LavaFlow"
		add_child(mi)
	if volcano.has("lake"):
		var lk: Dictionary = volcano.lake
		var lake := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = float(lk.radius) * 1.15
		disc.bottom_radius = disc.top_radius
		disc.height = 0.05
		disc.radial_segments = 40
		lake.mesh = disc
		lake.material_override = m
		lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lake.position = Vector3(lk.center.x, float(lk.level), lk.center.y)
		lake.name = "LavaLake"
		add_child(lake)
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.45, 0.12)
		glow.light_energy = 4.0
		glow.omni_range = float(lk.radius) * 3.0
		glow.position = lake.position + Vector3(0, 6.0, 0)
		add_child(glow)


# --- The borders' rivers, lakes and forests (ZoneBorder; design/world.md, 2.2) ---------------------

## (s, t) of a zone-local point at a side's border (ZoneBorder).
func _border_st(side: int, x: float, z: float) -> Vector2:
	var d := SIDES[side]
	return Vector2(z, x - HALF * d.x) if side < 2 else Vector2(x, z - HALF * d.y)


## Zone-local, the point at (s, t) of a side's border.
func border_point(side: int, s: float, t: float) -> Vector2:
	var d := SIDES[side]
	return Vector2(HALF * d.x + t, s) if side < 2 else Vector2(s, HALF * d.y + t)


## m from the nearest border river's or corner lake's bank (negative in it), INF away from any.
func border_water(x: float, z: float) -> float:
	return _bwd[_sample(x, z)] if not _bwd.is_empty() else INF


## m behind the cliff round the nearest corner where four zones meet (negative outside it): nobody
## gets in there, so no more than two lands meet anywhere. Its line wanders (world noise: all four alike).
func massif_in(x: float, z: float) -> float:
	var best := -INF
	for c in massifs:
		var d := Vector2(x, z).distance_to(c)
		if d > ZoneBorder.RING + 40.0:
			continue
		var r := ZoneBorder.RING
		var wob := 13.0 * _ring_n.get_noise_2d(x + _crag_origin.x, z + _crag_origin.y)
		for side in 4:
			var bd := borders[side]
			if bd == null or not bd.falls or border_point(side, -bd.down * HALF, 0.0).distance_to(c) > 1.0:
				continue
			# (at a waterfall just where the river begins, its flanks standing forward)
			var t := absf(_border_st(side, x, z).y)
			wob *= smoothstep(8.0, 40.0, t)
			r += 12.0 * smoothstep(5.0, 30.0, t) * (1.0 - smoothstep(40.0, 90.0, t))
		best = maxf(best, r + wob - d)
	return best


## How far into a border's dense forest a point lies (0 outside .. 1 at the line).
func belt(x: float, z: float) -> float:
	var best := 0.0
	for side in 4:
		if borders[side] and borders[side].kind == ZoneBorder.Kind.FOREST:
			var st := _border_st(side, x, z)
			var deep := borders[side].wood[ZoneBorder.at(st.x)]
			if deep > 1.0:
				best = maxf(best, 1.0 - absf(st.y) / deep)
	return best


## On the open saddle of a pass, or before a gate (ZoneBorder.style): no forest there.
func on_pass(x: float, z: float) -> bool:
	for side in 4:
		if borders[side] and borders[side].style in ["pass", "gate"] and _crossing(side).distance_to(Vector2(x, z)) < 85.0:
			return true
	return false


func in_belt(x: float, z: float, margin := 0.0) -> bool:
	if maxf(absf(x), absf(z)) < HALF - 64.0 - margin:
		return false
	if massif_in(x, z) > -margin:
		return true
	for side in 4:
		if borders[side] and borders[side].kind == ZoneBorder.Kind.FOREST:
			var st := _border_st(side, x, z)
			var deep := borders[side].wood[ZoneBorder.at(st.x)]
			if deep > 1.0 and absf(st.y) < deep + margin:
				return true
	return false


## The land by a border's river or a corner lake brought down (or up) to its valley: its floor 3 m
## over the water, back to the land's own height VALLEY m from the bank. Before the roads are graded.
func _border_valley(x: float, z: float, i: int, j: int, h: float) -> float:
	const REACH := ZoneBorder.VALLEY + 45.0
	if maxf(absf(x), absf(z)) < HALF - REACH - 60.0:
		return h
	for side in 4:
		var bd := borders[side]
		if bd == null or bd.kind != ZoneBorder.Kind.RIVER:
			continue
		var st := _border_st(side, x, z)
		var a := j if side < 2 else i
		if absf(st.y) > REACH or bd.wid[a] <= 0.0:
			continue
		var d := absf(st.y - bd.cen[a]) - bd.wid[a]
		var floor_ := bd.lev[a] + 3.0 + maxf(d, 0.0) * 0.02
		floor_ = lerpf(bd.cross_h, floor_, smoothstep(30.0, 110.0, st.distance_to(Vector2(bd.cross, 0.0))))
		h = lerpf(h, floor_, bd.run[a] * (1.0 - smoothstep(14.0, ZoneBorder.VALLEY, d)) * (1.0 - 0.8 * minf(bd.mtn[a], 1.0)))
	for l in corner_lakes:
		var v := Vector2(x, z) - Vector2(l.center)
		var d := v.length() - float(l.radius) * ZoneBorder.lake_shape(l, v)
		if d < ZoneBorder.VALLEY:
			h = lerpf(h, ZoneBorder.LAKE_LEVEL + 3.0 + maxf(d, 0.0) * 0.02, 1.0 - smoothstep(14.0, ZoneBorder.VALLEY, d))
	return h


## The beds of the borders' rivers and lakes dug (after all else has shaped the land), their banks,
## and how far every sample near lies from their water (_bwd, _bwl).
func _carve_border_water() -> void:
	_bwd = PackedFloat32Array()
	_bwl = PackedFloat32Array()
	if corner_lakes.is_empty() and not borders.any(func(b): return b != null and b.kind == ZoneBorder.Kind.RIVER):
		return
	_bwd.resize(N * N)
	_bwd.fill(INF)
	_bwl.resize(N * N)
	for side in 4:
		var bd := borders[side]
		if bd == null or bd.kind != ZoneBorder.Kind.RIVER:
			continue
		for a in N:
			if bd.wid[a] <= 0.0 or bd.run[a] <= 0.0:
				continue
			for m in int(110.0 / STEP):
				# (from the line inwards)
				var i := a
				var j := a
				match side:
					0: i = N - 1 - m
					1: i = m
					2: j = N - 1 - m
					3: j = m
				var t := m * STEP * (-1.0 if side == 0 or side == 2 else 1.0)
				var rag := bd.ragged(_crag_origin.x - HALF + i * STEP, _crag_origin.y - HALF + j * STEP, -HALF + a * STEP)
				_bank_sample(j * N + i, absf(t - bd.cen[a]) - bd.wid[a] + rag * minf(bd.wid[a] / 13.0, 1.0), bd.wid[a], bd.lev[a], ZoneBorder.RIVER_DEPTH * smoothstep(1.0, 9.0, bd.wid[a]) + 0.4, bd.mtn[a], bd.run[a])
	for l in corner_lakes:
		var c: Vector2 = l.center
		var r := float(l.radius) * 1.2 + 90.0
		_each_sample(c - Vector2(r, r), c + Vector2(r, r), func(k: int, p: Vector2):
			var v := p - c
			var rr := float(l.radius) * ZoneBorder.lake_shape(l, v)
			_bank_sample(k, v.length() - rr, rr, ZoneBorder.LAKE_LEVEL, ZoneBorder.LAKE_DEPTH, 0.0, 1.0))
	for side in 4:
		if borders[side] and borders[side].falls:
			_carve_falls(side, borders[side])


## The notch a river falls from, high in its corner's cliff (ZoneBorder.lip), and the face under it.
func _carve_falls(side: int, bd: ZoneBorder) -> void:
	var pool := bd.lev[ZoneBorder.at(bd.falls_s)]
	for a in int(66.0 / STEP):
		var u := -a * STEP
		for m in int(46.0 / STEP):
			var p := border_point(side, bd.falls_s + u * bd.down, m * STEP * (-1.0 if side == 0 or side == 2 else 1.0))
			var k := _sample(p.x, p.y)
			var t := m * STEP
			# (its bed climbs away from the lip, its walls steeper the higher; at its end the mountain)
			var h := bd.lip - 0.7 + maxf(-u - 10.0, 0.0) * 0.12 + maxf(-u - 48.0, 0.0) * 4.0
			var rough := _ring_n.get_noise_2d((p.x + _crag_origin.x) * 2.3, (p.y + _crag_origin.y) * 2.3)
			var side_t := t + rough * 7.0 * smoothstep(4.5, 12.0, t)
			h += maxf(side_t - 4.4, 0.0) * 0.7 + maxf(side_t - 9.0, 0.0) * 1.5 + maxf(side_t - 20.0, 0.0) * 1.2
			h = lerpf(minf(pool - 2.0 + maxf(t - 10.0, 0.0) * 3.0, h), h, smoothstep(0.0, 4.5, -u))
			heights[k] = minf(heights[k], h)


## In the notch above a waterfall (nothing grows there).
func in_notch(x: float, z: float) -> bool:
	for side in 4:
		var bd := borders[side]
		if bd and bd.falls:
			var st := _border_st(side, x, z)
			var u := (st.x - bd.falls_s) * bd.down
			if absf(st.y) < 14.0 and u > -62.0 and u < 3.0:
				return true
	return false


## The stream above a waterfall: its level `u` m from the falls' foot (negative: up from it).
static func falls_level(bd: ZoneBorder, u: float) -> float:
	return bd.lip + maxf(-u - 10.0, 0.0) * 0.12


## One sample `d` m from the bank of water `w` m to its middle.
func _bank_sample(k: int, d: float, w: float, level: float, depth: float, cliff: float, amount: float) -> void:
	if d > 80.0:
		return
	var up: float = _ring.get(k, 0.0)                    # (not into a corner's cliff)
	if up >= 1.0:
		return
	amount *= 1.0 - up
	var out := 1.0
	if not _coast.is_empty():
		out = smoothstep(-34.0, -4.0, _coast[k])         # (its bed runs out into the sea's)
	var was := _bwd[k]
	if d < was and out > 0.3 and up < 0.5:
		_bwd[k] = d
		_bwl[k] = level
	var h := heights[k]
	if d < 0.0:
		var q := 1.0 + d / w
		h = minf(h, level - 0.15 - depth * (1.0 - q * q))
	else:
		# Its banks: never steeper than a hero can climb out by, in the mountains a ravine.
		h = minf(h, level - 0.15 + minf(d, ZoneBorder.BANK_W) * ZoneBorder.BANK + maxf(d - ZoneBorder.BANK_W, 0.0) * lerpf(0.5, 1.5, clampf(cliff, 0.0, 1.0)))
		# (where a river runs into its lake neither raises its bank in the other's bed: a bar right
		# across its mouth cut the river off from its lake)
		if d < 14.0 and was > 0.0 and (_coast.is_empty() or _coast[k] > 25.0):
			var lift := lerpf(level - 0.15 + minf(d * ZoneBorder.BANK, 0.9), h, smoothstep(5.0, 14.0, d))
			h = maxf(h, minf(lift, level - 0.15 + maxf(was, 0.0) * ZoneBorder.BANK))
	heights[k] = lerpf(heights[k], h, amount * out)
	shore[k] = maxf(shore[k], (1.0 - smoothstep(2.5, 5.5, d)) * amount)
	if d < 4.0:
		_mtn[k] = 0.0


## The current at a zone-local point in a border's river (m/s; ZoneBorder.current).
func border_current(x: float, z: float, speed: float) -> Vector2:
	if border_water(x, z) >= 0.0:
		return Vector2.ZERO
	var sum := Vector2.ZERO
	for side in 4:
		if borders[side] and borders[side].kind == ZoneBorder.Kind.RIVER:
			var st := _border_st(side, x, z)
			if absf(st.y) < 60.0:
				var c := borders[side].current(st.x, st.y, speed)
				sum += Vector2(c.y, c.x) if side < 2 else c
	return sum


## m from a border lake's shore (negative in it), zone-local.
func _off_lake(l: Dictionary, p: Vector2) -> float:
	var v: Vector2 = p - l.center
	return v.length() - float(l.radius) * ZoneBorder.lake_shape(l, v)


## Their water, this zone's half of it, cut off at the line (the neighbour's goes on from there).
func _build_border_water() -> void:
	const COLS := 12
	const OVER := 5.5                 # m on over the banks (they hide its edge)
	for side in 4:
		var bd := borders[side]
		if bd == null or bd.kind != ZoneBorder.Kind.RIVER:
			continue
		var own := bd.side_of(zone.cell if zone else bd.lo)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
		var along := Vector2(0, bd.down) if side < 2 else Vector2(bd.down, 0)
		var left := Vector2(-along.y, along.x)
		var line := HALF * Vector2(SIDES[side])
		var rows := 0                             # (of this unbroken stretch)
		var total := 0
		for a in range(0, N, 2):
			var s := -HALF + a * STEP
			var ok := bd.wid[a] > 0.0
			var onto := 1.0                       # (its pace, dying away in the lake)
			var calm := 0.0                       # (0..1: as still as the lake's own water, wholly before it ends)
			var lake := {}
			for l in corner_lakes:
				var p := line + (Vector2(0, s) if side < 2 else Vector2(s, 0))
				if int(l.side) != side:
					continue
				lake = l
				var d := _off_lake(l, p)
				if d < -36.0:
					ok = false
				onto = minf(onto, smoothstep(-36.0, 20.0, d))
				calm = smoothstep(4.0, -31.0, d)
			if ok and not _seas.is_empty():
				var p := line + (Vector2(0, s) if side < 2 else Vector2(s, 0))
				if _coast_sd(p + _crag_origin).x < -26.0:
					ok = false
			if not ok:
				rows = 0
				continue
			var w := bd.wid[a] + OVER
			for c in COLS + 1:
				var t := bd.cen[a] + w * (c * 2.0 / COLS - 1.0)
				t = minf(t, 0.0) if own < 0.0 else maxf(t, 0.0)
				var q := line + (Vector2(t, s) if side < 2 else Vector2(s, t))
				var off := (Vector2(t - bd.cen[a], 0) if side < 2 else Vector2(0, t - bd.cen[a])).dot(left)
				st.set_uv(Vector2((bd.white[a] + 0.12) * onto, clampf(0.5 + 0.5 * off / w, 0.0, 1.0)))
				st.set_uv2(along * (3.2 + 0.9 * bd.white[a]) * lerpf(0.3, 1.0, onto))
				# (in the lake its sides are the lake's water too: both the lake's own waves and no
				# foam there, or the strip's outline showed as straight lines across the water)
				st.set_custom(0, Color(s * bd.down, off, 0.0 if lake.is_empty() else smoothstep(3.0, -5.0, _off_lake(lake, q)), calm))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(q.x, bd.lev[a], q.y))
			rows += 1
			total += 1
			if rows > 1:
				var v := (total - 1) * (COLS + 1)
				for c in COLS:
					for q: int in [v + c, v + c + 1, v + c - COLS - 1, v + c + 1, v + c - COLS, v + c - COLS - 1]:
						st.add_index(q)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		if mi.mesh.get_surface_count() == 0:
			mi.free()
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "BorderRiver%d" % side
		var cr := _crossing(side)
		_set_murk(mi, Vector3(cr.x, 0, cr.y))
		mi.material_override = water_material("river")
		add_child(mi)
		if bd.falls:
			add_child(Waterfall.make(self, side, bd, own))
	for l in corner_lakes:
		var c: Vector2 = l.center
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a0 := (-Vector2(SIDES[l.side])).angle() - PI / 2.0
		const RINGS := 6
		const TURNS := 48
		for k in RINGS + 1:
			for m in TURNS + 1:
				var dir := Vector2.from_angle(a0 + PI * m / TURNS)
				var p := dir * (float(l.radius) * ZoneBorder.lake_shape(l, dir) + OVER) * k / RINGS
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(p.x, 0.0, p.y))
		for k in RINGS:
			for m in TURNS:
				var v := k * (TURNS + 1) + m
				for q: int in [v, v + 1, v + TURNS + 1, v + 1, v + TURNS + 2, v + TURNS + 1]:
					st.add_index(q)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(c.x, ZoneBorder.LAKE_LEVEL - 0.01, c.y)
		mi.name = "CornerLake"
		var cr := _crossing(l.side)
		_set_murk(mi, Vector3(cr.x, 0, cr.y))        # (its river's)
		mi.material_override = water_material("lake")
		add_child(mi)


# --- The sea (design/world.md, 2.1) ------------------------------------------------------------
# An ocean zone (ZoneTypes.is_ocean) is open water. A zone beside one (or with one at a corner)
# has a coast toward it: no border mountains or pass on that side, the land coming down to a
# beach or a cliff, a shelf under shallow water, and at the sea zone's edge the open sea's floor.
# All of it from world coordinates and the sea zones round the zone, so two zones always agree
# where they meet. Small islands lie off the shore; harbour towns (ZoneTypes.harbor_town) have
# their shore close by the plaza, a road down to it and a pier (Waterfront).

const SEA_LEVEL := -6.0              ## the sea's surface, the same everywhere
const SEA_FLOOR := 16.0              ## m under it: the open sea's floor
const COAST_FADE := 60.0             ## m into a coastal zone from the sea zone's edge where its floor is the open sea's
const HARBOR_SHORE := 90.0           ## m from a harbour town's plaza to its shore
var ocean := false                   ## this zone is the sea
var harbor := {}                     ## a harbour town's: {dir, root (the shore), tip (the pier's end)}
var bridges: Array[Dictionary] = []  ## {pos, dir, span, level, h0, h1, top}: where a road crosses a river
var _seas: Array[Vector2i] = []      ## the sea zones round this one (itself too)
var _bays: Array[Dictionary] = []    ## harbour towns' bays: {sea, dir (sea -> town), center (world)}
var _land_sides := [true, true, true, true]   ## +x, -x, +z, -z: a land border (mountains, a pass) or the sea
var _coast := PackedFloat32Array()   ## per sample: m from the shore (+ inland, - out to sea); empty: no coast
var _beach := PackedFloat32Array()   ## per sample: the sea's beach, 1 on its sand (and under the sea) .. 0 past it (beach_at)
var _coastn: FastNoiseLite           ## the shore's line
var _cliffn: FastNoiseLite           ## beaches or cliffs
var _floorn: FastNoiseLite           ## the sea floor's lumps
var _isln: FastNoiseLite             ## islands
var _wiggle: FastNoiseLite           ## coves and points along the shore
var _world_seed := 1


func _plan_coast(cell: Vector2i, world_seed: int, origin: Vector2) -> void:
	ocean = zone != null and zone.type == "ocean"
	_world_seed = world_seed
	_seas.clear()
	_bays.clear()
	_coast = PackedFloat32Array()
	harbor = {}
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if ZoneTypes.is_ocean(cell + Vector2i(dx, dy), world_seed):
				_seas.append(cell + Vector2i(dx, dy))
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for k in 4:
		_land_sides[k] = not ZoneTypes.is_ocean(cell + dirs[k], world_seed)
	if _seas.is_empty():
		return
	_coastn = FastNoiseLite.new()
	_coastn.seed = world_seed + 601
	_coastn.frequency = 1.0 / 260.0
	_coastn.fractal_octaves = 2
	_cliffn = FastNoiseLite.new()
	_cliffn.seed = world_seed + 602
	_cliffn.frequency = 1.0 / 220.0
	_floorn = FastNoiseLite.new()
	_floorn.seed = world_seed + 603
	_floorn.frequency = 1.0 / 120.0
	_isln = FastNoiseLite.new()
	_isln.seed = world_seed + 604
	_isln.frequency = 1.0 / 70.0
	_wiggle = FastNoiseLite.new()
	_wiggle.seed = world_seed + 605
	_wiggle.frequency = 1.0 / 45.0
	for o in _seas:
		for d: Vector2i in dirs:
			if ZoneTypes.harbor_town(o + d, world_seed):
				_bays.append({"sea": o, "dir": d, "center": Vector2((o + d).x, (o + d).y) * SIZE})


## How far in from the sea zone's edge its shore runs, at q on that edge (world): 60-280 m, a
## harbour town's bay reaching in to HARBOR_SHORE from its plaza.
func _inset(q: Vector2, o: Vector2i) -> float:
	var base := 170.0 + 110.0 * _coastn.get_noise_2d(q.x, q.y)
	for b in _bays:
		if b.sea != o:
			continue
		var d: Vector2i = b.dir
		var c: Vector2 = b.center
		var on := (d.x != 0 and absf(q.x - (o.x * SIZE + d.x * HALF)) < 0.01) or (d.y != 0 and absf(q.y - (o.y * SIZE + d.y * HALF)) < 0.01)
		if on:
			var along := (q.y - c.y) if d.x != 0 else (q.x - c.x)
			base += (HALF - HARBOR_SHORE - base) * exp(-pow(along / 300.0, 2.0))
	return base


## (m from the shore, + inland / - out to sea; m from the nearest sea zone's edge) at a world point.
func _coast_sd(pw: Vector2) -> Vector2:
	var best := INF
	var dmin := INF
	for o in _seas:
		var lo := Vector2(o.x * SIZE - HALF, o.y * SIZE - HALF)
		var q := pw.clamp(lo, lo + Vector2(SIZE, SIZE))
		var d := pw.distance_to(q)
		dmin = minf(dmin, d)
		if d < 700.0:
			best = minf(best, d - _inset(q, o))
	if best < INF:
		best += _wiggle.get_noise_2d(pw.x, pw.y) * 14.0
	return Vector2(best, dmin)


func _sea_floor(pw: Vector2) -> float:
	return SEA_LEVEL - SEA_FLOOR + _floorn.get_noise_2d(pw.x, pw.y) * 3.0


## A sea zone: its floor, nothing else (no roads, rim, lakes or features).
func _compute_ocean(origin: Vector2) -> void:
	heights.resize(N * N)
	dirt.resize(N * N)
	dirt.fill(0.0)
	road_in.resize(N * N)
	road_in.fill(-ROAD_IN_MAX)
	shore.resize(N * N)
	shore.fill(1.0)
	_mtn.resize(N * N)
	_mtn.fill(0.0)
	_coast.resize(N * N)
	_beach.resize(N * N)
	_beach.fill(1.0)
	for j in N:
		for i in N:
			var pw := Vector2(-HALF + i * STEP, -HALF + j * STEP) + origin
			heights[j * N + i] = _sea_floor(pw)
			_coast[j * N + i] = -HALF


func _apply_coast(origin: Vector2) -> void:
	if _seas.is_empty():
		return
	_coast.resize(N * N)
	_beach.resize(N * N)
	_beach.fill(0.0)
	for j in N:
		for i in N:
			var k := j * N + i
			var pw := Vector2(-HALF + i * STEP, -HALF + j * STEP) + origin
			var sd := _coast_sd(pw)
			_coast[k] = sd.x
			if sd.x > 340.0:
				continue
			var c := clampf(_cliffn.get_noise_2d(pw.x, pw.y) * 1.3 + 0.35, 0.0, 1.0)     # 0 a beach .. 1 a cliff
			var h := heights[k]
			if sd.x >= 0.0:
				var bw := lerpf(32.0, 4.0, c)
				# (sloping on through the waterline: a step there, 0.35 m up on land, 0.3 m down
				# at sea, put the shore on the 2 m grid's cells, straight runs and corners)
				var beach := SEA_LEVEL - 0.05 + minf(sd.x, bw) * 0.06
				var top := maxf(h, SEA_LEVEL + 1.5 + c * 16.0)
				var near := lerpf(beach, top, smoothstep(bw, bw + lerpf(110.0, 9.0, c), sd.x))
				var keep := smoothstep(bw + 140.0, bw + 320.0, sd.x)
				heights[k] = maxf(lerpf(near, h, keep), SEA_LEVEL - 0.05 + minf(sd.x, 8.0) * 0.06)
				_mtn[k] *= keep
				shore[k] = maxf(shore[k], 1.0 - smoothstep(bw * 0.7, bw + 6.0, sd.x))
				_beach[k] = 1.0 - smoothstep(bw * 0.7, bw + 6.0, sd.x)
			else:
				var under := -sd.x
				var floor_ := _sea_floor(pw)
				var hh := maxf(SEA_LEVEL - 0.05 - under * lerpf(0.05, 0.3, c), floor_)
				hh = lerpf(floor_, hh, smoothstep(0.0, COAST_FADE, sd.y))
				# Islands: off the shore, clear of the sea zone's edge.
				var isl := _isln.get_noise_2d(pw.x, pw.y)
				var it := smoothstep(0.42, 0.62, isl) * smoothstep(COAST_FADE, COAST_FADE + 60.0, sd.y) * smoothstep(30.0, 70.0, under)
				if it > 0.0:
					hh = lerpf(hh, SEA_LEVEL + 2.0 + isl * 6.0, it)
				heights[k] = hh
				_mtn[k] = 0.0
				shore[k] = 1.0
				_beach[k] = 1.0
				dirt[k] = 0.0
				road_in[k] = -ROAD_IN_MAX
	# The settlement flat again: the coast lifts the land within 340 m of the shore toward its
	# cliff tops, and a town near the sea had a ridge through its plaza, roads and houses. Its
	# ground goes back to one height, the coast's at its middle, fading out as before.
	for st in sites:
		var c: Vector2 = st.pos
		var hc := height_at(c.x, c.y)
		var flat := float(st.flat)
		_each_sample(c - Vector2.ONE * (flat + 38.0), c + Vector2.ONE * (flat + 38.0), func(k: int, p: Vector2):
			if _coast[k] >= 0.0:                      # (the sea stays sea)
				heights[k] = lerpf(hc, heights[k], smoothstep(flat, flat + 37.0, p.distance_to(c))))


## Whether a point (zone-local) is under the sea.
func in_sea(x: float, z: float) -> bool:
	if _coast.is_empty():
		return false
	return _coast[_sample(x, z)] < 20.0 and height_at(x, z) < SEA_LEVEL


## m from the sea's shore (negative in it; an island counts as sea: nothing is put there but
## trees, Scatter); INF without a coast.
func sea_distance(x: float, z: float) -> float:
	if _coast.is_empty():
		return INF
	var s := _coast[_sample(x, z)]
	return s if s >= 0.0 else minf(s, -1.0)


## An island's dry land (trees grow there; the hero can't get there).
func on_island(x: float, z: float) -> bool:
	return not _coast.is_empty() and _coast[_sample(x, z)] < -20.0 and height_at(x, z) > SEA_LEVEL + 0.6


## A harbour town (ZoneTypes.harbor_town): its shore toward the sea, a road down to it, the pier.
func _plan_harbor() -> void:
	if zone == null or not ZoneTypes.harbor_town(zone.cell, _world_seed):
		return
	var dirs := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
	var dir := Vector2.ZERO
	for k in 4:
		if not _land_sides[k]:
			dir = dirs[k]
	if dir == Vector2.ZERO:
		return
	var origin := Vector2(zone.position.x, zone.position.z)
	var t := 40.0
	while t < HALF and _coast_sd(origin + dir * t).x > 3.0:
		t += 2.0
	if t >= HALF:
		return
	harbor = {"dir": dir, "root": dir * (t - 4.0), "tip": dir * (t + 50.0)}


## The sea's water: over every 64 m square that has sea in it (all of a sea zone), the same grid
## (SEA_GRID, a vertex every 4 m: shaders/water raises its swell, breakers and wash), at
## SEA_LEVEL; water_material("sea") with this zone's sea floor and shore distance to read
## (where it shallows, which way the shore lies), each chunk told where it lies and how cold.
const SEA_CELLS := 16
static var _sea_grid: ArrayMesh


func _build_sea() -> void:
	if _coast.is_empty():
		return
	var chunks := (N - 1) / CHUNK
	var mat: ShaderMaterial = null
	var w := CHUNK * STEP
	for cj in chunks:
		for ci in chunks:
			var wet := ocean
			if not wet:
				for j in range(cj * CHUNK, cj * CHUNK + CHUNK + 1, 2):
					for i in range(ci * CHUNK, ci * CHUNK + CHUNK + 1, 2):
						var k := j * N + i
						# (and where the wash runs up the beach)
						if _coast[k] < 20.0 and heights[k] < SEA_LEVEL + 0.6:
							wet = true
							break
					if wet:
						break
			if not wet:
				continue
			if mat == null:
				mat = _sea_material()
			var x0 := -HALF + ci * CHUNK * STEP
			var z0 := -HALF + cj * CHUNK * STEP
			var mi := MeshInstance3D.new()
			mi.mesh = _sea_mesh()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.material_override = mat
			mi.position = Vector3(x0, SEA_LEVEL, z0)
			# (the waves rise and fall up to a metre: not culled while they show)
			mi.extra_cull_margin = 2.0
			mi.set_instance_shader_parameter("chunk_at", Vector2(x0, z0))
			mi.set_instance_shader_parameter("cold4", Vector4(_cold_at(Vector3(x0, 0, z0)), _cold_at(Vector3(x0 + w, 0, z0)),
				_cold_at(Vector3(x0, 0, z0 + w)), _cold_at(Vector3(x0 + w, 0, z0 + w))))
			mi.set_instance_shader_parameter("murk4", Vector4(_murk_at(Vector3(x0, 0, z0)), _murk_at(Vector3(x0 + w, 0, z0)),
				_murk_at(Vector3(x0, 0, z0 + w)), _murk_at(Vector3(x0 + w, 0, z0 + w))))
			mi.name = "Sea_%d_%d" % [ci, cj]
			add_child(mi)


## This zone's sea material: the shared one (water_material("sea")) with its floor and shore
## distance as textures (one float per height sample).
func _sea_material() -> ShaderMaterial:
	var m: ShaderMaterial = water_material("sea").duplicate()
	m.set_shader_parameter("sea_floor", ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RF, heights.to_byte_array())))
	m.set_shader_parameter("sea_coast", ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RF, _wave_coast().to_byte_array())))
	m.set_shader_parameter("zone_half", HALF)
	m.set_shader_parameter("zone_step", STEP)
	m.set_shader_parameter("zone_n", float(N))
	return m


## The shore distance the breakers roll in by (shaders/waves: their crests are its lines):
## smoothed out at sea. Where the nearest shore changes (two beaches, a headland) the plain
## distance has a crease, and the crests met there at an angle, two sets of waves running
## different ways along a sharp line. Shrunk to 1/8 and grown back (about 16 m of blur), with
## the exact distance kept by the shore (the wash, the wet sand) and at the zone's edge (the
## next zone's waves meet these without a seam).
func _wave_coast() -> PackedFloat32Array:
	var img := Image.create_from_data(N, N, false, Image.FORMAT_RF, _coast.to_byte_array())
	img.resize(N / 8, N / 8, Image.INTERPOLATE_BILINEAR)
	img.resize(N, N, Image.INTERPOLATE_CUBIC)
	var soft := img.get_data().to_float32_array()
	var out := _coast.duplicate()
	for j in N:
		var ej := absf(-HALF + j * STEP)
		for i in N:
			var k := j * N + i
			var edge := maxf(ej, absf(-HALF + i * STEP))
			var w := smoothstep(6.0, 30.0, absf(_coast[k])) * (1.0 - smoothstep(HALF - 60.0, HALF - 20.0, edge))
			if w > 0.0:
				out[k] = lerpf(_coast[k], soft[k], w)
	return out


## The sea's grid: 64 m square from its corner, SEA_CELLS cells a side (shared by every chunk).
static func _sea_mesh() -> ArrayMesh:
	if _sea_grid == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var w := CHUNK * STEP
		var c := w / SEA_CELLS
		for j in SEA_CELLS + 1:
			for i in SEA_CELLS + 1:
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(i * c, 0, j * c))
		var r := SEA_CELLS + 1
		for j in SEA_CELLS:
			for i in SEA_CELLS:
				var a := j * r + i
				for q in [a, a + 1, a + r, a + 1, a + r + 1, a + r]:
					st.add_index(q)
		_sea_grid = st.commit()
	return _sea_grid


static var _water_mats := {}


## How cold the sea is at a zone-local point (0..1; shaders/water mixes in its cold colours):
## the lands' "cold_sea" (the North) blended between the zone centres around it, so it is the
## same on both sides of a zone's edge (no seam in the water). A sea zone counts as the land it
## lies in. _murk_at the same for "murk" (the unholy and undead lands: near-black water).
var _land_vals := {}


func _cold_at(local: Vector3) -> float:
	return _land_at(local, "cold_sea")


func _murk_at(local: Vector3) -> float:
	return _land_at(local, "murk")


func _land_at(local: Vector3, what: String) -> float:
	var c: Vector2i = zone.cell if zone else Vector2i.ZERO
	var fx := c.x + local.x / SIZE
	var fz := c.y + local.z / SIZE
	var i0 := floori(fx)
	var j0 := floori(fz)
	var tx := fx - i0
	var tz := fz - j0
	var v := func(i: int, j: int) -> float:
		var key := [what, Vector2i(i, j)]
		if not _land_vals.has(key):
			_land_vals[key] = float(ZoneTypes.TYPES[ZoneTypes.land_type_at(Vector2i(i, j), Game.seed)].get(what, 0.0))
		return _land_vals[key]
	var a := lerpf(v.call(i0, j0), v.call(i0 + 1, j0), smoothstep(0.0, 1.0, tx))
	var b := lerpf(v.call(i0, j0 + 1), v.call(i0 + 1, j0 + 1), smoothstep(0.0, 1.0, tx))
	return lerpf(a, b, smoothstep(0.0, 1.0, tz))


## The water's material (shaders/water), one for each kind, shared by every zone: "lake" and
## "river" alike (a river runs into its lake unseen), "sea" bluer, clearer, with bigger waves and
## foam lapping on the shore.
static func water_material(kind: String) -> ShaderMaterial:
	if not _water_mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/water.gdshader")
		var nt := NoiseTexture2D.new()
		nt.width = 256
		nt.height = 256
		nt.seamless = true
		nt.as_normal_map = true
		nt.bump_strength = 5.0 if kind == "sea" else 4.0
		var fn := FastNoiseLite.new()
		fn.frequency = 0.03
		nt.noise = fn
		m.set_shader_parameter("wave_normal", nt)
		if kind == "sea":
			m.set_shader_parameter("shallow", Color(0.14, 0.52, 0.52))
			m.set_shader_parameter("deep", Color(0.02, 0.13, 0.3))
			m.set_shader_parameter("clarity", 3.2)
			m.set_shader_parameter("deep_at", 16.0)
			m.set_shader_parameter("wave_scale", 14.0)
			m.set_shader_parameter("wave_depth", 0.7)
			m.set_shader_parameter("shore_foam", 0.07)
			m.set_shader_parameter("lapping", true)
		m.set_shader_parameter("river", kind == "river")
		m.set_shader_parameter("debug_view", water_debug)
		if kind == "river" or kind == "lake":
			# Its flecks of foam (a lake's: where a river runs in): patches where this noise is high (shaders/water: flecks).
			var ft := NoiseTexture2D.new()
			ft.width = 256
			ft.height = 256
			ft.seamless = true
			var ff := FastNoiseLite.new()
			ff.frequency = 0.045
			ff.fractal_octaves = 3
			ft.noise = ff
			m.set_shader_parameter("fleck_tex", ft)
		_water_mats[kind] = m
	return _water_mats[kind]


## Whether a point (zone-local) lies out past the sea's wall (Player._deep_water: off the end
## of a pier the hero came down there, and the wall kept him from the beach).
func past_sea_wall(x: float, z: float) -> bool:
	if _coast.is_empty() or ocean:
		return false
	# (on the wall's own grid, every second sample: it stands halfway between two of those)
	var i := clampi(roundi((x + HALF) / (STEP * 2.0)) * 2, 0, N - 1)
	var j := clampi(roundi((z + HALF) / (STEP * 2.0)) * 2, 0, N - 1)
	return _walled(i, j)


## Whether sample (i, j) lies out past the sea's wall: SEA_WALL_OUT m out from the shore
## (the hero swims in deep water: the wall only a last stop, far out), round a harbour's pier
## at least PIER_SWIM clear of it.
const SEA_WALL_OUT := 50.0
const PIER_SWIM := 16.0
func _walled(i: int, j: int) -> bool:
	var k := j * N + i
	if _coast[k] > -SEA_WALL_OUT or heights[k] >= SEA_LEVEL:
		return false                 # (and never across an island)
	if not harbor.is_empty():
		var p := Vector2(-HALF + i * STEP, -HALF + j * STEP)
		if _seg_dist(p, harbor.root, harbor.tip) < PIER_SWIM:
			return false
	return true


## The sea's wall: SEA_WALL_OUT m out from the shore (_walled), the hero and monsters stop
## (BORDER_LAYER: the camera's arm passes). Along the edges between walled and open 4 m cells,
## so it follows the shore; in small bodies (Scatter's reason: freeing one with all of them took
## long).
func _build_sea_wall() -> void:
	if _coast.is_empty() or ocean:
		return
	var deep := func(i: int, j: int) -> bool:
		return _walled(i, j)
	var bodies := {}
	var add := func(at: Vector3, size: Vector3) -> void:
		var key := Vector2i(floori(at.x / 160.0), floori(at.z / 160.0))
		var b: StaticBody3D = bodies.get(key)
		if b == null:
			b = StaticBody3D.new()
			b.name = "SeaWall_%d_%d" % [key.x, key.y]
			b.collision_layer = BORDER_LAYER
			b.collision_mask = 0
			add_child(b)
			bodies[key] = b
		var box := BoxShape3D.new()
		box.size = size
		var o := b.create_shape_owner(b)
		b.shape_owner_add_shape(o, box)
		b.shape_owner_set_transform(o, Transform3D(Basis(), at))
	var g := 2                            # (every second sample: 4 m cells)
	var cell := g * STEP
	var y := SEA_LEVEL - 2.0
	for j in range(0, N - g, g):
		for i in range(0, N - g, g):
			var here: bool = deep.call(i, j)
			var x := -HALF + i * STEP
			var z := -HALF + j * STEP
			if here != deep.call(i + g, j):
				add.call(Vector3(x + cell * 0.5, y, z), Vector3(0.6, 5.2, cell + 0.6))
			if here != deep.call(i, j + g):
				add.call(Vector3(x, y, z + cell * 0.5), Vector3(cell + 0.6, 5.2, 0.6))


## Where a road crosses a river: a bridge (Waterfront.bridge), its ends on the banks.
const BANK_REACH := 20               ## m a bridge's end goes on up a rising bank, at most
func _plan_bridges() -> void:
	bridges.clear()
	if rivers.is_empty():
		return
	var rv: Dictionary = rivers[0]
	var rp: PackedVector2Array = rv.pts
	for road in roads:
		for k in road.size() - 1:
			var a := road[k]
			var b := road[k + 1]
			for m in rp.size() - 1:
				var hit: Variant = Geometry2D.segment_intersects_segment(a, b, rp[m], rp[m + 1])
				if hit == null:
					continue
				var pos: Vector2 = hit
				if bridges.any(func(o): return pos.distance_to(o.pos) < 30.0 or _line_dist(pos, o.path) < 8.0):
					continue
				var across := absf((b - a).normalized().dot((rp[m + 1] - rp[m]).normalized()))
				if across > 0.96:
					continue                  # (the road runs along the river there, not across: a ford)
				if not _seas.is_empty() and _coast_sd(pos + _crag_origin).x < 25.0:
					continue                  # (at its mouth on the beach: none)
				# Along the road from where it leaves dry ground to where it comes out again (a
				# fixed span across the crossing left a bridge whose ends stood in the water where
				# the road met the river at a slant); its pieces follow the road's bends.
				var back := _road_walk(road, k, pos, -1)
				var fwd := _road_walk(road, k, pos, 1)
				if back.is_empty() or fwd.is_empty():
					continue
				back.reverse()
				var path := PackedVector2Array(back)
				path.append(pos)
				path.append_array(fwd)
				var d0 := (path[0] - path[1]).normalized()
				var d1 := (path[path.size() - 1] - path[path.size() - 2]).normalized()
				path.insert(0, path[0] + d0 * 2.0)                 # (onto the banks)
				path.append(path[path.size() - 1] + d1 * 2.0)
				# The deck over the water: high enough for the river, and level with the higher bank
				# at the water's edge (a river cut deep into the land: the road came down a bank 3-4 m
				# high to a bridge at its foot, which ended in that wall).
				var level: float = rv.levels[m]
				var top := maxf(level + 2.4, maxf(height_at(path[0].x, path[0].y), height_at(path[path.size() - 1].x, path[path.size() - 1].y)) + 0.5)
				# Each end on up the bank until it meets the deck, or on up a wall (it went on while
				# the ground rose at all: up a long slope 20 m, the deck as high as there, standing far
				# out over the road on both banks).
				for e in BANK_REACH:
					var nx: Vector2 = path[0] + d0
					var hf := height_at(path[0].x, path[0].y)
					var rise := height_at(nx.x, nx.y) - hf
					if rise < 0.1 or (hf >= top - 0.6 and rise < 0.25):
						break
					path.insert(0, nx)
				for e in BANK_REACH:
					var nx: Vector2 = path[path.size() - 1] + d1
					var hl := height_at(path[path.size() - 1].x, path[path.size() - 1].y)
					var rise := height_at(nx.x, nx.y) - hl
					if rise < 0.1 or (hl >= top - 0.6 and rise < 0.25):
						break
					path.append(nx)
				var h0 := height_at(path[0].x, path[0].y)
				var h1 := height_at(path[path.size() - 1].x, path[path.size() - 1].y)
				bridges.append({"pos": path[path.size() / 2], "path": path, "level": level, "h0": h0, "h1": h1,
					"top": maxf(top, maxf(h0, h1) + 0.5), "width": 4.2})


## Test (--feature-log): the ground every 2 m for 16 m on beyond a bridge's end (from `a` through `b`).
func _ground_beyond(a: Vector2, b: Vector2) -> String:
	var d := (b - a).normalized()
	var out := []
	for k in 9:
		var p := b + d * k * 2.0
		out.append("%.1f" % height_at(p.x, p.y))
	return " ".join(out)


## From pos on segment k of a road, along it (way: 1 on, -1 back), the points every metre to the
## first out of the water (river, lake, sea); empty if none within `reach` m.
func _road_walk(road: PackedVector2Array, k: int, pos: Vector2, way: int, reach := 30.0) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var p := pos
	var walked := 0.0
	var i := k + 1 if way > 0 else k                 # the point walked towards
	while walked < reach and i >= 0 and i < road.size():
		var to := road[i] - p
		if to.length() < 1.0:
			p = road[i]
			i += way
			continue
		p += to.normalized()
		walked += 1.0
		out.append(p)
		if lake_distance(p.x, p.y) > 0.5 and walked >= 3.0:
			return out                 # (just out of the water: a road can run along a bank)
	return []


func _build_bridges() -> void:
	if OS.get_cmdline_user_args().has("--feature-log") and not rivers.is_empty():
		var rp: PackedVector2Array = rivers[0].pts
		print("RIVER %s to %s (%s), %d bridges %s" % [zone.cell if zone else Vector2i.ZERO, rp[rp.size() - 1].snapped(Vector2.ONE), "a lake" if rivers[0].get("lake", false) else "the sea",
			bridges.size(), bridges.map(func(b): return b.pos.snapped(Vector2.ONE))])     # test
		for b in bridges:
			var pth: PackedVector2Array = b.path
			var o := zone.position if zone else Vector3.ZERO
			print("BRIDGE at %s level %.2f top %.2f ends %.2f / %.2f  ground beyond: %s / %s" % [(b.pos + Vector2(o.x, o.z)).snapped(Vector2.ONE), b.level, b.top, b.h0, b.h1,
				_ground_beyond(pth[1], pth[0]), _ground_beyond(pth[pth.size() - 2], pth[pth.size() - 1])])     # test
	for b in bridges:
		Waterfront.bridge(self, b, zone.type if zone else "grassland")
