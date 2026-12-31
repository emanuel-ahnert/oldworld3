class_name Scatter
extends Node3D
## Places trees, bushes and boulders on the terrain (design/world.md, section 3) as one
## MultiMeshInstance3D per kind and 64 m chunk, so far chunks can be culled and drop out of
## view. Trees get trunk collision, boulders a cylinder of their size (they block the way and
## line of sight).

const CHUNK := 64.0
## The trees with our own shaders go one by one, each by its own distance (shaders/far_fade): their
## chunks are kept this much farther (m, half a chunk's diagonal), or near ones went with the chunk.
const BEYOND := 45.0
var view_range := 160.0
var own_range := 1000.0        ## the land's own (zone info "view_range"), whatever the quality's is


## A new view range for the vegetation already placed.
func set_view(r: float) -> void:
	view_range = r
	for c in get_children():
		if c is MultiMeshInstance3D:
			(c as MultiMeshInstance3D).visibility_range_end = r + (BEYOND if c.has_meta("dithered") else 0.0)

## kind -> {path, height range (m), sink (m), trunk radius (m, 0 = no collision)}
const KINDS := {
	"beech": {"path": "res://assets/nature/beech.glb", "h": Vector2(12.0, 17.0), "sink": 0.2, "trunk": 0.4},
	"linden": {"path": "res://assets/nature/linden.glb", "h": Vector2(10.0, 14.0), "sink": 0.3, "trunk": 0.45},
	"birch": {"path": "res://assets/nature/birch.glb", "h": Vector2(9.0, 14.0), "sink": 0.2, "trunk": 0.25},
	"oak": {"path": "res://assets/nature/oak.glb", "h": Vector2(9.0, 13.0), "sink": 0.2, "trunk": 0.7},
	"palm": {"path": "res://assets/nature/palm.glb", "h": Vector2(7.0, 11.0), "sink": 0.2, "trunk": 0.3},
	"broadpalm": {"path": "res://assets/nature/broadpalm.glb", "h": Vector2(6.0, 9.0), "sink": 0.2, "trunk": 0.35},
	"cactus": {"path": "res://assets/nature/cactus.glb", "h": Vector2(3.0, 5.5), "sink": 0.3, "trunk": 0.35},
	"drybush": {"path": "res://assets/nature/drybush.glb", "h": Vector2(1.0, 1.8), "sink": 0.1, "trunk": 0.0},
	"olive": {"path": "res://assets/nature/olive.glb", "h": Vector2(5.0, 8.0), "sink": 0.2, "trunk": 0.4},
	"cypress": {"path": "res://assets/nature/cypress.glb", "h": Vector2(9.0, 14.0), "sink": 0.1, "trunk": 0.3},
	"lavender": {"path": "res://assets/nature/lavender.glb", "h": Vector2(0.6, 1.1), "sink": 0.05, "trunk": 0.0},
	"deadtree": {"path": "res://assets/nature/deadtree.glb", "h": Vector2(7.0, 11.0), "sink": 0.2, "trunk": 0.35},
	"darkpine": {"path": "res://assets/nature/darkpine.glb", "h": Vector2(11.0, 16.0), "sink": 0.2, "trunk": 0.35},
	"gravestone": {"path": "res://assets/props/gravestone.glb", "h": Vector2(0.8, 1.3), "sink": 0.1, "trunk": 0.0},
	"pine1": {"path": "res://assets/nature/pine.glb", "h": Vector2(11.0, 17.0), "sink": 0.2, "trunk": 0.35, "snow": 0.55},
	"pine2": {"path": "res://assets/nature/snowpine.glb", "h": Vector2(8.0, 12.0), "sink": 0.2, "trunk": 0.3, "snow": 0.85},
	"bush": {"path": "res://assets/nature/bush.glb", "h": Vector2(1.0, 1.8), "sink": 0.3, "trunk": 0.0},
	"deadbush": {"path": "res://assets/nature/thicket.glb", "h": Vector2(1.0, 1.7), "sink": 0.08, "trunk": 0.0},
	# What else grows among the Unholy lands' thickets (MIX), and gone brown in the Undead ones: tall
	# ragged shrubs, leafless thorns, low wine-dark bushes (tools/pipeline/tree.py).
	"gloomshrub": {"path": "res://assets/nature/gloomshrub.glb", "h": Vector2(2.0, 3.6), "sink": 0.1, "trunk": 0.0},
	"thornbush": {"path": "res://assets/nature/thornbush.glb", "h": Vector2(1.1, 2.4), "sink": 0.08, "trunk": 0.0},
	"bloodbush": {"path": "res://assets/nature/bloodbush.glb", "h": Vector2(0.6, 1.3), "sink": 0.06, "trunk": 0.0},
	"bigthicket": {"path": "res://assets/nature/thicket.glb", "h": Vector2(1.7, 2.5), "sink": 0.12, "trunk": 0.0, "tint": Color(0.82, 0.86, 0.95)},
	"sickshrub": {"path": "res://assets/nature/gloomshrub.glb", "h": Vector2(1.8, 3.2), "sink": 0.1, "trunk": 0.0, "tint": Color(1.25, 0.85, 0.5)},
	"boulder": {"path": "res://assets/nature/boulder.glb", "h": Vector2(0.8, 2.6), "sink": 0.25, "trunk": 0.0},
	# The Undead lands: rotting trees (generated), the thickets gone brown, fungus and bone piles
	# for bushes.
	"rottree": {"path": "res://assets/nature/rottree.glb", "h": Vector2(6.0, 9.5), "sink": 0.2, "trunk": 0.45},
	"sickbush": {"path": "res://assets/nature/thicket.glb", "h": Vector2(1.0, 1.7), "sink": 0.08, "trunk": 0.0, "tint": Color(0.95, 0.72, 0.42)},
	"fungus": {"path": "res://assets/nature/fungus.glb", "h": Vector2(0.7, 1.6), "sink": 0.05, "trunk": 0.0},
	"bonepile": {"path": "res://assets/nature/bonepile.glb", "h": Vector2(0.4, 0.8), "sink": 0.05, "trunk": 0.0},
	# Mushrooms as big as trees, spotted with rot (generated; the tall one recoloured from a red
	# toadstool: tools/pipeline/recolor.py).
	"shroomtree": {"path": "res://assets/nature/shroomtree.glb", "h": Vector2(5.0, 8.0), "sink": 0.15, "trunk": 0.7, "matte": true},
	"shroomtall": {"path": "res://assets/nature/shroomtall.glb", "h": Vector2(6.0, 9.5), "sink": 0.15, "trunk": 0.4, "matte": true, "tint": Color(0.8, 0.78, 0.7)},
	# The dead tree without its last leaves (the Undead lands: nothing green left).
	"baretree": {"path": "res://assets/nature/deadtree.glb", "h": Vector2(7.0, 11.0), "sink": 0.2, "trunk": 0.35, "bare": true},
	# Half-eaten bodies in the grass (generated), dirtied.
	"cadaver": {"path": "res://assets/nature/cadaver.glb", "h": Vector2(0.4, 0.5), "sink": 0.06, "trunk": 0.0, "tint": Color(0.78, 0.72, 0.62)},
}

