class_name PirateShip
extends Node3D
## A pirates' ship run aground on a beach of the sea (design/quests.md; the model:
## tools/pipeline/pirate_ship.py), one in every zone whose coast has the sand for it, but for the
## bleak shores of the Unholy and Undead lands. Its crew camps beside it, a captain with a name
## among them; a fisherman in the town asks the hero to be rid of them (SideQuests.town_process,
## quest "pirates"). Once that is done they are gone for good, the wreck stays.

const BLEAK := ["undead", "unholy"]
const CREW := 6                      ## the captain and five more
const NEAR := 170.0                  ## m: the crew is there once the hero comes this near
const MODEL := "res://assets/props/pirate_ship.glb"
const TURN := 0.85                   ## radians its bow lies off straight up the beach (the torn side toward the land)
const LIST := 0.17                   ## radians it lies over, toward the sea
const SUNK := 0.55                   ## m its keel is in the sand
const CAPTAINS := ["Captain Blackjaw", "Captain Redtooth", "Captain Mudge", "Captain Saltbeard", "Captain Grimhook", "Captain Cutter",
	"Captain Rackley", "Captain Vane", "Captain Crowe", "Captain Dregs"]
## Where they stand (local to the camp's axes: x along the ship toward its bow, z away from it),
## in parties: each comes to its own people's call only.
const POSTS := [
	{"kind": "pirate_captain", "at": Vector2(0.5, 4.6), "party": 0},
	{"kind": "pirate", "at": Vector2(-3.2, 5.0), "party": 0},
	{"kind": "pirate", "at": Vector2(-1.0, 14.2), "party": 1},
	{"kind": "pirate", "at": Vector2(3.4, 16.0), "party": 1},
	{"kind": "pirate", "at": Vector2(3.0, 12.2), "party": 1},
	{"kind": "pirate", "at": Vector2(15.5, 3.5), "party": 2},
]
const FIRE := Vector2(1.6, 14.2)

var zone: Zone
var crew: Array[Enemy] = []
var captain_name := ""
var fisher_name := ""
var asked := false                   ## the fisherman has said his piece since the hero came up to him
var _spawned := false
var _on := false                     ## the quest was open the last time looked


## Its place on the zone's shore (zone-local), {pos, yaw} or {}: on sand wide and even enough,
## clear of the town, the harbour, roads, rivers and all in `taken`; rather nearer the town.
static func spot(terrain: Terrain, type: String, seed: int, taken: Array) -> Dictionary:
	if terrain.ocean or terrain._coast.is_empty() or type in BLEAK:
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "pirates"])
	var best := {}
	var best_score := -INF
	var reach := Terrain.HALF - 40.0
	var x := -reach
	while x <= reach:
		var z := -reach
		while z <= reach:
			var sd := terrain.sea_distance(x, z)
			var at := Vector2(x + rng.randf_range(-3, 3), z + rng.randf_range(-3, 3))
			z += 8.0
			if sd < 0.0 or sd > 12.0:
				continue
			sd = terrain.sea_distance(at.x, at.y)
			if sd < 2.0 or sd > 7.0 or terrain.town_d(at.x, at.y) < 100.0:
				continue
			var e := 8.0
			var inland := Vector2(terrain.sea_distance(at.x + e, at.y) - terrain.sea_distance(at.x - e, at.y),
				terrain.sea_distance(at.x, at.y + e) - terrain.sea_distance(at.x, at.y - e))
			if inland.length() < 0.7 * e:
				continue
			inland = inland.normalized()
			var side := Vector2(-inland.y, inland.x)
			# Sand all round it: along the shore and up to its camp, rising gently.
			var sand := 0.0
			var ok := true
			for o: Vector2 in [Vector2(0, 8), Vector2(-14, 9), Vector2(14, 9), Vector2(-7, 14), Vector2(8, 14), Vector2(0, 18)]:
				var q := at + side * o.x + inland * o.y
				var h := terrain.height_at(q.x, q.y)
				if h < Terrain.SEA_LEVEL + 0.12 or h > Terrain.SEA_LEVEL + 3.0:
					ok = false
					break
				sand += terrain.beach_at(q.x, q.y)
			if not ok or sand < 4.0:
				continue
			if terrain.road_distance(at.x, at.y) < 25.0 or minf(terrain.river_distance(at.x, at.y), terrain.border_water(at.x, at.y)) < 26.0 \
					or terrain.lakes.any(func(l: Dictionary) -> bool: return at.distance_to(l.center) < float(l.radius) + 30.0):
				continue
			if not terrain.harbor.is_empty() and Geometry2D.get_closest_point_to_segment(at, terrain.harbor.root, terrain.harbor.tip).distance_to(at) < 70.0:
				continue
			var score := sand * 12.0 - at.length() * 0.05 + rng.randf() * 10.0
			if score <= best_score or taken.any(func(t: Vector3) -> bool: return Vector2(t.x, t.z).distance_to(at) < 45.0):
				continue
			best_score = score
			var bow := inland.rotated(-TURN)          # (its torn right side then faces the land)
			best = {"pos": Vector3(at.x, terrain.height_at(at.x, at.y), at.y), "yaw": atan2(-bow.y, bow.x)}
		x += 8.0
	return best


