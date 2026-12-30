class_name Zone
extends Node3D
## One zone of the world grid (design/world.md): terrain, settlement, vegetation and enemies,
## all in zone-local coordinates; the node sits at the zone's place in the world.

var cell := Vector2i.ZERO
var type := "grassland"
var info: Dictionary
var difficulty := 1
var zone_name := ""
var town_name := ""          ## its settlement's own name (ZoneNames.town)
var terrain: Terrain
var settlement: Settlement
var scatter: Scatter
var spawner: Spawner
var enemies: Array[Enemy] = []
var chests: Array[Chest] = []
var landmarks: Array[Vector3] = []   ## pyramid groups (Ancient Desert), zone-local
var graveyards: Array[Vector3] = []  ## graveyards (Unholy lands), zone-local
var farms: Array[Dictionary] = []     ## {pos, yaw}: farms (Farm), zone-local
var ruins: Array[Dictionary] = []     ## {pos, yaw, model, size}: abandoned houses in the wild (Ruins), zone-local
var mine := {}                  ## the old mine's place at a mountain's foot {pos, yaw} (SideQuests.Mine), zone-local; {} none
var dungeons: Array[Dictionary] = []  ## {kind, pos, yaw}: dungeon entrances (design/dungeons.md), zone-local
var bare: Array[Vector2] = []         ## zone-local x, z kept free of grass and tufts (BARE_R m round): the golden figure
const BARE_R := 0.8


## Rectangles kept bare too, zone-local: [center (Vector2), yaw, half size (Vector2)]: a floor
## built over the ground (the blacksmith's smithy), the grass came up through it.
var bare_rects: Array = []


func any_bare() -> bool:
	return not bare.is_empty() or not bare_rects.is_empty()


func bare_at(x: float, z: float) -> bool:
	for r: Array in bare_rects:
		var l := (Vector2(x, z) - (r[0] as Vector2)).rotated(float(r[1]))
		if absf(l.x) < (r[2] as Vector2).x and absf(l.y) < (r[2] as Vector2).y:
			return true
	for b in bare:
		if absf(b.x - x) < BARE_R and absf(b.y - z) < BARE_R and Vector2(b.x - x, b.y - z).length() < BARE_R:
			return true
	return false


var _seed := 0
var _with_enemies := true
const STEPS := 4

## Building a zone in the background, gently: Godot runs the rendering calls a thread makes
## (meshes, materials, instances) queued, on the main thread, all those made since the last
## frame at once. Built flat out, a zone's thousands of them came in a few lumps: frames of
## 100-150 ms. So the building thread works BREATH ms, then waits for the next frame
## (breathe(), called between its pieces), and each frame gets only a little of it.
const BREATH := 8.0
static var _breath_from := 0
## The main thread is waiting for the building thread (quitting, or ensure()): no frames come
## now, so it mustn't wait for one, and it stops after the piece it is at.
static var hurry := false
var steps_done := 0              ## build steps done (ensure() finishes the rest)


## now: wait for the next frame anyway (after a batch of new meshes: their upload is what costs).
static func breathe(now := false) -> void:
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		return                                 # (built at once on the main thread: ensure)
	if hurry or (not now and (Time.get_ticks_usec() - _breath_from) / 1000.0 < BREATH):
		return
	var f := Engine.get_process_frames()
	while Engine.get_process_frames() == f and not hurry:
		OS.delay_msec(1)
	_breath_from = Time.get_ticks_usec()


## Builds the whole zone at once (the start zone; blocks).
func build(p_cell: Vector2i, world_seed: int, with_enemies := true) -> void:
	compute(p_cell, world_seed, with_enemies)
	for i in STEPS:
		build_step(i)


