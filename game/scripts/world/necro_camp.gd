class_name NecroCamp
extends Node3D
## The necromancers' camps of the Undead lands: before each bone hut out in the wild (Ruins) a
## camp fire with a cauldron on a tripod of bones over it, an altar with candles, stakes with
## skulls on them, and the necromancers with the skeletons they raised round the fire (one of the
## zone's camps: Spawner.groups). The pieces: tools/pipeline/grave_houses.py.

const HUT := "bonehut"
const FIRE_Z := 9.6              ## m from the hut's middle to the fire, before its door
const P := "res://assets/buildings/grave/"
## [model, where from the fire (x, z; -Z: the hut), how it is turned (deg, 0: its front away from the hut)]
const PIECES := [["cauldron", Vector2(0, 0), 20.0], ["altar", Vector2(-5.6, -0.8), 80.0],
	["pole", Vector2(-3.4, 4.6), 15.0], ["pole", Vector2(3.8, 4.4), -20.0], ["pole", Vector2(5.4, -1.6), -60.0]]
const EMBERS := [Color(1.0, 0.75, 0.3), Color(0.9, 0.2, 0.05, 0.0)]


static func place(sp: Spawner, seed: int, terrain: Terrain) -> void:
	for i in sp.zone.ruins.size():
		var r: Dictionary = sp.zone.ruins[i]
		if String(r.model).get_file().get_basename() != HUT:
			continue
		# (its own draw: the zone's other monsters stay where they are)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, "necromancers' camp", i])
		var c := NecroCamp.new()
		c.name = "NecroCamp%d" % i
		sp.add_child(c)
		c._make(sp, r, rng, terrain)


func _make(sp: Spawner, r: Dictionary, rng: RandomNumberGenerator, terrain: Terrain) -> void:
	var b := Basis(Vector3.UP, float(r.yaw))
	var fire: Vector3 = Vector3(r.pos) + b * Vector3(0, 0, FIRE_Z)
	fire.y = terrain.height_at(fire.x, fire.z)
	var log_fire: Node3D = load("res://assets/props/campfire.glb").instantiate()
	add_child(log_fire)
	Placement.put_on_ground(log_fire, terrain, fire, 1.2, rng.randf() * TAU)
	for pc: Array in PIECES:
		var q: Vector3 = fire + b * Vector3(pc[1].x, 0, pc[1].y)
		TownHouse.place(self, terrain, P + String(pc[0]) + ".glb", q, float(r.yaw) + deg_to_rad(float(pc[2])), 0.0)
	# The fire burning under the pot, the green of the brew over it.
	var f := DungeonEntrance.flames(1.5, EMBERS)
	add_child(f)
	f.position = fire + Vector3(0, 0.12, 0)
	f.visibility_range_end = 90.0
	for l: Array in [[Color(1.0, 0.6, 0.28), 1.5, 9.0, 0.5], [Color(0.5, 1.0, 0.35), 0.6, 5.0, 1.7]]:
		var o := OmniLight3D.new()
		o.light_color = l[0]
		o.light_energy = l[1]
		o.omni_range = l[2]
		o.distance_fade_enabled = true
		o.distance_fade_begin = 60.0
		o.distance_fade_length = 20.0
		add_child(o)
		o.position = fire + Vector3(0, l[3], 0) + b * Vector3(0, 0, 0.5)
	var cast: Array[String] = ["necromancer", "skeleton", "skeleton"]
	if sp.zone.difficulty >= 3:
		cast = ["necromancer", "skeleton", "necromancer", "skeleton"]
	sp._spawn_group("necromancer", fire, Vector2(fire.x, fire.z).length(), rng, terrain, cast)
	if OS.get_cmdline_user_args().has("--spawn-report"):
		print("NECROCAMP %s at %s" % [Quests.key_of(sp.zone.cell), (fire + sp.zone.position).snapped(Vector3.ONE)])     # test
