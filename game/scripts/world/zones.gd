class_name ZoneManager
extends Node3D
## Loads zones around the hero (design/world.md, section 1): the hero's zone, and a neighbor as
## soon as the hero comes within LOAD_DIST of its border. Zones two cells away are unloaded.

const LOAD_DIST := 500.0       ## m from a border: the neighbor starts building (in the background;
                               ## at 300 a sprinting hero on a slower machine, a zone taking 13 s
                               ## and more, reached the border first and stood at an unseen wall)
const UNLOAD_DIST := 800.0     ## m beyond a loaded zone's border: it is unloaded (more than a
                               ## corner zone started at LOAD_DIST from both borders can be away:
                               ## at 650 one was built, unloaded and built again over and over,
                               ## and the game froze in the middle of that)

var world_seed := 1
var zones := {}              ## Vector2i -> Zone
var with_enemies := true
var streaming := true        ## false: never load neighbors (test runs)
var _current := Vector2i(999, 999)
var _pending := {}           ## Vector2i -> {zone, task}: zones being built on a worker thread
var _staging: Array = []     ## [parent, child] still to add to an attached zone (a few per frame)
const ATTACH_BUDGET := 4.0   ## ms per frame for adding a zone's nodes

signal entered_zone(zone: Zone)
signal loading(text: String)


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / Terrain.SIZE), roundi(p.z / Terrain.SIZE))


## The zone at `cell`, built now if needed (blocks; used for the start zone).
func ensure(cell: Vector2i) -> Zone:
	if zones.has(cell):
		return zones[cell]
	_queue.erase(cell)
	if _pending.has(cell):
		var pend: Dictionary = _pending[cell]
		# The main thread waiting for the builder: it stops after the piece it is at (no more
		# waiting for frames, which don't come now), this does the rest.
		Zone.hurry = true
		_wait_for(pend.task)
		Zone.hurry = false
		var z0: Zone = pend.zone
		for i in range(z0.steps_done, Zone.STEPS):
			z0.build_step(i)
		_pending.erase(cell)
		_attach(cell, z0)
		return z0
	var z := Zone.new()
	z.build(cell, world_seed, with_enemies)
	_attach(cell, z)
	return z


## Starts building the zone at `cell` on a worker thread (zones near the hero's borders), so
## crossing into new lands doesn't freeze the game: its data and all its nodes (terrain mesh,
## houses, vegetation, colliders, enemies) are made there, outside the scene tree; the main
## thread only attaches the finished zone (see _process). Building the nodes step by step on the
## main thread cost 0.4 s (terrain) and 0.85 s (vegetation) in single frames.
##
## One zone at a time: the others wait in _queue (the one the hero stands in goes first). Two
## zones building at once on two workers deadlocked with the main thread inside the engine (both
## workers waiting for a lock the main thread held while it waited for them): the game froze.
var _queue: Array[Vector2i] = []


func request(cell: Vector2i) -> void:
	if zones.has(cell) or _pending.has(cell) or cell in _queue:
		return
	if not _pending.is_empty():
		_queue.append(cell)
		return
	_start(cell)


func _start(cell: Vector2i) -> void:
	var z := Zone.new()
	var task := WorkerThreadPool.add_task(_build_off_thread.bind(z, cell), false, "zone %s" % cell)
	_pending[cell] = {"zone": z, "task": task}


func _build_off_thread(z: Zone, cell: Vector2i) -> void:
	z.compute(cell, world_seed, with_enemies)
	for i in Zone.STEPS:
		if Zone.hurry:
			return                         # (the main thread waits for this: it finishes the rest)
		z.build_step(i)