func _ready() -> void:
	name = "PirateShip"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SideQuests.zone_key(zone), "pirate names"])
	captain_name = CAPTAINS[rng.randi() % CAPTAINS.size()]
	var fishers := FolkNames.of(FolkNames.MEN, zone.type, FISHERS)
	fisher_name = zone.free_name(fishers, rng.randi() % fishers.size())
	var model: Node3D = load(MODEL).instantiate()
	var parts := {}
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 160.0
		parts[String(mi.name)] = mi
	# The ship itself: along the beach's slope from stern to bow, lying over.
	var ship := Node3D.new()
	ship.name = "Ship"
	add_child(ship)
	var bow := _ground(8.0, 0.0)
	var stern := maxf(_ground(-8.0, 0.0), Terrain.SEA_LEVEL - position.y - 0.8)       # (afloat there, more or less)
	ship.transform = Transform3D(Basis(Vector3.BACK, atan2(bow - stern, 16.0)) * Basis(Vector3.RIGHT, -LIST), Vector3(0, (bow + stern) * 0.5 - SUNK, 0))
	for k: String in ["ship", "sails", "flag"]:
		_take(parts[k], ship, 900.0 if k != "flag" else 400.0)
	var flag: MeshInstance3D = parts.flag
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://shaders/flag.gdshader")
	fm.set_shader_parameter("tex", (flag.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
	flag.material_override = fm
	flag.extra_cull_margin = 0.5
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape: ConcavePolygonShape3D = (parts.solid as MeshInstance3D).mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	ship.add_child(body)
	# What lies about it on the sand.
	_loose(parts.anchor, Vector2(11.5, 7.5), 2.4, Vector3(0.9, 1.6, 0.9))
	_loose(parts.barrels, Vector2(-5.2, 8.6), 0.4, Vector3(1.7, 0.95, 1.4))
	_loose(parts.wreckage, Vector2(2.2, 7.8), 0.2)
	_loose((parts.wreckage as MeshInstance3D).duplicate(), Vector2(8.5, 11.0), 2.5)
	model.queue_free()
	var crates: Array[Node3D] = []
	for pr: Array in [["campfire", FIRE, 1.2], ["tent", FIRE + Vector2(5.2, 2.6), 3.2], ["tent", FIRE + Vector2(-5.0, 2.8), 3.2],
			["crate", FIRE + Vector2(-2.8, -2.6), 0.8], ["crate", FIRE + Vector2(-3.5, -1.8), 0.7]]:
		var path := "res://assets/props/%s.glb" % pr[0]
		if not ResourceLoader.exists(path):
			continue
		var n: Node3D = load(path).instantiate()
		zone.spawner.add_child.call_deferred(n)      # (the spawner is still being built)
		var at: Vector2 = pr[1]
		var to_fire := to_local2(FIRE) - to_local2(at)
		if pr[0] == "crate":
			Placement.lay_on_ground(n, zone.terrain, to_local2(at), float(pr[2]), rng.randf() * TAU)
			crates.append(n)
		else:
			Placement.put_on_ground(n, zone.terrain, to_local2(at), float(pr[2]), atan2(to_fire.x, to_fire.z) if pr[0] == "tent" else rng.randf() * TAU)
		if pr[0] == "tent":
			Placement.add_box_collision(n)
	(func() -> void: Placement.add_joint_collision(crates)).call_deferred()


## A place beside it (x along it to its bow, y m to its torn side), zone-local, on the ground.
func to_local2(at: Vector2) -> Vector3:
	var p := position + Basis(Vector3.UP, rotation.y) * Vector3(at.x, 0, at.y)
	p.y = zone.terrain.height_at(p.x, p.z)
	return p


func _ground(x: float, z: float) -> float:
	return to_local2(Vector2(x, z)).y - position.y


func _take(mi: MeshInstance3D, parent: Node3D, seen: float) -> void:
	mi.owner = null
	if mi.get_parent():
		mi.get_parent().remove_child(mi)
	mi.visibility_range_end = seen
	parent.add_child(mi)


## A thing laid on the sand, to its slope; `solid`: the size of the box one runs into.
func _loose(mi: MeshInstance3D, at: Vector2, yaw: float, solid := Vector3.ZERO) -> void:
	_take(mi, self, 160.0)
	var y := _ground(at.x, at.y)
	var up := Vector3(_ground(at.x - 0.8, at.y) - _ground(at.x + 0.8, at.y), 1.6, _ground(at.x, at.y - 0.8) - _ground(at.x, at.y + 0.8)).normalized()
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw), Vector3(at.x, y, at.y))
	if solid != Vector3.ZERO:
		var b := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = solid
		c.shape = s
		c.position.y = solid.y * 0.5
		b.add_child(c)
		mi.add_child(b)