## A land's bush is one of several kinds (kind -> shares, adding up to 1), by the spot it grows on (no
## draw of its own: everything else stays where it was), WIDE times as wide as its height asks.
const MIX := {
	"deadbush": {"deadbush": 0.38, "gloomshrub": 0.2, "thornbush": 0.17, "bloodbush": 0.15, "bigthicket": 0.1},
	"sickbush": {"sickbush": 0.45, "sickshrub": 0.25, "thornbush": 0.3},
}
const WIDE := Vector2(0.78, 1.3)

## How wide each model is at the ground (roots, low branches), as a fraction of its height
## (measured from the meshes). On a slope a wide base would hang in the air on the downhill side:
## the tree is sunk to the lowest point under it, or, when that is more than MAX_DROP m, a
## narrow-based tree of the zone grows there instead (or none).
const BASE := {"beech": 0.04, "linden": 0.05, "birch": 0.02, "oak": 0.12, "palm": 0.04, "broadpalm": 0.05, "cactus": 0.35,
	"olive": 0.1, "cypress": 0.02, "deadtree": 0.08, "darkpine": 0.06, "pine1": 0.06, "pine2": 0.08,
	"rottree": 0.5, "shroomtree": 0.15, "shroomtall": 0.15, "baretree": 0.08}
const MAX_DROP := 0.45

## Vegetation within x m of the camera is invisible, from y m on solid (dithered between).
const NEAR_FADE := Vector2(2.0, 5.5)
## The procedural trees (tools/pipeline/tree.py): their leaves get shaders/leaf, their bark
## shaders/bark (both bend in the wind: shaders/wind).
const CARD_TREES := ["beech", "linden", "birch", "oak", "olive", "cypress", "bush", "pine", "snowpine", "darkpine", "deadtree", "thicket", "gloomshrub", "thornbush", "bloodbush", "lavender", "palm", "broadpalm"]
## How much each gives in the wind (1: a beech; the bend grows with the tree's height, so small
## plants more to sway at all).
## Generated (not procedural) plants that sway too (shaders/sway): how much they give, how much
## their tops flutter (the dry bush; the palm was one, now procedural).
const SWAY := {"drybush": [2.5, 0.6]}
const WIND := {"birch": 1.25, "oak": 0.7, "olive": 0.8, "cypress": 0.55, "pine": 0.7, "snowpine": 0.7,
	"darkpine": 0.7, "deadtree": 0.45, "bush": 2.5, "thicket": 2.0, "gloomshrub": 1.6, "thornbush": 0.7, "bloodbush": 2.4, "lavender": 3.0, "palm": 0.85, "broadpalm": 0.8}

## Forest trees and how often each species is picked; the gnarled oak is the rare one.
const TREES := {"beech": 0.35, "linden": 0.3, "birch": 0.25, "oak": 0.1}