## Finished zones are attached a little at a time: adding a whole zone at once cost 1.5 s in one
## frame (every collider registered, every enemy building its model). The zone goes in with its
## sections (terrain, settlement, vegetation, enemies) emptied; their nodes follow, ATTACH_BUDGET
## ms worth per frame. An enemy joins World.enemies when it is added.
func _process(_dt: float) -> void:
	Enemy.look_near()
	if not Villager.build_some():
		Enemy.prepare_some(4.0)            # (one figure a frame, a villager's or an enemy's)
	_free_some()
	var t0 := Time.get_ticks_usec()
	var timing := World.diag_flag("--zone-timing")
	while not _staging.is_empty() and (Time.get_ticks_usec() - t0) / 1000.0 < ATTACH_BUDGET:
		var pc: Array = _staging.pop_front()
		var t1 := Time.get_ticks_usec()
		if is_instance_valid(pc[0]) and is_instance_valid(pc[1]):
			(pc[0] as Node).add_child(pc[1])
			if pc[1] is Enemy:
				World.enemies.append(pc[1])
		if timing and (Time.get_ticks_usec() - t1) > 8000:
			var nd := pc[1] as Node
			print("ZONE slow node %s/%s (%s, %d nodes in it, first %s): %.1f ms" % [(pc[0] as Node).name, nd.name, nd.get_class(), nd.find_children("*", "", true, false).size(),
				nd.get_child(0).name if nd.get_child_count() > 0 else "-", (Time.get_ticks_usec() - t1) / 1000.0])
	if not _staging.is_empty():
		return
	if _pending.is_empty() and not _queue.is_empty():
		_start(_queue.pop_front())        # the next one, now the last is in
		return
	for cell: Vector2i in _pending.keys():
		var pend: Dictionary = _pending[cell]
		if not WorkerThreadPool.is_task_completed(pend.task):
			continue
		WorkerThreadPool.wait_for_task_completion(pend.task)
		_pending.erase(cell)
		var z: Zone = pend.zone
		for i in range(z.steps_done, Zone.STEPS):
			z.build_step(i)               # (should the builder have stopped early: never half a zone)
		for section in z.get_children():
			if section == z.terrain:
				continue                  # the ground goes in at once: nobody may fall through it
			for c in section.get_children():
				section.remove_child(c)
				_staging.append([section, c])
		_attach(cell, z, false)
		if timing:
			print("ZONE %s attached, %d nodes to add" % [cell, _staging.size()])
		return


## A zone left behind goes a little at a time (freeing all its nodes at once cost one long
## frame, longer with the bigger zones): its enemies leave World.enemies at once, it is hidden
## and stops processing, and its nodes are freed RETIRE_BUDGET ms worth per frame (_process),
## the zone itself last.
var _retiring: Array = []           ## nodes still to free, deepest sections' children first
const RETIRE_BUDGET := 3.0


func _retire(z: Zone) -> void:
	for e in z.enemies:
		World.enemies.erase(e)
	z.visible = false
	z.process_mode = Node.PROCESS_MODE_DISABLED
	# Left while its nodes were still being added: those waiting go too, first of all. (Added
	# later on, a villager asked for the height of the ground already freed: the game crashed.)
	var others: Array = []
	for pc in _staging:
		if is_instance_valid(pc[0]) and (pc[0] as Node).get_parent() == z:
			_retiring.append(pc[1])
		else:
			others.append(pc)
	_staging = others
	for section in z.get_children():
		for c in section.get_children():
			_retiring.append(c)
		_retiring.append(section)
	_retiring.append(z)


func _free_some() -> void:
	var t0 := Time.get_ticks_usec()
	while not _retiring.is_empty() and (Time.get_ticks_usec() - t0) / 1000.0 < RETIRE_BUDGET:
		var n = _retiring.pop_front()
		if is_instance_valid(n):
			(n as Node).free()


## A zone still being built on the worker (Game.quit: its build can't be stopped half-way).
func building() -> bool:
	for cell in _pending.keys():
		if not WorkerThreadPool.is_task_completed(_pending[cell].task):
			return true
	return false


