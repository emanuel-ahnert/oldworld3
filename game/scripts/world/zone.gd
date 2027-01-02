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
var settlement: Settlement       ## the hub's (the zone's first)
var settlements: Array[Settlement] = []    ## all that take the hero in
var story := ""                  ## its main story (Stories), "" none
var person := {}                 ## who it is named after (Stories.person), {} no one
var works: Node3D                ## what stands out in the land: shrines, graveyards, ruins, dungeon entrances, farms (ZoneWorks)
var tale: StoryWorks             ## the story's places and people out in the land (null: no story)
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


var _named := {}                 ## the names borne by someone here, word by word, lower case


## A name from `pool`, from number `start` on the first that nobody in the zone bears yet: not in any
## part ("Crooked Ambrose" and Ambrose the smith), nor anyone the story tells of. All taken: one of
## the land's further names.
func free_name(pool: Array, start: int, woman := false) -> String:
	if _named.is_empty():
		_bear(String(person.get("full", "")))
		_bear("the old captain")
		var told := RegEx.create_from_string("[A-Z][a-z]+")
		for m in told.search_all(str(Stories.data(story).get("steps", []))):
			_named[m.get_string().to_lower()] = true
	var more: Array = (FolkNames.MORE_WOMEN if woman else FolkNames.MORE_MEN).get(type, [])
	for list: Array in [pool, more]:
		for k in list.size():
			var n := String(list[posmod(start + k, list.size())])
			if not _borne(n):
				_bear(n)
				return n
	return String(pool[posmod(start, pool.size())])


func _borne(n: String) -> bool:
	for w in n.to_lower().split(" ", false):
		if _named.has(w) and not w in SHARED:
			return true
	return false


func _bear(n: String) -> void:
	for w in n.to_lower().split(" ", false):
		_named[w] = true


const SHARED := ["the", "of", "old", "captain", "slick", "crooked", "lucky", "smiling", "one-eyed", "three-fingered", "quickhands", "honey-tongue", "silver-tongue"]
var _seed := 0
var _with_enemies := true
const STEPS := 5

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
var at := "data"                 ## what the builder is at (--load-log)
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
	story = Stories.of(cell, world_seed)
	info = Stories.info(type, story)
	difficulty = ZoneTypes.difficulty(cell)
	position = Vector3(cell.x * Terrain.SIZE, 0, cell.y * Terrain.SIZE)
	var seed := hash([world_seed, cell.x, cell.y])
	person = Stories.person(story, cell, world_seed)
	zone_name = ZoneNames.make(info.names, seed, String(person.get("full", "")))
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
	dungeons = Dungeon.spots(terrain, info, seed, landmarks + graveyards, landmarks, story != "")
	var taken: Array[Vector3] = landmarks + graveyards
	for dg in dungeons:
		taken.append(dg.pos)
	farms = Farm.spots(terrain, info, seed, taken)
	# No two farms of one family.
	var families := FolkNames.of(FolkNames.FAMILIES, type, Farm.FAMILIES)
	for f in farms:
		f["family"] = free_name(families, families.find(Farm.family_of(f, type)))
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
## 1 settlements, 2 vegetation, 3 enemies, 4 the story.
func build_step(i: int) -> void:
	var t0 := Time.get_ticks_usec()
	at = "step %d" % i
	_build_step(i)
	at = "done"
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
			for si in terrain.sites.size():
				if not terrain.sites[si].friendly:
					_hostile_site(si)
					continue
				var st := Settlement.new()
				st.name = "Settlement" if si == 0 else "Settlement%d" % si
				add_child(st)
				st.build(self, _seed + si * 7919, si)
				settlements.append(st)
			settlement = settlements[0]
			works = ZoneWorks.new()
			works.name = "Works"
			add_child(works)
			(works as ZoneWorks).build(self, _seed)
		2:
			add_child(scatter)
			scatter.build()
		3:
			if _with_enemies:
				spawner = Spawner.new()
				spawner.name = "Spawner"
				add_child(spawner)
				spawner.generate(self, _seed, scatter.forest)
		4:
			if _with_enemies and story != "":
				tale = StoryWorks.new()
				tale.name = "Story"
				add_child(tale)
				tale.plan(self, _seed)


var strongholds := {}            ## site index -> Castle (the hostile ones')

## The villain's own: a castle with its gate shut (StoryWorks opens it).
func _hostile_site(si: int) -> void:
	var s := terrain.sites[si]
	if s.kind != "castle":
		var h := HostileVillage.new()
		add_child(h)
		h.position = Vector3(s.pos.x, 0, s.pos.y)
		var hg := TerrainAt.of(terrain, s.pos)
		h.add_child(hg)
		h.build(self, hg, hash([_seed, si]))
		strongholds[si] = h
		return
	var c := Castle.new()
	add_child(c)
	c.position = Vector3(s.pos.x, 0, s.pos.y)
	var g := TerrainAt.of(terrain, s.pos)
	c.add_child(g)
	c.build(g, s.plan, float(info.get("grime", 0.5)))
	c.shut(true)
	strongholds[si] = c


## Under its name on entering: the land and the levels of its monsters.
func subtitle() -> String:
	return "%s — levels %d to %d" % [info.name, ZoneTypes.low(difficulty), ZoneTypes.top(difficulty)]


## How high up in the zone's range of levels a place is, 0 .. 1 (zone-local): lowest round the
## friendly settlements, rising with the way from them; low along the roads to them, from whichever
## border the hero comes; highest round the villain's seat (a hostile castle or village; a story's
## dungeon). So each part of the zone has a narrow range of its own.
const LEVEL_FROM := 62.0             ## m from a village's middle where it starts to rise
const LEVEL_OVER := 430.0            ## m more to the top
const LEVEL_FROM_HOME := 130.0       ## in the hero's first zone: a wide ring of the lowest level
const ROAD_LEVEL := 0.3              ## at most, by a road
const SEAT_R := 300.0                ## m round the villain's seat where it rises to the top

func level_t(x: float, z: float) -> float:
	var from := LEVEL_FROM_HOME if difficulty == 1 else LEVEL_FROM
	var d := terrain.town_d(x, z, true)
	var t := clampf((d - from) / (LEVEL_FROM + LEVEL_OVER - from), 0.0, 1.0)
	t = minf(t, lerpf(ROAD_LEVEL, 1.0, smoothstep(28.0, 110.0, terrain.road_distance(x, z))))
	# (a seat close by the hero's first town doesn't reach into the ring round that)
	var seat := smoothstep(from, from + 70.0, d) if difficulty == 1 else 1.0
	for s in seats():
		t = maxf(t, seat * (1.0 - smoothstep(70.0, SEAT_R, Vector2(x, z).distance_to(s))))
	return t


## Where the villain has their seat.
func seats() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for s in terrain.sites:
		if not s.friendly:
			out.append(s.pos)
	if out.is_empty() and story != "" and not dungeons.is_empty():
		out.append(Vector2(dungeons[0].pos.x, dungeons[0].pos.z))
	return out


## The level of an ordinary monster at a place (zone-local).
func level_at(x: float, z: float) -> int:
	return ZoneTypes.low(difficulty) + roundi(level_t(x, z) * (ZoneTypes.LEVELS - 2))


## The level of dungeon `i`: a story's own (its last step) at the top, any other by where it stands.
func dungeon_level(i: int) -> int:
	if story != "" and i == 0 and Stories.data(story).steps.any(func(st): return st.get("place", "") == "dungeon"):
		return ZoneTypes.top(difficulty)
	return mini(level_at(dungeons[i].pos.x, dungeons[i].pos.z) + 1, ZoneTypes.top(difficulty))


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