var counts := {}
## Crows perched in the trees (zone info "crows": the share of trees with some; the Undead
## lands): decoration only, no collision, not targetable. On the trees' perches (limbs, mushroom
## caps: Perches), CROW_SIZE m tall, 1-3 to a tree.
const CROW := "res://assets/nature/crow.glb"
const CROW_SIZE := 0.45
var _crows := 0.0
var _bird_count := 0           ## birds in the trees that fly about (zone info "birds", Birds)
var _bird_mix: Array = Birds.MIX
var _bird_trees: Array = []     ## the only kinds of trees they sit in (empty: any)
var _eyes := false             ## eyes flare up in the bushes (Unholy lands, BushEyes)
var forest: FastNoiseLite      ## forest density noise (also used by the enemy spawner)
var _trees: Dictionary = TREES
var _palm := "palm"            ## the palm of the oases (zone info "palm")


## avoid: spots kept clear by 9 m (shrines); avoid_big: by 45 m (pyramid groups).
func generate(terrain: Terrain, seed: int, avoid: Array[Vector3] = [], info: Dictionary = {}, avoid_big: Array[Vector3] = []) -> void:
	compute(terrain, seed, avoid, info, avoid_big)
	build()


var _placed := {}     ## kind -> {chunk key -> [[Transform3D, height]]} (compute -> build)
var _trunks := []     ## [origin, height, trunk radius] for the colliders


## Where everything grows: data only, safe on a worker thread (see ZoneManager).
func compute(terrain: Terrain, seed: int, avoid: Array[Vector3] = [], info: Dictionary = {}, avoid_big: Array[Vector3] = [], clearings: Array[Vector3] = []) -> void:
	_trees = info.get("trees", TREES)
	var density: float = info.get("tree_density", 1.0)
	var bushes: bool = info.get("bushes", true)
	var bush_kind: Variant = info.get("bush_kind", "bush")    ## a kind, or {kind: weight}
	var bush_density: float = info.get("bush_density", 1.0)
	var forest_min: float = info.get("forest_min", 0.62)       ## forest noise above this grows trees
	_eyes = info.get("eyes", false)
	_crows = float(info.get("crows", 0.0))
	_bird_count = int(info.get("birds", 0))
	_bird_mix = info.get("bird_mix", Birds.MIX)
	_bird_trees = info.get("bird_trees", [])
	var oasis: bool = info.get("oasis", false)        ## palms only by the water holes (and rings of them there)
	_palm = info.get("palm", "palm")                  ## the zone's palm (the Ancient Desert: the broad one)
	forest = FastNoiseLite.new()
	forest.seed = seed + 10
	forest.frequency = 1.0 / 90.0
	forest.fractal_octaves = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 11
	var placed := {}  # kind -> {chunk key -> Array[Transform3D]}
	for kind in KINDS:
		placed[kind] = {}
	_placed = placed
	_trunks.clear()

	var half := Terrain.SIZE / 2 - 4.0
	var step := 3.0
	var z := -half
	while z < half:
		var x := -half
		while x < half:
			var px := x + rng.randf_range(-1.4, 1.4)
			var pz := z + rng.randf_range(-1.4, 1.4)
			x += step
			var d := Vector2(px, pz).length()
			if d < Terrain.PLAZA_RADIUS + 18.0 or Palisade.on_wall(px, pz):
				continue
			var belt := terrain.belt(px, pz)              # (a border's dense forest: _dense_forest)
			if belt > 0.0 or terrain.road_distance(px, pz) < Terrain.ROAD_WIDTH + 2.0:
				continue
			if BorderWorks.stands_at(terrain, px, pz) or terrain.in_notch(px, pz):
				continue
			if (terrain.lake_distance(px, pz) < 4.0 and not terrain.on_island(px, pz)) or terrain.barren(px, pz):
				continue
			if terrain.beach_at(px, pz) > 0.0 and not terrain.on_island(px, pz):
				continue                         # (nothing grows on the sea's sand)
			var blocked := false
			for q in avoid:
				if Vector2(px - q.x, pz - q.z).length() < 9.0:
					blocked = true
			for q in avoid_big:
				if Vector2(px - q.x, pz - q.z).length() < 45.0:
					blocked = true
			for q in clearings:
				if Vector2(px - q.x, pz - q.z).length() < Graveyard.CLEARING:
					blocked = true
			if blocked:
				continue
			if terrain.normal_at(px, pz).y < 0.8:
				continue
			var edge := maxf(absf(px), absf(pz))
			var f := forest.get_noise_2d(px, pz) * 0.5 + 0.5
			if terrain.border_water(px, pz) > 60.0 and not terrain.on_pass(px, pz):         # forest band toward the border (not all along its rivers, nor on a pass: the view over both lands)
				f = maxf(f, smoothstep(Terrain.HALF - 51.0, Terrain.HALF - 21.0, edge))
			var r := rng.randf()
			var kind := ""
			if f > forest_min and r < (f - forest_min) * 1.6 * density:
				kind = _pick_tree(rng.randf())
				if oasis and kind == _palm and terrain.lake_distance(px, pz) > OASIS_REACH:
					kind = _pick_other(_palm, rng.randf())          # palms only by the water
			elif bushes and r < (0.012 + f * 0.03) * bush_density:
				kind = bush_kind if bush_kind is String else _pick(bush_kind, rng.randf())
			elif r > 0.995:
				kind = "boulder"
			if kind == "":
				continue
			var wide := 1.0
			if MIX.has(kind):
				var at := absi(hash([roundi(px * 10.0), roundi(pz * 10.0), "bush"]))
				kind = _pick(MIX[kind], (at % 1000) / 1000.0)
				wide = lerpf(WIDE.x, WIDE.y, ((at / 1000) % 1000) / 1000.0)
			var key := Vector2i(floori(px / CHUNK), floori(pz / CHUNK))
			if not placed[kind].has(key):
				placed[kind][key] = []
			var spec: Dictionary = KINDS[kind]
			var hgt := rng.randf_range(spec.h.x, spec.h.y)
			var ground := terrain.height_at(px, pz)
			var drop := _drop(terrain, px, pz, ground, float(BASE.get(kind, 0.0)) * hgt)
			if drop > MAX_DROP:
				# Too steep for this tree's wide base: the narrowest tree of the zone, if it fits.
				var alt := _narrowest()
				if alt == "" or alt == kind:
					continue
				kind = alt
				spec = KINDS[kind]
				hgt = rng.randf_range(spec.h.x, spec.h.y)
				drop = _drop(terrain, px, pz, ground, float(BASE.get(kind, 0.0)) * hgt)
				if drop > MAX_DROP:
					continue
				key = Vector2i(floori(px / CHUNK), floori(pz / CHUNK))
				if not placed[kind].has(key):
					placed[kind][key] = []
			var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(wide, 1.0, wide)), Vector3(px, ground - spec.sink - drop, pz))
			placed[kind][key].append([t, hgt])
			if spec.trunk > 0.0:
				_trunks.append([t.origin, hgt, float(spec.trunk)])
		z += step
	if oasis:
		_oases(terrain, rng, placed)
	_dense_forest(terrain, info, avoid + clearings, seed)
	_rapids(terrain)