## At exit: nodes still waiting to be added, and zones still being built, are freed (otherwise
## they leaked: engine warnings on quitting).
func _enter_tree() -> void:
	# (static: a world left for the title screen set it, and the next world's zones, built on the
	# worker, all stopped before their first piece: only the start zone came, the rest of the
	# world never loaded)
	Zone.hurry = false
	Humanoid.warm_up()


func _exit_tree() -> void:
	for n in _retiring:
		if is_instance_valid(n) and not (n as Node).is_inside_tree():
			(n as Node).free()
	_retiring.clear()
	for pc in _staging:
		if is_instance_valid(pc[1]) and not (pc[1] as Node).is_inside_tree():
			(pc[1] as Node).free()
	_staging.clear()
	Zone.hurry = true                  # (the builder: no waiting for frames, no more pieces)
	for cell in _pending.keys():
		_wait_for(_pending[cell].task)
		(_pending[cell].zone as Node).free()
	_pending.clear()
	Zone.hurry = false


## The main thread waiting for a zone's builder (its task) to finish. Never just
## WorkerThreadPool.wait_for_task_completion while the builder may still be running: the piece
## it is at can need the main thread itself. The rendering server answers a thread's questions
## (a ShaderMaterial's duplicate() asking for its shader's parameters, say: the sea's) only when
## the main thread runs its queue, once a frame, so the two waited for each other forever: the
## game froze for good on "save and exit to title" (0.58.0, a zone building at the time). So
## this runs that queue itself while it waits.
static func _wait_for(task: int) -> void:
	while not WorkerThreadPool.is_task_completed(task):
		RenderingServer.force_sync()
		OS.delay_usec(500)
	WorkerThreadPool.wait_for_task_completion(task)


## The hero is somewhere no zone is attached yet. Returns true when it is there now (attached,
## its waiting nodes added); false while it is still being built on the worker (the hero then
## waits where he is: the main thread mustn't wait for the worker, which may need the main
## thread itself: that hung the game). Rare: zones start building 300 m before their border.
func ensure_here(p: Vector3) -> bool:
	var c := cell_of(p)
	if not zones.has(c):
		if not _pending.has(c):
			_queue.erase(c)
			_queue.push_front(c)            # (where he stands: next, before any other)
			if _pending.is_empty():
				_start(_queue.pop_front())
			return false
		if not WorkerThreadPool.is_task_completed(_pending[c].task):
			return false
		WorkerThreadPool.wait_for_task_completion(_pending[c].task)
		var z: Zone = _pending[c].zone
		_pending.erase(c)
		_attach(c, z)
	while not _staging.is_empty():
		var pc: Array = _staging.pop_front()
		if is_instance_valid(pc[0]) and is_instance_valid(pc[1]):
			(pc[0] as Node).add_child(pc[1])
			if pc[1] is Enemy:
				World.enemies.append(pc[1])
	return true


func _attach(cell: Vector2i, z: Zone, with_enemies := true) -> void:
	var ta := Time.get_ticks_usec()
	add_child(z)
	if World.diag_flag("--zone-timing"):
		print("ZONE %s add_child (terrain): %.1f ms" % [cell, (Time.get_ticks_usec() - ta) / 1000.0])      # test
	zones[cell] = z
	LocalPath.forget()                 # (new obstacles)
	if with_enemies:
		for e in z.enemies:
			World.enemies.append(e)
	print("zone %s: %s (%s, difficulty %d), %d enemies" % [cell, z.zone_name, z.type, z.difficulty, z.enemies.size()])


func zone_at(p: Vector3) -> Zone:
	return zones.get(cell_of(p))


func height_at(x: float, z: float) -> float:
	var zn: Zone = zones.get(cell_of(Vector3(x, 0, z)))
	if zn == null:
		return 0.0
	return zn.terrain.height_at(x - zn.position.x, z - zn.position.z)


