class_name HostileVillage
extends Node3D
## A village the villain's people hold (Stories "outlaws"): the land's own village houses and
## palisade, the hall at its north with the captain before it once the hero has been sent for him, a
## fire on the plaza, nobody who trades. In its site's space. What StoryWorks asks of a stronghold it
## has like a Castle: yard, lord_at, lord_yaw, shut(), freed().

var yard: Array[Vector3] = []
var lord_at := Vector3(0, 0, -19.5)
var lord_yaw := 0.0
var ground: Terrain
var zone: Zone
var _wall: Palisade


func build(z: Zone, terrain: Terrain, seed: int) -> void:
	name = "HostileVillage"
	zone = z
	ground = terrain
	var grime := minf(1.0, float(z.info.get("grime", 0.5)) + 0.3)
	var make := ZoneTypes.village(z.info)
	ZoneWorks.place(self, grime, make.inn, terrain, Vector3(0, 0, -30), Placement.door_fit(make.inn, 13.0), 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "hostile village"])
	var houses: Array = make.houses
	var placed: Array = []
	var first := rng.randi() % houses.size()
	for i in 12:
		if placed.size() >= 7:
			break
		var a := TAU * i / 12.0 + 0.2
		var p := Vector3(sin(a), 0, -cos(a)) * 31.0
		var h: String = houses[(first + placed.size()) % houses.size()]
		var s := Placement.door_fit(h, 9.0)
		if terrain.road_distance(p.x, p.z) < s * 0.71 + Terrain.ROAD_WIDTH + 1.5 or p.distance_to(Vector3(0, 0, -30)) < 15.0 + s * 0.5 \
				or placed.any(func(q): return (q as Vector3).distance_to(p) < s * 1.25):
			continue
		placed.append(p)
		ZoneWorks.place(self, grime, h, terrain, p, s, atan2(p.x, p.z) + PI)
	_wall = Palisade.new()
	add_child(_wall)
	_wall.build(terrain, seed)
	Well.build(self, terrain, Vector3(6, 0, -6), 0.3)
	for q: Array in [["campfire", Vector3(0, 0, 3), 1.4], ["tent", Vector3(-9, 0, 9), 3.4], ["tent", Vector3(10, 0, 10), 3.4], ["crate", Vector3(-3.4, 0, -14), 0.9], ["crate", Vector3(3.6, 0, -14.4), 0.8]]:
		var n: Node3D = load("res://assets/props/%s.glb" % q[0]).instantiate()
		add_child(n)
		Placement.put_on_ground(n, terrain, q[1], float(q[2]), atan2(-(q[1] as Vector3).x, 3.0 - (q[1] as Vector3).z))
		if q[0] != "campfire":
			Placement.add_box_collision(n)
	yard.assign([Vector3(-6, 0, -12), Vector3(7, 0, -13), Vector3(-14, 0, 2), Vector3(14, 0, 1), Vector3(-4, 0, 14), Vector3(5, 0, 15), Vector3(0, 0, 7)])


func shut(_down: bool) -> void:
	pass


## The story is over: the palisade is down, and its people are back.
func freed(p_zone: Zone) -> void:
	if _wall:
		_wall.queue_free()
		_wall = null
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([p_zone._seed, "back home"])
	for i in 7:
		var v := Villager.new()
		v.look = Villager.townsfolk_look(rng)
		v.setup("villager", yard[i % yard.size()], ground, true, rng.randi())
		v.robed = p_zone.type in Villager.ROBED_LANDS
		add_child(v)