## What closes the borders' dense forests (ZoneBorder) between the trees at the line, per land: [kind, height
## (m)], as shares of all of it; and what grows under the trees before that.
const THICKET := {
	"grassland": {"bush": Vector2(2.3, 3.6)},
	"north": {"pine2": Vector2(3.2, 6.0)},
	"mediterranean": {"bush": Vector2(2.2, 3.4), "olive": Vector2(3.4, 4.6)},
	"unholy": {"bigthicket": Vector2(2.4, 3.6), "gloomshrub": Vector2(2.8, 4.2), "thornbush": Vector2(2.4, 3.6)},
	"undead": {"sickshrub": Vector2(2.8, 4.2), "thornbush": Vector2(2.6, 3.8), "sickbush": Vector2(2.2, 3.2)},
}


## A border's dense forest: trees closer and closer towards the line, undergrowth between them, and
## along the line itself thickets as high as two men, shoulder to shoulder (Terrain.WOOD_WALL: solid).
## The trees come right up to the road and meet over it.
func _dense_forest(terrain: Terrain, info: Dictionary, avoid: Array[Vector3], seed: int) -> void:
	var land := terrain.zone.type if terrain.zone else "grassland"
	if not THICKET.has(land):
		return
	var thick: Dictionary = THICKET[land]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 12
	for side in 4:
		var bd := terrain.borders[side]
		if bd == null or bd.kind != ZoneBorder.Kind.FOREST:
			continue
		# The other land's trees and thickets stand among this one's, more of them towards the line.
		var there: String = bd.lands[1 if side == 0 or side == 2 else 0]
		var thick2: Dictionary = THICKET.get(there, thick)
		var trees2: Dictionary = ZoneTypes.TYPES[there].get("trees", TREES)
		var foreign := func(p: Vector2, t: float) -> bool:
			return there != land and rng.randf() < (0.85 if terrain.seam(p.x, p.y) < 0.0 else 0.42 * (1.0 - smoothstep(2.0, 34.0, t)))
		var out := Vector2(Terrain.SIDES[side])
		var along := Vector2(absf(out.y), absf(out.x))
		var put := func(kind: String, p: Vector2, hgt: float, solid: bool) -> void:
			if maxf(absf(p.x), absf(p.y)) > Terrain.HALF - 0.3:
				return
			if terrain.lake_distance(p.x, p.y) < 2.5 or terrain.beach_at(p.x, p.y) > 0.0:
				return
			for q in avoid:
				if absf(p.x - q.x) < 9.0 and absf(p.y - q.z) < 9.0:
					return
			var spec: Dictionary = KINDS[kind]
			var ground := terrain.height_at(p.x, p.y)
			var drop := minf(_drop(terrain, p.x, p.y, ground, float(BASE.get(kind, 0.15)) * hgt), 1.2)
			var at := Vector3(p.x, ground - float(spec.sink) - drop, p.y)
			var wide := rng.randf_range(0.95, 1.3) if not solid else 1.0
			var key := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
			if not _placed[kind].has(key):
				_placed[kind][key] = []
			_placed[kind][key].append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(wide, 1.0, wide)), at), hgt])
			if solid and float(spec.trunk) > 0.0:
				_trunks.append([at, hgt, float(spec.trunk)])
		var s := -Terrain.HALF + 2.0
		while s < Terrain.HALF - 2.0:
			var deep := bd.wood[ZoneBorder.at(s)]
			if deep < 6.0:
				s += 2.0
				continue
			# The thickets on the line: two rows, one behind the other.
			for row in 2:
				var p := out * (Terrain.HALF - 1.0 - row * 2.1 - rng.randf_range(0.0, 0.8)) + along * (s + rng.randf_range(-0.5, 0.5))
				if deep > 12.0 and terrain.road_distance(p.x, p.y) > Terrain.WOOD_GAP - 0.4:
					var of := thick2 if foreign.call(p, 0.0) else thick
					var kind: String = of.keys()[rng.randi() % of.size()]
					var h: Vector2 = of[kind]
					put.call(kind, p, rng.randf_range(h.x, h.y), false)
			s += 2.0
		# The forest before them.
		s = -Terrain.HALF + 2.0
		while s < Terrain.HALF - 2.0:
			var deep := bd.wood[ZoneBorder.at(s)]
			var t := 2.0
			while t < deep:
				var p := out * (Terrain.HALF - t - rng.randf_range(-1.3, 1.3)) + along * (s + rng.randf_range(-1.3, 1.3))
				var near := 1.0 - t / deep
				var alien: bool = foreign.call(p, t)
				t += 3.6
				var r := rng.randf()
				var rd := terrain.road_distance(p.x, p.y)
				if r < 0.2 + 0.4 * near:
					if rd > 4.4:
						var kind := _pick_tree(rng.randf(), trees2 if alien else _trees)
						var h: Vector2 = KINDS[kind].h
						put.call(kind, p, rng.randf_range(lerpf(h.x, h.y, 0.3), h.y * 1.1), true)
				elif r < 0.3 + 0.55 * near and rd > 5.0:
					var of := thick2 if alien else thick
					var kind: String = of.keys()[rng.randi() % of.size()]
					var h: Vector2 = of[kind]
					put.call(kind, p, rng.randf_range(h.x, h.y) * lerpf(0.4, 0.75, near), false)
			s += 3.6