## Whether a world point is in or right next to lava (a volcano's).
func lava_at(p: Vector3) -> bool:
	if World.dungeon:
		return false
	var zn: Zone = zones.get(cell_of(p))
	if zn == null or zn.terrain == null:
		return false
	return zn.terrain.lava_at(p.x - zn.position.x, p.z - zn.position.z, p.y - zn.position.y)


## The water surface over a world point (NAN on dry land).
func water_level(x: float, z: float) -> float:
	if World.dungeon:
		return NAN                 # (the lakes far above a dungeon)
	var zn: Zone = zones.get(cell_of(Vector3(x, 0, z)))
	if zn == null:
		return NAN
	return zn.terrain.water_level(x - zn.position.x, z - zn.position.z)


## The water's drag on a swimmer at a world point swimming at up to `speed` m/s (horizontal,
## m/s): a river carries him along with it, the sea out past the beach pulls him back to the
## shore, stronger the further out, until he can't get further (Terrain.sea_pull).
func water_current(x: float, z: float, speed: float) -> Vector2:
	if World.dungeon:
		return Vector2.ZERO
	var zn: Zone = zones.get(cell_of(Vector3(x, 0, z)))
	if zn == null:
		return Vector2.ZERO
	var lx := x - zn.position.x
	var lz := z - zn.position.z
	return zn.terrain.river_current(lx, lz) * 0.55 + zn.terrain.sea_pull(lx, lz) * speed + zn.terrain.border_current(lx, lz, speed)


func past_sea_wall(x: float, z: float) -> bool:
	if World.dungeon:
		return false
	var zn: Zone = zones.get(cell_of(Vector3(x, 0, z)))
	return zn != null and zn.terrain.past_sea_wall(x - zn.position.x, z - zn.position.z)


## Called every second or so with where the world is seen from (World.view_pos: the hero, or
## his Eye of Kilrog far off) and the hero's own position: the zones round the first are loaded,
## the hero's kept, and entering a zone (quests, music, its name) goes by the hero.
func update(p: Vector3, hero := Vector3.INF) -> void:
	if World.dungeon:
		return                     # the open world waits while the hero is in a dungeon
	var c := cell_of(p)
	if not zones.has(c) and _pending.has(c):
		return                     # still building on the worker: never wait for it here (ensure_here)
	var z := ensure(c)
	var hc := cell_of(hero) if hero != Vector3.INF else c
	if hc != _current and zones.has(hc):
		_current = hc
		entered_zone.emit(zones[hc])
	# Neighbors near the borders.
	var l := z.to_local2(p)
	var half: float = Terrain.SIZE / 2
	var near := {}
	var wanted := {c: true, hc: true}    # (never unloaded below, however far its border)
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var dist := half - (l.x * d.x + l.y * d.y)
		if dist < LOAD_DIST and streaming:
			request(c + d)
			near[d] = true
			wanted[c + d] = true
	# Near a corner the zone across it too (crossing there, it was not built yet).
	for dx in [-1, 1]:
		for dy in [-1, 1]:
			if near.has(Vector2i(dx, 0)) and near.has(Vector2i(0, dy)):
				request(c + Vector2i(dx, dy))
				wanted[c + Vector2i(dx, dy)] = true
	_queue = _queue.filter(func(q): return wanted.has(q))      # (no longer near: not built)
	# Unload the zones left behind: once the hero is UNLOAD_DIST from one's border (the zone
	# just left stayed loaded, all its enemies and nodes, until the hero was two zones away).
	for k in zones.keys():
		var kc: Vector2i = k
		if wanted.has(kc):
			continue                   # (the hero's own, or one started near his borders)
		var centre := Vector2(kc) * Terrain.SIZE
		var off := (Vector2(p.x, p.z) - centre).abs() - Vector2(half, half)
		if Vector2(maxf(off.x, 0.0), maxf(off.y, 0.0)).length() > UNLOAD_DIST:
			print("zone %s unloaded" % kc)
			_retire(zones[kc])
			zones.erase(kc)
			LocalPath.forget()         # (its obstacles gone)