func goal() -> Vector3:
	return zone.position + to_local2(Vector2(1.0, 9.0))


func _process(_dt: float) -> void:
	var p := World.player
	if p == null or zone == null or zone.spawner == null:
		return
	var key := SideQuests.zone_key(zone)
	var q := p.quests.find_quest("pirates", key)
	var on := not q.is_empty() and int(q.have) < int(q.need)
	if on and q.has("goal"):
		var g := goal()
		q.goal = [g.x, g.z]                  # (taken when it still lay elsewhere)
	if not _spawned:
		var d := p.global_position - global_position
		if Vector2(d.x, d.z).length() < NEAR:
			_spawned = true
			if p.quests.find_state("pirates", key) != "done" and (q.is_empty() or on):
				_man(int(q.need) - int(q.have) if on else CREW, bool(q.get("captain", false)))
	elif on and not _on:
		# Asked for with some of them slain before: as many again as he is to slay.
		_man(int(q.need) - int(q.have), bool(q.get("captain", false)))
	_on = on


## The crew brought up to `n` alive, at the posts that stand empty; without the captain once he fell.
func _man(n: int, captain_fell: bool) -> void:
	var held := {}
	var alive := 0
	for e in crew:
		if is_instance_valid(e) and not e.stats.dead:
			held[int(e.get_meta("post"))] = e
			alive += 1
	for i in POSTS.size():
		if alive >= n:
			break
		if held.has(i) or (i == 0 and captain_fell):
			continue
		held[i] = _spawn(i)
		alive += 1
	for i: int in held:
		var party: Array[Enemy] = []
		for k: int in held:
			if POSTS[k].party == POSTS[i].party:
				party.append(held[k])
		(held[i] as Enemy).group = party