## The data part: terrain heights, landmarks, where trees grow. No rendering objects are made
## here, so it runs on a worker thread while the game renders; making meshes and loading models
## on a worker deadlocked against the renderer compiling a new material.
func compute(p_cell: Vector2i, world_seed: int, with_enemies := true) -> void:
	cell = p_cell
	type = ZoneTypes.type_at(cell, world_seed)
	info = ZoneTypes.TYPES[type]
	difficulty = ZoneTypes.difficulty(cell)
	position = Vector3(cell.x * Terrain.SIZE, 0, cell.y * Terrain.SIZE)
	var seed := hash([world_seed, cell.x, cell.y])
	zone_name = ZoneNames.make(info.names, seed)
	town_name = ZoneNames.town(info.names, seed, zone_name)
	name = "Zone_%d_%d" % [cell.x, cell.y]

	_seed = seed
	_with_enemies = with_enemies
	terrain = Terrain.new()
	terrain.name = "Terrain"
	terrain.compute(seed, self, world_seed)
	if type == "ocean":
		return                         # the sea: its floor and water only (no town, trees or monsters)
	landmarks = Settlement.landmark_spots(terrain, info, seed)
	scatter = Scatter.new()
	scatter.name = "Scatter"
	scatter.own_range = float(info.get("view_range", 1000.0))
	scatter.view_range = minf(World.view_range, scatter.own_range)
	graveyards = Graveyard.spots(terrain, int(info.get("graveyards", 0)), seed)
	dungeons = Dungeon.spots(terrain, info, seed, landmarks + graveyards, landmarks)
	var taken: Array[Vector3] = landmarks + graveyards
	for dg in dungeons:
		taken.append(dg.pos)
	farms = Farm.spots(terrain, info, seed, taken)
	for f in farms:
		taken.append(f.pos)
	ruins = Ruins.spots(terrain, info, seed, taken)
	var clearings: Array[Vector3] = graveyards.duplicate()
	for f in farms:
		clearings.append_array(Farm.clearings(f))
	for r in ruins:
		clearings.append(r.pos)
		taken.append(r.pos)
	mine = SideQuests.Mine.spot(terrain, seed, taken)
	if not mine.is_empty():
		SideQuests.Mine.level_yard(terrain, mine)
		for lz in [0.0, 6.0]:
			clearings.append(Vector3(mine.pos) + Basis(Vector3.UP, float(mine.yaw)) * Vector3(0, 0, lz))
	for dg in dungeons:
		clearings.append(dg.pos)
		if Dungeon.in_graveyard(dg.kind):
			# The big graveyard: four more clearings round the middle (each Graveyard.CLEARING m).
			for k in 4:
				var a := TAU * (k + 0.5) / 4.0
				clearings.append(Vector3(dg.pos) + Vector3(cos(a), 0, sin(a)) * 15.0)
			if dg.kind == "necropolis":
				# The palace reaches out behind the city's back wall (Graveyard.NECRO_BACK_Z).
				for lz in [-30.0, -44.0]:
					clearings.append(Vector3(dg.pos) + Basis(Vector3.UP, float(dg.yaw)) * Vector3(0, 0, lz))
	scatter.compute(terrain, seed, Settlement.shrine_spots(terrain), info, landmarks, clearings)


## The node part, one step per frame on the main thread (ZoneManager): 0 terrain meshes,
## 1 settlement, 2 vegetation, 3 enemies.
func build_step(i: int) -> void:
	var t0 := Time.get_ticks_usec()
	_build_step(i)
	steps_done = i + 1
	if World.diag_flag("--zone-timing"):
		print("ZONE %s step %d: %.1f ms" % [cell, i, (Time.get_ticks_usec() - t0) / 1000.0])


func _build_step(i: int) -> void:
	if type == "ocean" and i > 0:
		return
	match i:
		0:
			add_child(terrain)
			terrain.build()
		1:
			settlement = Settlement.new()
			settlement.name = "Settlement"
			add_child(settlement)
			settlement.build(self, _seed)
		2:
			add_child(scatter)
			scatter.build()
		3:
			if _with_enemies:
				spawner = Spawner.new()
				spawner.name = "Spawner"
				add_child(spawner)
				spawner.generate(self, _seed, scatter.forest)


## World position -> this zone's local 2D position.
func to_local2(p: Vector3) -> Vector2:
	return Vector2(p.x - position.x, p.z - position.z)


func contains(p: Vector3) -> bool:
	var l := to_local2(p)
	return absf(l.x) <= Terrain.SIZE / 2 and absf(l.y) <= Terrain.SIZE / 2


func free_zone() -> void:
	for e in enemies:
		World.enemies.erase(e)
	queue_free()
