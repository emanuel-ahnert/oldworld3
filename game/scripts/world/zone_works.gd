class_name ZoneWorks
extends Node3D
## What a zone has built out in its land, outside its settlements (design/world.md, section 3), at
## zone-local places: the road shrines, graveyards, ruins, dungeon entrances, farms, the pyramids.

var _shrines: Array[Vector3] = []        ## zone-local
const SHRINE_REACH := 6.0
## Each land's own road shrine (tools/pipeline/shrine_houses.py): [its height (m), its light's colour, the light's height].
const SHRINES := {
	"grassland": [2.6, Color(1.0, 0.72, 0.36), 1.2],         # a mossy fieldstone niche with a candle
	"north": [3.0, Color(0.4, 0.75, 1.0), 1.4],              # a rune post under a snowy roof
	"desert": [2.9, Color(1.0, 0.75, 0.4), 1.4],             # a domed pavilion, turquoise ribs
	"ancient": [2.7, Color(1.0, 0.8, 0.45), 1.4],            # a cat goddess in her painted naos
	"mediterranean": [3.0, Color(1.0, 0.9, 0.7), 1.3],       # a marble aedicula with an urn
	"unholy": [3.4, Color(1.0, 0.2, 0.12), 1.2],             # a black gothic chapel, red within
	"undead": [2.6, Color(1.0, 0.66, 0.32), 1.1],            # a hooded saint and candles under a broken arch
}
var _grime := 0.5                ## weathering of the buildings (zone type's "grime", Placement.weather)


func build(zone: Zone, seed: int) -> void:
	_grime = float(zone.info.get("grime", 0.5))
	var terrain := zone.terrain
	# Road shrines: no checkpoints any more; resting by one out of combat restores the hero like
	# a camp fire (Player._shrine_process; Settlement._process).
	for s in Settlement.shrine_spots(terrain):
		_shrine(zone.type, terrain, s)
		_shrines.append(s)
	for i in zone.graveyards.size():
		Zone.breathe()
		Graveyard.build(self, terrain, zone.graveyards[i], seed + 300 + i)
	for r: Dictionary in zone.ruins:
		# Abandoned houses out in the wild (Ruins).
		place(self, _grime, String(r.model), terrain, r.pos, Placement.door_fit(String(r.model), float(r.size)), float(r.yaw))
		if OS.get_cmdline_user_args().has("--town-report"):
			print("RUIN %s at %s" % [String(r.model).get_file(), (r.pos as Vector3).snapped(Vector3.ONE)])   # test
	for i in zone.dungeons.size():
		Zone.breathe()
		if Dungeon.in_graveyard(zone.dungeons[i].kind):
			Graveyard.build_big(self, terrain, zone.dungeons[i].pos, seed + 360 + i, zone.dungeons[i].kind)
		DungeonEntrance.build(self, terrain, zone, i)
	for i in zone.farms.size():
		Zone.breathe()
		Farm.build(self, terrain, zone.farms[i], zone.type, zone.info, seed + 400 + i, i)
	if zone.info.get("landmarks", false):
		# Two obelisks in front of the temple (inn); each pyramid group: a big pyramid facing the
		# settlement, two small ones beside it, a pharaoh statue or a sphinx in front.
		const A := "res://assets/props/ancient/"
		for x in [-13.0, 13.0]:
			place(self, _grime, A + "obelisk.glb", terrain, Vector3(terrain.hub().x + x, 0, terrain.hub().y - 19), 6.0, 0.0, true)
		for i in zone.landmarks.size():
			var c: Vector3 = zone.landmarks[i]
			var yaw := terrain.to_hub(c.x, c.z)          # the entrance (+Z of the model) toward the settlement
			var fwd := Vector3(sin(yaw), 0, cos(yaw))
			var side := Vector3(fwd.z, 0, -fwd.x)
			place(self, _grime, A + "pyramid.glb", terrain, c, 38.0, yaw)
			place(self, _grime, A + "pyramid.glb", terrain, c + side * 31.0 - fwd * 6.0, 16.0, yaw)
			place(self, _grime, A + "pyramid.glb", terrain, c - side * 31.0 - fwd * 6.0, 16.0, yaw)
			if i == 0 or not ResourceLoader.exists(A + "statue.glb"):
				# (Off to the side when the pyramid tomb's gateway is in this pyramid: it lay
				# across the way in.)
				var tomb := i == 0 and zone.dungeons.any(func(dg): return dg.kind == "pyramid")
				place(self, _grime, A + "sphinx.glb", terrain, c + fwd * (34.0 if tomb else 32.0) + side * (16.0 if tomb else 0.0), 10.0, yaw)
			else:
				place(self, _grime, A + "statue.glb", terrain, c + fwd * 28.0, 5.0, yaw, true)


## The land's shrine at `s`, its front toward the road, a little light in it.
func _shrine(type: String, terrain: Terrain, s: Vector3) -> void:
	var look: Array = SHRINES.get(type, SHRINES.grassland)
	var yaw := 0.0
	var best := INF
	for k in 16:
		var a := TAU * k / 16.0
		var d := terrain.road_distance(s.x + sin(a) * 5.0, s.z + cos(a) * 5.0)
		if d < best:
			best = d
			yaw = a
	var n := place(self, _grime, TownHouse.of_land("shrine", type), terrain, s, float(look[0]), yaw, true)
	if n == null:
		return
	var l := OmniLight3D.new()
	l.light_color = look[1]
	l.light_energy = 1.1
	l.omni_range = 4.5
	l.position = Vector3(s.x, terrain.height_at(s.x, s.z) + float(look[2]), s.z) + Vector3(sin(yaw), 0, cos(yaw)) * 0.8
	l.distance_fade_enabled = true
	l.distance_fade_begin = 50.0
	l.distance_fade_length = 15.0
	add_child(l)


## By a road shrine the hero rests as at a camp fire (out of combat only: Player).
func _process(_dt: float) -> void:
	var p := World.player
	if p == null or p.stats.dead:
		return
	for sh in _shrines:
		var sg := to_global(sh)
		if Vector2(p.global_position.x - sg.x, p.global_position.z - sg.z).length() < SHRINE_REACH:
			p.shrine_until = Combatant.now() + 0.3
			break


static func place(parent: Node3D, grime: float, path: String, terrain: Terrain, pos: Vector3, size: float, yaw: float, by_height := false) -> Node3D:
	Zone.breathe()
	if not ResourceLoader.exists(path):
		return null
	if TownHouse.is_one(path):
		return TownHouse.place(parent, terrain, path, pos, yaw, grime)
	var n: Node3D = load(path).instantiate()
	parent.add_child(n)
	Placement.put_on_ground(n, terrain, pos, size, yaw, by_height, 0.15)
	Placement.add_footing(n, path)
	if path.get_file() == "pyramid.glb":
		Placement.add_hull_collision(n)        # its sloping sides right to the foot
	else:
		Placement.add_box_collision(n)
	Placement.weather(n, path, grime)
	return n