func _spawn(i: int) -> Enemy:
	var post: Dictionary = POSTS[i]
	var chief := i == 0
	var at := to_local2(post.at)
	at.y += 0.3
	var e := Enemy.new()
	e.look_n = i
	e.setup(String(post.kind), maxi(1, zone.level_at(position.x, position.z) + 1 - (0 if chief else 1 + i % 2)), at + zone.position, captain_name if chief else "")
	e.no_respawn = true
	e.quest_tag = "pirates@" + SideQuests.zone_key(zone)
	e.set_meta("post", i)
	if chief:
		e.on_slain = _captain_slain
	zone.spawner.add_child(e)
	e.position = at
	crew.append(e)
	zone.enemies.append(e)
	World.enemies.append(e)
	return e


func _captain_slain() -> void:
	var q := World.player.quests.find_quest("pirates", SideQuests.zone_key(zone))
	if not q.is_empty():
		q["captain"] = true


# --- the fisherman in the town ------------------------------------------------------------

const FISHERS := ["Old Pike", "Jonas", "Marten", "Hein", "Corwin", "Tam Netter", "Peder", "Silvan", "Anselm", "Bram Eel"]
const FISHER_AT := Vector3(-1.5, 0, 9.5)
const FISHER_LOOK := {"mh": "male", "dress": {"shirt": Color(0.16, 0.24, 0.36), "trousers": Color(0.34, 0.3, 0.24), "gear/belt": Color(0.2, 0.13, 0.07),
	"shoes": Color(0.16, 0.11, 0.07), "gear/cloth_cap": Color(0.2, 0.28, 0.32), "beard_full": Color(0.55, 0.53, 0.5)}}
const THANKS := ["All of them? Then we can sleep again, and put to sea in the morning. Take this, from the whole town.",
	"I saw the smoke of their fire go out. The gods bless you, friend. Here: it's not enough, but it's what we have.",
	"No more pirates! My boats are safe, and my neighbours with them. This is yours, you've earned it."]


## The fisherman (SideQuests.town_process, every frame): there until the pirates are dealt with.
func town_process(st: Settlement, p: Player) -> void:
	var key := SideQuests.zone_key(zone)
	var man := st.get_node_or_null("Fisherman") as Villager
	if man == null:
		if p.quests.find_state("pirates", key) == "done":
			return
		man = SideQuests.town_npc(st, "Fisherman", fisher_name, "Fisherman", FISHER_AT, "male", hash([key, "fisherman"]), FISHER_LOOK)
	var near := man.global_position.distance_to(p.global_position) < SideQuests.TALK
	if not near:
		asked = false
		return
	if p.stats.dead:
		return
	var q := p.quests.find_quest("pirates", key)
	if not q.is_empty():
		if int(q.have) >= int(q.need):
			SideQuests.pay(p, q, zone, fisher_name, THANKS.pick_random(), "rare")
		elif not asked and not p.stats.in_combat():
			asked = true
			man.say("They're still out there on the beach. %d of them, by my count. Please, hurry!" % (int(q.need) - int(q.have)))
		return
	if asked or p.stats.in_combat() or not SideQuests.offered(zone, p.quests, "pirates"):
		return
	asked = true
	var g := goal()
	q = p.quests.take_find("pirates", zone, "Pirates on the beach", zone.level_at(position.x, position.z) + 1, {"big": true, "kind": "pirate",
		"need": CREW, "goal": [g.x, g.z], "tag": "pirates@" + key,
		"hint": "slay the pirates by their ship", "done_hint": "to %s the fisherman" % fisher_name})
	man.say(SideQuests.told(q, fisher_name, "Pirates! Their ship ran aground on our beach, and now they fall upon our people: they rob us, they beat us, two of my neighbours are dead. Kill %s and the whole crew, before they come for the rest of us!" % captain_name))
	SideQuests.started(p, q)