## The rocks the borders' rivers break on at their rapids (each zone those in its own half).
func _rapids(terrain: Terrain) -> void:
	for side in 4:
		var bd := terrain.borders[side]
		if bd == null or bd.kind != ZoneBorder.Kind.RIVER or terrain.zone == null:
			continue
		var own := bd.side_of(terrain.zone.cell)
		var rng := RandomNumberGenerator.new()
		rng.seed = bd.rseed + 9
		# (a waterfall's: round the foot of the cliff, either side of where it strikes)
		var places: Array[float] = bd.rapids.duplicate()
		if bd.falls:
			places.append(bd.falls_s)
		for at_s in places:
			var pool := bd.falls and at_s == bd.falls_s
			for k in 9:
				var s := at_s + rng.randf_range(-15.0, 11.0) * bd.down
				var x := rng.randf_range(-0.85, 0.85)
				var over := rng.randf_range(0.3, 1.3)
				var turn := rng.randf() * TAU
				if pool:
					s = at_s + rng.randf_range(1.0, 14.0) * bd.down
					x = signf(x) * lerpf(0.62, 0.95, absf(x))
					over += 0.5
				var a := ZoneBorder.at(s)
				var t := bd.cen[a] + x * bd.wid[a]
				if bd.wid[a] < 5.0 or signf(t) != own or absf(t) < 1.0 or absf(s) > Terrain.HALF - 4.0:
					continue
				var p := Vector2(Terrain.SIDES[side]) * (Terrain.HALF - absf(t)) + (Vector2(0, s) if side < 2 else Vector2(s, 0))
				var ground := terrain.height_at(p.x, p.y)
				if ground > bd.lev[a] or not terrain._coast.is_empty() and terrain.sea_distance(p.x, p.y) < 20.0:
					continue
				var key := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
				if not _placed["boulder"].has(key):
					_placed["boulder"][key] = []
				_placed["boulder"][key].append([Transform3D(Basis(Vector3.UP, turn), Vector3(p.x, ground - 0.5, p.y)), bd.lev[a] + over - ground + 0.5])


## The trunks', boulders' and canopies' colliders: shapes on static bodies, one per COLLIDER_CELL
## square and kind, straight on the body (shape owners, no CollisionShape3D nodes). One body with
## all of a zone's ~12500 shape nodes took about a second to free (each removal walks all the
## others): the freeze on leaving a zone behind. Small bodies, each freed on its own
## (Zones._free_some), cost under a millisecond apiece.
const COLLIDER_CELL := 160.0
var _bodies := {}


func _collide(kind: String, at: Vector3, shape: Shape3D) -> void:
	var key := [kind, floori(at.x / COLLIDER_CELL), floori(at.z / COLLIDER_CELL)]
	var b: StaticBody3D = _bodies.get(key)
	if b == null:
		b = StaticBody3D.new()
		b.name = "%s_%d_%d" % key
		if kind == "CanopyCollision":
			# Canopies only stop the camera (layer 8), so it doesn't end up inside the foliage.
			b.collision_layer = 8
			b.collision_mask = 0
		add_child(b)
		_bodies[key] = b
	var o := b.create_shape_owner(b)
	b.shape_owner_add_shape(o, shape)
	b.shape_owner_set_transform(o, Transform3D(Basis(), at))


## Multimeshes and colliders from compute()'s data: on the main thread.
func build() -> void:
	_bodies.clear()
	var placed := _placed
	for ti in _trunks.size():
		if ti % 256 == 0:
			Zone.breathe()
		var tr: Array = _trunks[ti]
		var origin: Vector3 = tr[0]
		var hgt: float = tr[1]
		var cyl := CylinderShape3D.new()
		cyl.radius = tr[2]
		cyl.height = 4.0
		_collide("TreeCollision", origin + Vector3(0, 2.0, 0), cyl)
		var sph := SphereShape3D.new()
		sph.radius = hgt * 0.28
		_collide("CanopyCollision", origin + Vector3(0, hgt * 0.62, 0), sph)
	var crow_model := _load_mesh(CROW) if _crows > 0.0 and ResourceLoader.exists(CROW) else {}
	var crows := {}          ## chunk key -> [Transform3D]
	var birds: Birds = null
	if _bird_count > 0:
		birds = Birds.new()
		birds.name = "Birds"
		birds.count = _bird_count
		birds.mix = _bird_mix
	for kind in KINDS:
		var spec: Dictionary = KINDS[kind]
		if not ResourceLoader.exists(spec.path):
			push_warning("scatter: missing %s" % spec.path)
			continue
		var model := _load_mesh(spec.path, spec.get("tint", Color.WHITE), float(spec.get("snow", 0.0)), bool(spec.get("bare", false)), bool(spec.get("matte", false)), own_range)
		if model.is_empty():
			continue
		var mesh: Mesh = model.mesh
		var aabb: AABB = model.aabb
		var base := String(spec.path).get_file().get_basename()
		var perches: Dictionary = Perches.of(base) if float(spec.trunk) > 0.0 and (birds != null or not crow_model.is_empty()) else {}
		var crow_perches: Array = perches.get("middle", [])
		var birds_here: bool = birds != null and not perches.is_empty() and (_bird_trees.is_empty() or kind in _bird_trees)
		var give := float(WIND.get(base, 1.0)) if base in CARD_TREES else 0.0      # (the generated ones stand still in the wind)
		counts[kind] = 0
		var dithered := range(mesh.get_surface_count()).all(func(i): return mesh.surface_get_material(i) is ShaderMaterial)
		for key in placed[kind]:
			var list: Array = placed[kind][key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = list.size()
			var mmi := MultiMeshInstance3D.new()
			Zone.breathe()
			var xf := []
			xf.resize(list.size())
			for k in list.size():
				var t: Transform3D = list[k][0]
				var s: float = list[k][1] / aabb.size.y
				# Scale to the wanted height and put the model's bottom on the ground.
				var local := Transform3D(Basis().scaled(Vector3.ONE * s), Vector3(-aabb.get_center().x * s, -aabb.position.y * s, -aabb.get_center().z * s))
				xf[k] = t * local
				if not crow_model.is_empty() and not crow_perches.is_empty():
					_perch_crows(xf[k], crow_perches, crow_model, t.origin, crows, key)
				if birds_here:
					birds.trees.append([xf[k], perches, t.origin, float(list[k][1]), give, mmi])
				if kind == "boulder":
					# Boulders block like walls (the hero, monsters, line of sight): a cylinder a
					# little inside the rock's footprint, as tall as it stands out of the ground.
					var cy := CylinderShape3D.new()
					cy.radius = maxf(0.3, 0.5 * maxf(aabb.size.x, aabb.size.z) * s * 0.85)
					cy.height = maxf(0.5, float(list[k][1]) - float(spec.sink))
					_collide("TreeCollision", t.origin + Vector3(0, float(spec.sink) + cy.height * 0.5, 0), cy)
			if dithered:
				mmi.set_meta("dithered", true)
			World.mm_fill(mm, xf)
			mmi.multimesh = mm
			mmi.visibility_range_end = view_range + (BEYOND if dithered else 0.0)
			if not dithered:
				mmi.visibility_range_end_margin = 20.0
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			mmi.name = "%s_%d_%d" % [kind, key.x, key.y]
			add_child(mmi)
			counts[kind] += list.size()
	if not crow_model.is_empty():
		counts["crow"] = 0
		for key in crows:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = crow_model.mesh
			mm.instance_count = crows[key].size()
			World.mm_fill(mm, crows[key])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = minf(view_range, 60.0)
			mmi.visibility_range_end_margin = 10.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			mmi.name = "crow_%d_%d" % [key.x, key.y]
			add_child(mmi)
			counts["crow"] += crows[key].size()
	if birds:
		add_child(birds)
	if _eyes:
		var eyes := BushEyes.new()
		eyes.name = "BushEyes"
		for kind: String in ["deadbush", "bigthicket", "gloomshrub", "bloodbush"]:      # (not in the bare thorns)
			for key in placed[kind]:
				for it: Array in placed[kind][key]:
					eyes.spots.append([(it[0] as Transform3D).origin, it[1]])
		add_child(eyes)


## 1-3 crows on a tree (placed by its transform `tree`, the model's perches), for _crows of the
## trees; the same ones each time (seeded by the tree's spot).
func _perch_crows(tree: Transform3D, perch: Array, crow: Dictionary, at: Vector3, crows: Dictionary, key: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([roundi(at.x * 10.0), roundi(at.z * 10.0), "crows"])
	if rng.randf() >= _crows:
		return
	var aabb: AABB = crow.aabb
	var s := CROW_SIZE / aabb.size.y
	if not crows.has(key):
		crows[key] = []
	var first := rng.randi() % perch.size()
	for i in mini(rng.randi_range(1, 3), perch.size()):
		var on: Array = perch[(first + i) % perch.size()]
		var p := tree * (on[0] as Vector3)
		var b := Basis(Vector3.UP, Perches.facing(tree, on) + rng.randf_range(-0.25, 0.25)).scaled(Vector3.ONE * s)
		var off := b * Vector3(-aabb.get_center().x, -aabb.position.y, -aabb.get_center().z)
		crows[key].append(Transform3D(b, p + off))


## First mesh of a glTF scene and its bounds. Generated models are a single mesh on an
## untransformed node, so the node transform is ignored.
## The prepared tree models, path + tint + snow -> {mesh, aabb}: shared by all zones. (Made anew
## for each zone, every tree model's whole geometry went to the GPU again each time a zone was
## built: frames of 100+ ms on the main thread, where those uploads are done.)
static var _models := {}


## own_end: the land's own view range (shaders/far_fade).
func _load_mesh(path: String, tint := Color.WHITE, snow := 0.0, bare := false, matte := false, own_end := 0.0) -> Dictionary:
	var key := "%s|%s|%.3f|%s|%s|%.0f" % [path, tint, snow, bare, matte, own_end]
	if not _models.has(key):
		_models[key] = _make_mesh(path, tint, snow, bare, matte)
		if _models[key].has("mesh"):
			var mesh: Mesh = _models[key].mesh
			for i in mesh.get_surface_count():
				if mesh.surface_get_material(i) is ShaderMaterial:
					(mesh.surface_get_material(i) as ShaderMaterial).set_shader_parameter("own_end", own_end)
	return _models[key]


## bare: without the leaf cards (the double-sided surfaces). matte: no metal, no shine (the
## mushroom caps came out like gilded metal).
func _make_mesh(path: String, tint: Color, snow: float, bare := false, matte := false) -> Dictionary:
	var scene: Node3D = load(path).instantiate()
	var found := scene.find_children("*", "MeshInstance3D", true, false)
	if found.is_empty():
		scene.free()
		return {}
	var mi: MeshInstance3D = found[0]
	var mesh := mi.mesh
	var aabb := mesh.get_aabb()
	scene.free()
	# Every material a copy: recolored by `tint` (e.g. the Unholy pines came out frosty), and
	# dithered out close to the camera (gone within NEAR_FADE.x m, solid from NEAR_FADE.y m), so
	# a camera pushed into a crown sees through the branches instead of a dark wall of them.
	mesh = mesh.duplicate()
	if bare and mesh is ArrayMesh:
		var am := mesh as ArrayMesh
		for i in range(am.get_surface_count() - 1, -1, -1):
			var lm := am.surface_get_material(i) as BaseMaterial3D
			if lm and lm.cull_mode == BaseMaterial3D.CULL_DISABLED:
				am.surface_remove(i)
	var base := path.get_file().get_basename()
	var cards := base in CARD_TREES
	var box := Vector4(aabb.get_center().x, aabb.position.y, aabb.get_center().z, aabb.size.y)
	var give := float(WIND.get(base, 1.0))
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		if cards and m is BaseMaterial3D and (m as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED:
			# The leaves: one double-sided card per sprig (shaders/leaf).
			mesh.surface_set_material(i, leaf_material(m, tint, snow, box, give))
		elif cards and m is BaseMaterial3D:
			mesh.surface_set_material(i, bark_material(m, tint, box, give))
		elif SWAY.has(base) and m is BaseMaterial3D:
			mesh.surface_set_material(i, _sway_material(m, tint, box, SWAY[base]))
		elif m is BaseMaterial3D:
			var c := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
			if tint != Color.WHITE:
				c.albedo_color = c.albedo_color * tint
			if matte:
				c.metallic = 0.0
				c.metallic_texture = null
				c.roughness = 0.9
				c.roughness_texture = null
			c.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
			c.distance_fade_min_distance = NEAR_FADE.x
			c.distance_fade_max_distance = NEAR_FADE.y
			mesh.surface_set_material(i, c)
	return {"mesh": mesh, "aabb": aabb}


## One of the plants with the finer textures (tree.py "fine").
static func _is_fine(m: BaseMaterial3D) -> bool:
	return m.albedo_texture != null and m.albedo_texture.resource_path.get_file().get_slice("_", 0) in ["beech", "linden", "birch", "oak", "bush"]


## The leaves of a procedural tree (its glTF material: texture, color, roughness) as
## shaders/leaf; box: the model's foot (x, y, z) and height, for the wind (w 0: none).
static func leaf_material(m: BaseMaterial3D, tint := Color.WHITE, snow := 0.0, box := Vector4.ZERO, give := 1.0) -> ShaderMaterial:
	var lm := ShaderMaterial.new()
	lm.shader = preload("res://shaders/leaf.gdshader")
	lm.set_shader_parameter("albedo_tex", m.albedo_texture)
	lm.set_shader_parameter("tint", m.albedo_color * tint)
	lm.set_shader_parameter("roughness", m.roughness)
	lm.set_shader_parameter("near_fade", NEAR_FADE)
	lm.set_shader_parameter("snow", snow)          # the North's pines: snow on what faces up
	lm.set_shader_parameter("wind_box", box)
	lm.set_shader_parameter("wind_amount", give)
	if _is_fine(m):
		lm.set_shader_parameter("glow", 0.55)
		lm.set_shader_parameter("fine", 1.0)
	return lm


## Its bark, as shaders/bark (bending with the leaves).
static func bark_material(m: BaseMaterial3D, tint := Color.WHITE, box := Vector4.ZERO, give := 1.0) -> ShaderMaterial:
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://shaders/bark.gdshader")
	bm.set_shader_parameter("albedo_tex", m.albedo_texture)
	bm.set_shader_parameter("tint", m.albedo_color * tint)
	bm.set_shader_parameter("roughness", m.roughness)
	bm.set_shader_parameter("near_fade", NEAR_FADE)
	bm.set_shader_parameter("wind_box", box)
	bm.set_shader_parameter("wind_amount", give)
	if _is_fine(m):
		bm.set_shader_parameter("relief", 0.006 if "beech" in m.albedo_texture.resource_path or "birch" in m.albedo_texture.resource_path else 0.03)
	return bm


## A generated plant's material as shaders/sway (in the wind); give: [how much, flutter].
static func _sway_material(m: BaseMaterial3D, tint: Color, box: Vector4, give: Array) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/sway.gdshader")
	sm.set_shader_parameter("albedo_tex", m.albedo_texture)
	sm.set_shader_parameter("tint", m.albedo_color * tint)
	if m.roughness_texture:
		sm.set_shader_parameter("mr_tex", m.roughness_texture)
	sm.set_shader_parameter("metallic", m.metallic if m.metallic_texture else 0.0)
	sm.set_shader_parameter("roughness", m.roughness)
	sm.set_shader_parameter("near_fade", NEAR_FADE)
	sm.set_shader_parameter("wind_box", box)
	sm.set_shader_parameter("wind_amount", float(give[0]))
	sm.set_shader_parameter("flutter", float(give[1]))
	return sm


func _pick(weights: Dictionary, r: float) -> String:
	var acc := 0.0
	for k in weights:
		acc += float(weights[k])
		if r < acc:
			return k
	return weights.keys()[-1]


## How far the ground falls below `ground` (at the middle) within `radius` m: 8 points on the
## circle and 4 halfway.
func _drop(terrain: Terrain, x: float, z: float, ground: float, radius: float) -> float:
	if radius < 0.3:
		return 0.0
	var low := ground
	for k in 12:
		var r := radius if k < 8 else radius * 0.5
		var a := TAU * k / (8.0 if k < 8 else 4.0)
		low = minf(low, terrain.height_at(x + cos(a) * r, z + sin(a) * r))
	return ground - low


## The zone's tree with the narrowest base ("" without trees).
func _narrowest() -> String:
	var best := ""
	for k in _trees:
		if best == "" or float(BASE.get(k, 0.0)) < float(BASE.get(best, 0.0)):
			best = k
	return best


## The desert's oases: palms in a ring round every water hole, 2-12 m from its edge, on the
## level and off the roads.
const OASIS_REACH := 25.0


func _oases(terrain: Terrain, rng: RandomNumberGenerator, placed: Dictionary) -> void:
	if not KINDS.has(_palm):
		return
	var spec: Dictionary = KINDS[_palm]
	for l: Dictionary in terrain.lakes:
		var c: Vector2 = l.center
		var r := float(l.radius)
		var n := rng.randi_range(8, 14)
		for k in n * 3:
			if n <= 0:
				break
			var a := rng.randf() * TAU
			var d := r + rng.randf_range(2.0, 12.0)
			var px := c.x + cos(a) * d
			var pz := c.y + sin(a) * d
			var ld := terrain.lake_distance(px, pz)
			if ld < 2.0 or ld > 14.0 or terrain.road_distance(px, pz) < Terrain.ROAD_WIDTH + 2.0 or terrain.normal_at(px, pz).y < 0.85:
				continue
			var hgt := rng.randf_range(spec.h.x, spec.h.y)
			var ground := terrain.height_at(px, pz)
			var key := Vector2i(floori(px / CHUNK), floori(pz / CHUNK))
			if not placed[_palm].has(key):
				placed[_palm][key] = []
			var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.08, 0.08)), Vector3(px, ground - spec.sink, pz))
			placed[_palm][key].append([t, hgt])
			_trunks.append([t.origin, hgt, float(spec.trunk)])
			n -= 1


## A tree of the zone's kinds other than `not_kind` (weights among the rest).
func _pick_other(not_kind: String, r: float) -> String:
	var total := 0.0
	for kind in _trees:
		if kind != not_kind:
			total += float(_trees[kind])
	if total <= 0.0:
		return not_kind
	r *= total
	for kind in _trees:
		if kind == not_kind:
			continue
		if r < float(_trees[kind]):
			return kind
		r -= float(_trees[kind])
	return not_kind


func _pick_tree(r: float, from := _trees) -> String:
	for kind in from:
		if r < float(from[kind]):
			return kind
		r -= float(from[kind])
	return from.keys()[0]
