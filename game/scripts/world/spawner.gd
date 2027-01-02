class_name Spawner
extends Node3D
## Places the Grassland's enemy groups (design/world.md, section 5): wolves at forest edges,
## boars on meadows, goblin camps and bandit camps (tent, fire) near roads. Groups keep 30 m
## apart, nothing spawns near the settlement, levels rise with the distance from it.

const MIN_GAP := 30.0
const SAFE := 60.0            ## no enemies this close to the settlement
const CAMP_SAFE := 150.0       ## m: no camp (CAMPERS: tents and a fire) nearer a friendly town: they stood 10 m before the gate
const FARM_GAP := 110.0        ## m from a farm's middle to the next camp (tents and a fire; Farm.CLEAR for the rest)
const ELITE_SAFE := 170.0      ## elite groups only beyond this: the ring around the settlement is
                               ## for levelling on normal enemies first

var groups: Array = []        ## [{kind, pos, members}]


var zone: Zone


func generate(p_zone: Zone, seed: int, forest_noise: FastNoiseLite) -> void:
	zone = p_zone
	var terrain := zone.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 50
	var placed: Array[Vector3] = []
	var wanted: Dictionary = zone.info.enemies
	if zone.difficulty == 1:
		_beginners(seed, terrain, forest_noise, placed)
	for kind in wanted:
		var made := 0
		var tries := 0
		while made < int(wanted[kind]) * GROUPS_PER and tries < 12000:
			tries += 1
			var x := rng.randf_range(-Terrain.HALF + 36, Terrain.HALF - 36)
			var z := rng.randf_range(-Terrain.HALF + 36, Terrain.HALF - 36)
			if not _fits(kind, x, z, terrain, forest_noise, placed):
				continue
			var pos := Vector3(x, terrain.height_at(x, z), z)
			if kind in CAMPERS and _near_farm(x, z, FARM_GAP):
				# A camp beside a farm: to another place that suits it, found with draws of its own (the
				# zone's others stay where they are, this place kept free; refused here, all of them would shift).
				placed.append(pos)
				pos = _camp_elsewhere(kind, pos, terrain, forest_noise, placed)
				if pos == Vector3.INF:
					made += 1
					continue
			placed.append(pos)
			_spawn_group(kind, pos, rng, terrain)
			made += 1
	for si: int in zone.strongholds:
		var s: Vector2 = terrain.sites[si].pos
		garrison(Vector3(s.x, 0, s.y), zone.strongholds[si].yard, Stories.data(zone.story).garrison, rng)
	_spawn_champion(rng, terrain, placed)
	_spawn_rare(terrain, placed)
	# The farms' pigs: one group per pen, keeping to it.
	for fi in zone.farms.size():
		var f: Dictionary = zone.farms[fi]
		var pc := Farm.pen_center(f)
		var pigs: Array[Enemy] = []
		var lo := zone.level_at(f.pos.x, f.pos.z)
		var names := Farm.pig_names(f, rng.randi_range(3, 5))
		for i in names.size():
			var p := pc + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5))
			p.y = terrain.height_at(p.x, p.z) + 0.3
			var e := Enemy.new()
			e.setup("pig", lo + rng.randi_range(0, 1), p + zone.position)
			e.wander_r = 2.6
			e.farm_i = fi
			add_child(e)
			e.position = p
			e.set_pet_name(names[i])
			pigs.append(e)
			zone.enemies.append(e)
		for e in pigs:
			e.group = pigs
		groups.append({"kind": "pig", "pos": pc, "members": pigs})
	# Zombies and ghouls among the graves of the Mausoleum's big graveyard (the Necropolis's:
	# skeletons and zombies).
	for dg in zone.dungeons:
		if not Dungeon.in_graveyard(dg.kind):
			continue
		var necro: bool = dg.kind == "necropolis"
		var gb := Basis(Vector3.UP, float(dg.yaw))
		for h: Vector2 in Graveyard.big_haunts():
			var hp: Vector3 = Vector3(dg.pos) + gb * Vector3(h.x, 0, h.y)
			hp.y = terrain.height_at(hp.x, hp.z)
			_spawn_group(("skeleton" if rng.randf() < 0.5 else "zombie") if necro else ("ghoul" if rng.randf() < 0.4 else "zombie"), hp, rng, terrain)
	if OS.get_cmdline_user_args().has("--spawn-report"):
		var ring := groups.filter(func(g): return terrain.town_d(g.pos.x, g.pos.z) < 220.0 and not g.members.is_empty())
		ring.sort_custom(func(a, b): return terrain.town_d(a.pos.x, a.pos.z) < terrain.town_d(b.pos.x, b.pos.z))
		print("RING %s: %s" % [Quests.key_of(zone.cell), ", ".join(ring.map(func(g): return "%dx%s L%s %dm" % [g.members.size(), g.kind, "/".join(g.members.map(func(m): return str(m.stats.level))), terrain.town_d(g.pos.x, g.pos.z)]))])
		var near := 0
		var elite_d := 1e9
		for g in groups:
			var gd := terrain.town_d(g.pos.x, g.pos.z)
			if EnemyData.get_kind(g.kind).tier == "elite":
				elite_d = minf(elite_d, gd)
			elif gd < ELITE_SAFE:
				near += 1
		var high := groups.filter(func(g): return terrain.mountain(g.pos.x, g.pos.z) > 2.0).size()
		print("SPAWN %s: %d normal groups within %d m, nearest elite group %d m; %d groups, %d on mountains" % [zone.info.get("name", zone.cell), near, ELITE_SAFE, elite_d, groups.size(), high])
		print("GROUPS %s: %s" % [Quests.key_of(zone.cell), " ".join(groups.map(func(g): return "%s@%d,%d" % [g.kind, g.pos.x, g.pos.z]))])
		for fm in zone.farms:
			var gaps := groups.filter(func(g): return g.get("camp", false)).map(func(g): return Vector2(g.pos.x - fm.pos.x, g.pos.z - fm.pos.z).length())
			print("FARMGAP %s: nearest camp %.0f m off; %d camps" % [Quests.key_of(zone.cell), gaps.min() if not gaps.is_empty() else -1.0, gaps.size()])
	NecroCamp.place(self, seed, terrain)
	_place_chests(rng, terrain)
	if Stories.has_side(zone, "figure"):
		_place_figure(seed, terrain)
	if zone.type == "desert":
		_place_lamp(seed, terrain)
	if zone.type in ["desert", "ancient"]:
		_place_worm(seed, terrain)
	SideQuests.place(self, seed, terrain)


## Treasure chests: mostly in elite camps (one in each of up to three, guarded), one in front
## of a pyramid in the Ancient Desert; only a zone with fewer than two elite camps gets one
## hidden in the woods. Deterministic per zone; opened ones are saved by key.
## Groups per kind: the zone types' numbers were made for zones a quarter of today's area; three
## times as many (a little thinner than before, for the frame rate).
const GROUPS_PER := 6                ## groups per kind the zone lists (4 in the 1024 m zones before 0.34)
const CAMP_R := 12.0             ## m round a group's spot that must be low, flat land (tents)


func _place_chests(rng: RandomNumberGenerator, terrain: Terrain) -> void:
	var spots: Array[Vector3] = []
	for g in groups:
		if spots.size() >= 8:
			break
		if EnemyData.get_kind(g.kind).tier == "elite" and not g.has("champion"):
			# In the camp, a few metres from its middle, on level ground.
			# Clear of the camp's monsters (they stand in a ring 2.5 m out: one was born inside the
			# chest and stuck there), its fire, tent and crates (_camp's offsets).
			var keep: Array = [[Vector3.ZERO, 2.0], [Vector3(4.5, 0, -2.0), 3.4], [Vector3(-3.0, 0, 2.5), 1.6], [Vector3(-3.6, 0, 1.6), 1.6]]
			for m in g.members:
				if is_instance_valid(m):
					keep.append([(m as Node3D).position - g.pos, 1.9])
			for k in 16:
				var a := rng.randf() * TAU
				var q: Vector3 = g.pos + Vector3(cos(a), 0, sin(a)) * rng.randf_range(3.5, 5.5)
				var free := keep.all(func(kp): return Vector2(q.x - g.pos.x - kp[0].x, q.z - g.pos.z - kp[0].z).length() > float(kp[1]))
				if free and terrain.normal_at(q.x, q.z).y > 0.9 and terrain.lake_distance(q.x, q.z) > 3.0:
					spots.append(q)
					break
	var camps := spots.size()
	for c in zone.landmarks:
		var fwd := Vector3(-c.x, 0, -c.z).normalized()
		spots.append(c + fwd * 22.0)
		break
	var want := spots.size() + (1 if camps < 2 else 0)
	for tries in 1500:
		if spots.size() >= want:
			break
		var x := rng.randf_range(-Terrain.HALF + 41, Terrain.HALF - 41)
		var z := rng.randf_range(-Terrain.HALF + 41, Terrain.HALF - 41)
		var f := zone.scatter.forest.get_noise_2d(x, z) * 0.5 + 0.5
		if terrain.town_d(x, z) < 90.0 or terrain.road_distance(x, z) < 25.0 or terrain.lake_distance(x, z) < 6.0:
			continue
		if terrain.normal_at(x, z).y < 0.9 or (zone.info.get("bushes", true) and f < 0.6) or terrain.mountain(x, z) > 2.0:
			continue
		if zone.landmarks.any(func(q): return Vector2(x - q.x, z - q.z).length() < 50.0):
			continue
		if _near_dungeon(x, z):
			continue
		spots.append(Vector3(x, 0, z))
	for i in spots.size():
		var sp := spots[i]
		var ch := Chest.new()
		ch.setup("%s:%d" % [Quests.key_of(zone.cell), i], zone.level_at(sp.x, sp.z) + 1, terrain)
		ch.position = Vector3(sp.x, terrain.height_at(sp.x, sp.z), sp.z)
		ch.rotation.y = rng.randf() * TAU
		add_child(ch)
		zone.chests.append(ch)


## Champions' names: a first name from the land's own pool and a title, general or the land's,
## drawn with their own generator from the zone's seed (they were drawn after the spot search
## from 12 names and 8 titles: the same few names over and over).
const CHAMPION_NAMES := {
	"grassland": ["Gorran", "Brann", "Oswin", "Rook", "Hagen", "Wulfric", "Edda", "Marta", "Tobin", "Garrick", "Brienne", "Cedric", "Holt", "Agna", "Rufus", "Wenna"],
	"north": ["Sorvald", "Ilka", "Ragnar", "Hjalda", "Torvik", "Sigrun", "Bjarke", "Ulfa", "Eirik", "Grima", "Halvar", "Asta", "Knut", "Yrsa", "Orm", "Thyra"],
	"desert": ["Kesh", "Rasul", "Zahra", "Tamir", "Nadra", "Faruk", "Samira", "Idris", "Layla", "Harun", "Azim", "Sefa", "Jamal", "Rhea", "Khalid", "Imra"],
	"ancient": ["Thessa", "Akhet", "Nefru", "Seti", "Meru", "Khafra", "Tiye", "Ramet", "Anhur", "Isra", "Djed", "Menna", "Kamut", "Sennu", "Hatti", "Ptahmes"],
	"mediterranean": ["Dravic", "Leonid", "Kassia", "Nikos", "Thalia", "Doros", "Ione", "Stavros", "Melina", "Kastor", "Phaedra", "Aris", "Zoe", "Lykon", "Daphne", "Teukros"],
	"unholy": ["Mordrek", "Vessa", "Malva", "Corvax", "Sable", "Morwen", "Grisk", "Lenore", "Vorn", "Ashra", "Kragg", "Nyx", "Ulrik", "Hesper", "Draven", "Mirela"],
	"undead": ["Morbus", "Ossia", "Vexil", "Carrow", "Thrane", "Maul", "Sepra", "Gaunt", "Mortha", "Ravek", "Ulna", "Cindra", "Skarn", "Pestra", "Draug", "Wither"],
}
## A champion kind with names and titles of its own (the Mediterranean's cyclopes; the land's
## Greek names were for its hoplites, women's among them).
const KIND_NAMES := {
	"cyclops": ["Brontes", "Steropes", "Arges", "Polyphemus", "Gorgyros", "Ommatos", "Krataios", "Akmon",
		"Thoskar", "Brymos", "Ogygos", "Megaron", "Pyrrhos", "Lithos", "Orymnos", "Skelmis"],
}
const KIND_TITLES := {
	"cyclops": ["the Shepherd", "Rockhurler", "Shipbreaker", "the Earthshaker", "of the Caves", "Mountain-Born",
		"the Man-Eater", "Hillstrider", "the Thunderer", "Stonefist", "the Unbroken", "Skullsplitter", "the Cruel",
		"Bonecrusher", "the Hungry", "Wallbreaker"],
}
const CHAMPION_TITLES := ["the Cruel", "Ironhand", "the Red", "Bonecutter", "the Grim", "Blackheart", "the Butcher", "Two-Scars",
	"the Unbroken", "Skullsplitter", "the Hound", "One-Eye", "the Wolf", "Gutripper", "the Merciless", "Stonefist",
	"the Bloody", "Oathbreaker", "the Savage", "Halfhand", "the Vile", "Bloodaxe", "the Mad", "Widowmaker"]
const LAND_TITLES := {
	"grassland": ["of the Barrows", "Hedgebreaker", "the Reaver"], "north": ["the Frostbitten", "Icebeard", "of the Long Night"],
	"desert": ["Sandscourge", "of the Dunes", "the Sunburnt"], "ancient": ["the Tomb-Robber", "of the Sands of Old", "the Cursed"],
	"mediterranean": ["the Corsair", "Saltblood", "of the Cliffs"], "unholy": ["the Ghoulfriend", "Gravewalker", "the Pale"],
	"undead": ["the Plaguebringer", "Bonelord", "the Rotting", "Deathless"],
}


## A champion's name: by its zone, its place among the zone's champions (`slot`) and how many of
## that place's bounties were handed in (`gen`: Quests.champion_gen; a new champion stands there
## after each). The first champion of the first place keeps the name it always had.
static func champion_name(type: String, seed: int, slot := 0, gen := 0) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "champion name"]) if slot == 0 and gen == 0 else hash([seed, "champion name", slot, gen])
	var names: Array = CHAMPION_NAMES.get(type, CHAMPION_NAMES.grassland)
	var titles: Array = CHAMPION_TITLES + LAND_TITLES.get(type, [])
	var kind := champion_kind(type, seed, slot)
	if KIND_NAMES.has(kind):
		names = KIND_NAMES[kind]
		titles = KIND_TITLES[kind]
	return "%s %s" % [names[rng.randi() % names.size()], titles[rng.randi() % titles.size()]]


## The kind of a zone's champion at place `slot`: a land with a pool of champion kinds
## (ZoneTypes "champions") shuffles it by the zone's seed, so its champions are each of another
## kind; "" for the others (the land's first elite).
static func champion_kind(type: String, seed: int, slot: int) -> String:
	var pool: Array = ZoneTypes.TYPES.get(type, {}).get("champions", []).duplicate()
	if pool.is_empty():
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "champion kinds"])
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	return String(pool[slot % pool.size()])


## In the hero's first zone: single beasts of the land's easy kind (ZoneTypes.EASY), of its lowest
## level, in a ring round the first town, where no packs or tough beasts stand (_fits).
const BEGINNERS := 14
const BEGINNER_RING := 135.0         ## m from the town (Terrain.town_d) they reach at most
const PACK_SAFE := 150.0             ## m: nothing harder than EASY_TOUGH nearer than this there
const EASY_TOUGH := 1.0              ## EnemyData.toughness

func _beginners(seed: int, terrain: Terrain, forest_noise: FastNoiseLite, placed: Array[Vector3]) -> void:
	var kind := String(ZoneTypes.EASY.get(zone.type, ""))
	if kind == "":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "beginners"])
	var hub := terrain.hub()
	var made := 0
	for tries in 6000:
		if made >= BEGINNERS:
			break
		var a := rng.randf() * TAU
		var r := rng.randf_range(SAFE + 4.0, BEGINNER_RING + 60.0)
		var x := hub.x + sin(a) * r
		var z := hub.y + cos(a) * r
		if absf(x) > Terrain.HALF - 36 or absf(z) > Terrain.HALF - 36 or terrain.town_d(x, z) > BEGINNER_RING:
			continue
		if zone.level_at(x, z) > ZoneTypes.low(zone.difficulty):
			continue                     # (toward the villain's seat)
		# (on the land it likes; with too little of that here, on any)
		if not _fits(kind, x, z, terrain, forest_noise, placed, true, tries > 3000):
			continue
		var pos := Vector3(x, terrain.height_at(x, z), z)
		placed.append(pos)
		_spawn_group(kind, pos, rng, terrain, [kind] as Array[String])
		groups[-1].camp = false
		made += 1


## Whether a group of `kind` can stand at (x, z): the land it likes (`anywhere`: any), clear of the
## town, the roads, the water, the landmarks and the groups already placed. `alone`: a single beast.
func _fits(kind: String, x: float, z: float, terrain: Terrain, forest_noise: FastNoiseLite, placed: Array[Vector3], alone := false, anywhere := false) -> bool:
	var d := terrain.town_d(x, z)
	if d < (ELITE_SAFE if EnemyData.get_kind(kind).tier == "elite" else SAFE):
		return false
	if kind in CAMPERS and terrain.town_d(x, z, true) < CAMP_SAFE:
		return false
	if zone.difficulty == 1 and not alone and d < PACK_SAFE and EnemyData.toughness(kind) > EASY_TOUGH:
		return false
	if terrain.normal_at(x, z).y < 0.85 or terrain.lake_distance(x, z) < 5.0:
		return false
	if not terrain.open_ground(x, z, CAMP_R):
		return false                  # (camps were found on mountain tops and slopes)
	var road := terrain.road_distance(x, z)
	var forest := forest_noise.get_noise_2d(x, z) * 0.5 + 0.5
	match "" if anywhere else kind:
		"crab":
			var cl := terrain.lake_distance(x, z)
			if cl < 5.0 or cl > 30.0:
				return false
		"sand_snake", "bat_swarm", "wind_spirit":
			if road < 10.0:
				return false
		"spider":
			# Spiders lurk deep in the woods.
			if forest < 0.62 or road < 12.0:
				return false
		"bear":
			if forest < 0.5 or road < 15.0:
				return false
		"wolf", "snow_wolf", "dire_wolf":
			if forest < 0.5 or forest > 0.66 or road < 10.0:
				return false
		"boar", "frost_wisp", "scorpion", "ember_spirit":
			if forest > 0.5 or road < 12.0:
				return false
		"ice_troll":
			if forest < 0.45 or road < 15.0:
				return false
		"goblin":
			# Goblin camps by the water (design/world.md).
			var ld := terrain.lake_distance(x, z)
			if zone.story != "":
				# (the villain's people: all over the woods' edges, not by the water alone)
				if forest < 0.42 or forest > 0.68 or road < 22.0 or ld < 8.0:
					return false
			elif forest > 0.6 or road < 20.0 or ld < 8.0 or ld > 30.0:
				return false
		"tomb_guardian":
			# Tomb guardians watch the pyramids.
			if zone.landmarks.is_empty() or not zone.landmarks.any(func(q): return Vector2(x - q.x, z - q.z).length() < 72.0):
				return false
		"mummy", "scarab", "cobra":
			if forest > 0.55 or road < 10.0:
				return false
		"vampire":
			# Vampires stalk the thinner woods anywhere off the roads (they had the
			# cultists' band by the roads, already taken: hardly any were placed).
			if road < 12.0 or forest > 0.66:
				return false
		"bandit", "berserker", "nomad", "corsair", "hoplite", "cultist", "cultist_zealot", "foot_soldier", "bowman", "knight", "outlaw", "outlaw_archer", "shield_warrior", "spearman", "grave_robber", "pirate", "apprentice", "temple_guard", "demon_warrior", "blood_servant":
			if road < 14.0 or road > 40.0 or forest > 0.6:
				return false
	if anywhere and road < 12.0:
		return false
	if zone.landmarks.any(func(q): return Vector2(x - q.x, z - q.z).length() < 50.0):
		return false
	if _near_dungeon(x, z):
		return false
	var pos := Vector3(x, terrain.height_at(x, z), z)
	for sh in Settlement.shrine_spots(terrain):
		if sh.distance_to(pos) < 25.0:
			return false
	return not placed.any(func(p): return p.distance_to(pos) < MIN_GAP)


func _near_farm(x: float, z: float, r: float) -> bool:
	return zone.farms.any(func(f): return Vector2(x - f.pos.x, z - f.pos.z).length() < r)


## Another place for the camp drawn at `from`, FARM_GAP clear of the farms (INF: none found).
func _camp_elsewhere(kind: String, from: Vector3, terrain: Terrain, forest_noise: FastNoiseLite, placed: Array[Vector3]) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([zone._seed, kind, roundi(from.x), roundi(from.z)])
	for i in 12000:
		var x := rng.randf_range(-Terrain.HALF + 36, Terrain.HALF - 36)
		var z := rng.randf_range(-Terrain.HALF + 36, Terrain.HALF - 36)
		if not _near_farm(x, z, FARM_GAP) and _fits(kind, x, z, terrain, forest_noise, placed):
			return Vector3(x, terrain.height_at(x, z), z)
	return Vector3.INF


## CHAMPIONS named champions per zone (design/world.md, 7): the zone's elite kind, far from the
## settlement and from each other, two levels above the ordinary monsters there, with an orange
## marker on the map. Named here as the first of their place; Quests.sync_champion renames them
## after the bounties handed in.
const CHAMPIONS := 3
const CHAMPION_GAP := 160.0          ## m at least between two champions


func _spawn_champion(rng: RandomNumberGenerator, terrain: Terrain, placed: Array[Vector3]) -> void:
	var kinds: Array = zone.info.enemies.keys().filter(func(k): return EnemyData.get_kind(k).tier == "elite")
	if Stories.data(zone.story).has("champion"):
		kinds = [Stories.data(zone.story).champion]           # (the villain's own captains)
	if kinds.is_empty() and not zone.info.has("champions"):
		return
	var kind: String = kinds[0] if not kinds.is_empty() else ""
	var reach := Terrain.HALF - 190.0           # (clear of the border's mountains)
	var mine: Array[Vector3] = []
	for tries in 4000:
		if mine.size() >= CHAMPIONS:
			break
		var x := rng.randf_range(-reach, reach)
		var z := rng.randf_range(-reach, reach)
		if terrain.town_d(x, z) < ELITE_SAFE + 20.0 or terrain.normal_at(x, z).y < 0.9 or terrain.lake_distance(x, z) < 8.0 or terrain.road_distance(x, z) < 12.0:
			continue
		if not terrain.open_ground(x, z, CAMP_R):
			continue
		if zone.landmarks.any(func(q): return Vector2(x - q.x, z - q.z).length() < 55.0):
			continue
		if _near_dungeon(x, z):
			continue
		if not _walkable_to(terrain, x, z):
			continue
		var pos := Vector3(x, terrain.height_at(x, z), z)
		if placed.any(func(p): return p.distance_to(pos) < MIN_GAP) or mine.any(func(p): return p.distance_to(pos) < CHAMPION_GAP):
			continue
		var slot := mine.size()
		var own := champion_kind(zone.type, zone._seed, slot)
		if own != "":
			kind = own                       # (the land's pool: the Mediterranean's)
		var name := champion_name(zone.type, zone._seed, slot)
		var mods := ["Burning", "Swift", "Shielded", "Thorned", "Winged"]
		var e := Enemy.new()
		pos.y += 0.3
		e.setup(kind, zone.level_at(pos.x, pos.z) + 2, pos + zone.position, name, mods[rng.randi() % mods.size()])
		e.champion_slot = slot
		add_child(e)
		e.position = pos
		var g: Array[Enemy] = [e]
		e.group = g
		zone.enemies.append(e)
		groups.append({"kind": kind, "pos": pos, "members": [e], "champion": name})
		mine.append(pos)
		placed.append(pos)
		if OS.get_cmdline_user_args().has("--champion-log"):
			print("CHAMPION %s %d %s at %s, %.0f m out" % [Quests.key_of(zone.cell), slot, name, pos.snapped(Vector3.ONE), Vector2(x, z).length()])    # test


## Whether the hero can get to (x, z) from the village: a flood fill over the zone on a
## WALK_CELL m grid (made once), stepping where the ground rises no steeper than WALK_SLOPE
## between the terrain's own samples (2 m apart), and anywhere through water (he swims: lakes,
## rivers, the sea between islands). A champion stood on a rise ringed by cliffs, with no way up
## (Brontes the Man-Eater); averaged over 6 m at 42° the fill still went up a ridge of 40° and
## steeper bits (the hero walks up 45° on paper, short of it on the rough slope).
const WALK_CELL := 4.0                 ## (two terrain samples)
const WALK_SLOPE := 0.75               ## rise per metre (37°)
var _walk: PackedByteArray
var _walk_n := 0


func _walkable_to(terrain: Terrain, x: float, z: float) -> bool:
	if _walk.is_empty():
		_walk_fill(terrain)
	var i := clampi(roundi((x + Terrain.HALF) / WALK_CELL), 0, _walk_n - 1)
	var j := clampi(roundi((z + Terrain.HALF) / WALK_CELL), 0, _walk_n - 1)
	# (its cell or one beside it: a cell's sample may fall on a rock or a ledge beside the spot)
	for dj: int in [0, -1, 1]:
		for di: int in [0, -1, 1]:
			var a := i + di
			var b := j + dj
			if a >= 0 and b >= 0 and a < _walk_n and b < _walk_n and _walk[b * _walk_n + a] == 1:
				return true
	return false


func _walk_fill(terrain: Terrain) -> void:
	var us := Time.get_ticks_usec()
	var n := int(Terrain.SIZE / WALK_CELL) + 1
	_walk_n = n
	_walk = PackedByteArray()
	_walk.resize(n * n)
	var hs: PackedFloat32Array = terrain.heights       # (2 m samples: cell (i, j) is sample (2i, 2j))
	var wet := PackedByteArray()           # 0 not known yet, 1 dry, 2 water
	wet.resize(n * n)
	var is_wet := func(k: int) -> bool:
		if wet[k] == 0:
			var x := (k % n) * WALK_CELL - Terrain.HALF
			var z := (k / n) * WALK_CELL - Terrain.HALF
			wet[k] = 2 if terrain.in_sea(x, z) or terrain.lake_distance(x, z) < 0.0 else 1
		return wet[k] == 2
	var start := roundi((terrain.hub().y + Terrain.HALF) / WALK_CELL) * n + roundi((terrain.hub().x + Terrain.HALF) / WALK_CELL)
	_walk[start] = 1
	var queue := PackedInt32Array([start])
	var from := PackedInt32Array()          # (test: the way back, --walk-to X,Z)
	from.resize(n * n)
	var head := 0
	var rise := WALK_SLOPE * Terrain.STEP
	var N := Terrain.N
	while head < queue.size():
		var k := queue[head]
		head += 1
		var i := k % n
		var j := k / n
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var a: int = i + d.x
			var b: int = j + d.y
			if a < 0 or b < 0 or a >= n or b >= n:
				continue
			var o := b * n + a
			if _walk[o] == 1:
				continue
			var h0 := hs[(2 * j) * N + 2 * i]
			var hm := hs[(2 * j + d.y) * N + 2 * i + d.x]
			var h1 := hs[(2 * b) * N + 2 * a]
			if (absf(hm - h0) > rise or absf(h1 - hm) > rise) and not (is_wet.call(k) and is_wet.call(o)):
				continue
			_walk[o] = 1
			from[o] = k
			queue.append(o)
	var ua := OS.get_cmdline_user_args()
	var wi := ua.find("--walk-to")
	if wi >= 0 and wi + 1 < ua.size():
		var q := ua[wi + 1].split(",")
		var k := clampi(roundi((float(q[1]) + Terrain.HALF) / WALK_CELL), 0, n - 1) * n + clampi(roundi((float(q[0]) + Terrain.HALF) / WALK_CELL), 0, n - 1)
		var way := []
		while _walk[k] == 1 and k != start and way.size() < 2000:
			way.append("%d,%d%s(%.0f)" % [(k % n) * WALK_CELL - Terrain.HALF, (k / n) * WALK_CELL - Terrain.HALF, "~" if is_wet.call(k) else "", hs[(2 * (k / n)) * Terrain.N + 2 * (k % n)]])
			k = from[k]
		way.reverse()
		print("WALKTO ", " ".join(way.filter(func(w): return way.find(w) % 6 == 0 or "~" in w)))
	var pi_ := ua.find("--walk-png")            # test: the reach as a picture (grey: height, red: out of reach)
	if pi_ >= 0 and pi_ + 1 < ua.size():
		var img := Image.create(n, n, false, Image.FORMAT_RGB8)
		for k in n * n:
			var hv := clampf((hs[(2 * (k / n)) * Terrain.N + 2 * (k % n)] + 5.0) / 90.0, 0.0, 1.0)
			var col := Color(hv, hv, hv)
			if is_wet.call(k):
				col = Color(0.2, 0.35, 0.7)
			if _walk[k] != 1:
				col = col.lerp(Color(0.9, 0.1, 0.1), 0.55)
			img.set_pixel(k % n, k / n, col)
		img.save_png(ua[pi_ + 1])
	if OS.get_cmdline_user_args().has("--champion-log"):
		print("WALK %s %d of %d cells reachable, %.0f ms" % [Quests.key_of(zone.cell), queue.size(), n * n, (Time.get_ticks_usec() - us) / 1000.0])     # test


## A land's rare beasts (ZoneTypes "rare": kind -> the chance of one in a zone; the grassland's
## gryphons and dragons), by the zone's seed (a rng of their own: the other spawns stay where they
## were). A gryphon: champion strength, unnamed, a level over the zone's strongest. A dragon: a
## boss of one colour with a name of its own, far above the zone (EnemyData level_add), lying out
## in the open far from the village, and marked on the map so it can be gone round.
const DRAGON_NAMES := ["Vyrathax", "Szornyx", "Kalvoreth", "Ormungald", "Thraxinor", "Velkaris", "Drogmund", "Ysmeralth",
	"Charvoss", "Nidhrak", "Auremyr", "Zalgarax", "Morvenir", "Skaldrith", "Ithrandax", "Boruvax"]
const DRAGON_TITLES := {
	"dragon_red": ["the Crimson", "Flamewing", "the Burning Doom", "Ashmaker"],
	"dragon_green": ["the Venomous", "Blightscale", "the Rotting Breath", "Mirefang"],
	"dragon_gold": ["the Gilded", "Sunscale", "the Radiant", "Goldhoard"],
	"dragon_black": ["the Black", "Nightwing", "the Shadow of the Hills", "Doomscale"],
	"dragon_blue": ["the Frozen", "Frostwing", "the White Death", "Rimescale"],
}


func _spawn_rare(terrain: Terrain, placed: Array[Vector3]) -> void:
	var rare: Dictionary = zone.info.get("rare", {})
	if rare.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([zone._seed, "rare beasts"])
	var force := OS.get_cmdline_user_args().has("--rare-all")      # test: every rare beast in every such zone
	var reach := Terrain.HALF - 190.0
	for k: String in rare:
		if rng.randf() >= float(rare[k]) and not force:
			continue
		var kind := k
		if k == "dragon":
			kind = EnemyData.DRAGONS[rng.randi() % EnemyData.DRAGONS.size()]
		var data: Dictionary = EnemyData.get_kind(kind)
		for tries in 2000:
			var x := rng.randf_range(-reach, reach)
			var z := rng.randf_range(-reach, reach)
			if terrain.town_d(x, z) < ELITE_SAFE + (120.0 if k == "dragon" else 40.0) or terrain.normal_at(x, z).y < 0.9 \
					or terrain.lake_distance(x, z) < 12.0 or terrain.road_distance(x, z) < 25.0:
				continue
			if not terrain.open_ground(x, z, CAMP_R * (2.0 if k == "dragon" else 1.0)):
				continue
			if zone.landmarks.any(func(q): return Vector2(x - q.x, z - q.z).length() < 60.0) or _near_dungeon(x, z):
				continue
			var pos := Vector3(x, terrain.height_at(x, z), z)
			if placed.any(func(p): return p.distance_to(pos) < MIN_GAP * (2.0 if k == "dragon" else 1.0)):
				continue
			var e := Enemy.new()
			pos.y += 0.3
			if k == "dragon":
				var name := "%s %s" % [DRAGON_NAMES[rng.randi() % DRAGON_NAMES.size()], DRAGON_TITLES[kind][rng.randi() % 4]]
				e.setup(kind, ZoneTypes.top(zone.difficulty) + int(data.get("level_add", 0)), pos + zone.position, name, "", "boss")
			else:
				e.setup(kind, zone.level_at(pos.x, pos.z) + 2, pos + zone.position, "", "", "champion")
			add_child(e)
			e.position = pos
			var g: Array[Enemy] = [e]
			e.group = g
			zone.enemies.append(e)
			groups.append({"kind": kind, "pos": pos, "members": [e], "rare": true})
			placed.append(pos)
			if OS.get_cmdline_user_args().has("--champion-log"):
				print("RARE %s %s level %d at %s, %.0f m out" % [Quests.key_of(zone.cell), e.stats.display_name, e.stats.level, pos.snapped(Vector3.ONE), Vector2(x, z).length()])    # test
			break


## `cast`: just these kinds, one each (NecroCamp; it lays its own camp).
func _spawn_group(kind: String, center: Vector3, rng: RandomNumberGenerator, terrain: Terrain, cast: Array[String] = []) -> void:
	var data: Dictionary = EnemyData.get_kind(kind)
	var n := cast.size() if not cast.is_empty() else rng.randi_range(data.group.x, data.group.y)
	# The place's level (Zone.level_at: each part of the zone has its own); elites one more.
	var lvl := zone.level_at(center.x, center.z) + (1 if data.tier == "elite" else 0)
	var lo := ZoneTypes.low(zone.difficulty)
	var members: Array[Enemy] = []
	for i in n:
		var a := TAU * i / n + rng.randf() * 0.5
		var off := Vector3(cos(a), 0, sin(a)) * (2.5 if n > 1 else 0.0)
		var p := center + off
		p.y = terrain.height_at(p.x, p.z) + 0.3
		var e := Enemy.new()
		e.setup(cast[i] if not cast.is_empty() else _member_kind(kind, i, rng), clampi(lvl + rng.randi_range(-1, 0), lo, ZoneTypes.top(zone.difficulty)), p + zone.position)
		add_child(e)
		e.position = p
		members.append(e)
		zone.enemies.append(e)       # registered in World.enemies when the zone is attached
	for e in members:
		e.group = members
	var camp: bool = kind in CAMPERS and cast.is_empty()
	var fire: Array = _camp(center, rng, terrain, kind != "goblin") if camp else []
	groups.append({"kind": kind, "pos": center, "members": members, "camp": camp or not cast.is_empty(), "fire": fire})


## The garrison of a villain's castle or village: a few of its people at each of its places.
func garrison(at: Vector3, yard: Array, kinds: Array, rng: RandomNumberGenerator) -> void:
	var n := 0
	for i in range(0, yard.size(), 2):
		var cast: Array[String] = []
		for q in 2 + (i % 4) / 2:
			cast.append(String(kinds[n % kinds.size()]))
			n += 1
		var c: Vector3 = at + yard[i]
		_spawn_group(cast[0], Vector3(c.x, zone.terrain.height_at(c.x, c.z), c.z), rng, zone.terrain, cast)
		groups[-1].camp = false
		groups[-1]["garrison"] = true


## Cultist camps are mixed: acolytes and zealots together (the camp's own kind first, then
## one of the other, the rest either).
func _member_kind(kind: String, i: int, rng: RandomNumberGenerator) -> String:
	const MIXED := {"foot_soldier": ["foot_soldier", "bowman", "foot_soldier", "knight"], "outlaw": ["outlaw", "outlaw_archer", "outlaw"],
		"shield_warrior": ["shield_warrior", "raider_bowman", "shield_warrior"], "spearman": ["spearman", "desert_archer", "spearman"], "pirate": ["pirate", "corsair_archer", "pirate"],
		"skeleton": ["skeleton"], "demon_warrior": ["demon_warrior", "fire_imp", "demon_warrior"]}      # (a troop: its second a bowman)
	if MIXED.has(kind):
		return MIXED[kind][i % (MIXED[kind] as Array).size()]
	const CULT := ["cultist", "cultist_zealot"]
	if kind not in CULT or i == 0:
		return kind
	var other: String = CULT[1 - CULT.find(kind)]
	if i == 1:
		return other
	return CULT[rng.randi_range(0, 1)]


## Nobody camps right in front of a dungeon's entrance.
func _near_dungeon(x: float, z: float) -> bool:
	if zone.farms.any(func(f): return Vector2(x - f.pos.x, z - f.pos.z).length() < Farm.CLEAR):
		return true                       # (and no camps on a farm)
	if not zone.mine.is_empty() and Vector2(x - zone.mine.pos.x, z - zone.mine.pos.z).length() < 24.0:
		return true                       # (nor in the old mine's yard)
	return zone.dungeons.any(func(dg): return Vector2(x - dg.pos.x, z - dg.pos.z).length() < (60.0 if dg.kind == "necropolis" else 45.0 if Dungeon.in_graveyard(dg.kind) else 35.0))      # (the Necropolis's palace reaches ~45 m out)


const CAMPERS := ["bandit", "goblin", "berserker", "nomad", "corsair", "cultist", "cultist_zealot", "outlaw", "foot_soldier", "shield_warrior", "spearman", "grave_robber", "pirate", "apprentice", "temple_guard", "demon_warrior"]
var figure: GoldenFigure          ## the zone's golden figure (null: none, or picked up)


## The golden figure: in one of the zone's camps (its own draw from the zone's seed), lying a
## few metres from the fire, clear of the tent, the crates, the camp's people and a chest.
func _place_figure(seed: int, terrain: Terrain) -> void:
	var camps := groups.filter(func(g): return g.get("camp", false))
	if camps.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "golden figure"])
	var g: Dictionary = camps[rng.randi() % camps.size()]
	var keep: Array = [[Vector3.ZERO, 2.0], [Vector3(4.5, 0, -2.0), 3.4], [Vector3(-3.0, 0, 2.5), 1.4], [Vector3(-3.6, 0, 1.6), 1.4]]
	for m in g.members:
		if is_instance_valid(m):
			keep.append([(m as Node3D).position - g.pos, 1.2])
	for ch in zone.chests:
		keep.append([ch.position - g.pos, 1.5])
	for k in 40:
		var a := rng.randf() * TAU
		var q: Vector3 = g.pos + Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.5, 5.0)
		if not keep.all(func(kp): return Vector2(q.x - g.pos.x - kp[0].x, q.z - g.pos.z - kp[0].z).length() > float(kp[1])):
			continue
		if terrain.normal_at(q.x, q.z).y < 0.9 or terrain.lake_distance(q.x, q.z) < 3.0:
			continue
		figure = GoldenFigure.new()
		figure.setup(zone, zone.level_at(q.x, q.z) + 1)
		figure.position = Vector3(q.x, terrain.height_at(q.x, q.z), q.z)
		figure.rotation.y = rng.randf() * TAU
		add_child(figure)
		zone.bare.append(Vector2(q.x, q.z))      # (the grass round it short: it was lost in it)
		if OS.get_cmdline_user_args().has("--figure-log"):
			print("FIGURE %s in the %s camp at %s" % [Quests.key_of(zone.cell), g.kind, (q + zone.position).snapped(Vector3.ONE)])      # test
		return


var lamp: GoldenLamp              ## the Desert zone's golden lamp (null: none, or taken)
var side := {}                    ## the side quests' pieces here, by name (SideQuests.place)


## The golden lamp: out in the open sand of a Desert zone (its own draw from the zone's seed),
## well away from the town, the roads, the camps and the dungeon, on flat ground one can walk to.
func _place_lamp(seed: int, terrain: Terrain) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "golden lamp"])
	for k in 400:
		var x := rng.randf_range(-Terrain.HALF + 40, Terrain.HALF - 40)
		var z := rng.randf_range(-Terrain.HALF + 40, Terrain.HALF - 40)
		if terrain.town_d(x, z) < 110.0 or _near_dungeon(x, z):
			continue
		if terrain.normal_at(x, z).y < 0.93 or terrain.lake_distance(x, z) < 10.0 or terrain.road_distance(x, z) < 14.0:
			continue
		if not terrain.open_ground(x, z, 4.0) or not _walkable_to(terrain, x, z):
			continue
		if groups.any(func(g): return Vector2(x - g.pos.x, z - g.pos.z).length() < 30.0):
			continue
		lamp = GoldenLamp.new()
		lamp.setup(zone, zone.level_at(x, z) + 1)
		lamp.position = Vector3(x, terrain.height_at(x, z), z)
		lamp.rotation.y = rng.randf() * TAU
		add_child(lamp)
		zone.bare.append(Vector2(x, z))
		if OS.get_cmdline_user_args().has("--lamp-log"):
			print("LAMP %s at %s" % [Quests.key_of(zone.cell), (lamp.position + zone.position).snapped(Vector3.ONE)])      # test
		return


var worm: Sandworm                ## the desert zones' sandworm (null: none)
const WORM_NAMES := ["Shaigor", "Old Hollowmaw", "Uthrakh", "The Dune-Mother", "Zhurran", "Gorath-Ul", "The Buried King", "Ashkarra",
	"The Long Hunger", "Mazhrak", "Sandgrinder", "Ouroth"]


## The sandworm of a desert zone, and its hunting ground out in the deep sand, marked by old bones
## (its own draw from the zone's seed).
func _place_worm(seed: int, terrain: Terrain) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "sandworm"])
	worm = Sandworm.new()
	worm.zone = zone
	var at := Vector3.INF
	for k in 1500:
		var x := rng.randf_range(-Terrain.HALF + 90, Terrain.HALF - 90)
		var z := rng.randf_range(-Terrain.HALF + 90, Terrain.HALF - 90)
		if terrain.town_d(x, z) < 190.0 or _near_dungeon(x, z) or terrain.normal_at(x, z).y < 0.94 \
				or terrain.road_distance(x, z) < 34.0 or terrain.lake_distance(x, z) < 34.0:
			continue
		# (all of it open: the fight wants room)
		if not terrain.open_ground(x, z, 20.0) or not _walkable_to(terrain, x, z):
			continue
		if groups.any(func(g): return Vector2(x - g.pos.x, z - g.pos.z).length() < (30.0 if k < 900 else 18.0)):
			continue
		if zone.landmarks.any(func(q): return Vector2(x - q.x, z - q.z).length() < 85.0):
			continue
		at = Vector3(x, terrain.height_at(x, z), z)
		break
	var home := at
	if at != Vector3.INF:
		var bones := WormBones.new()
		bones.position = at
		bones.rotation.y = rng.randf() * TAU
		bones.build(terrain, rng)
		add_child(bones)
	else:
		home = Vector3(terrain.hub().x, terrain.height_at(terrain.hub().x, terrain.hub().y), terrain.hub().y)
	worm.setup_worm(zone, zone.level_at(home.x, home.z) + 3, WORM_NAMES[rng.randi() % WORM_NAMES.size()], home + zone.position)
	if at == Vector3.INF:
		worm.ground = Vector3.INF          # (no such place here: it only hunts)
	worm.on_slain = SideQuests.worm_slain.bind(zone)
	add_child(worm)
	worm.position = home - Vector3(0, Sandworm.DEEP, 0)
	zone.enemies.append(worm)
	if OS.get_cmdline_user_args().has("--worm-log"):
		print("WORM %s %s level %d, ground %s" % [Quests.key_of(zone.cell), worm.champion, worm.stats.level, worm.ground.snapped(Vector3.ONE)])     # test


## A small camp: a fire ring, and for bandits a tent and crates.
func _camp(center: Vector3, rng: RandomNumberGenerator, terrain: Terrain, tent: bool) -> Array:
	var props := [["campfire", Vector3(0, 0, 0), 1.2]]
	if tent:
		props.append(["tent", Vector3(4.5, 0, -2.0), 3.2])
		props.append(["crate", Vector3(-3.0, 0, 2.5), 0.8])
		props.append(["crate", Vector3(-3.6, 0, 1.6), 0.7])
	var crates: Array[Node3D] = []
	var fire := []                             # (gone with its people: StoryWorks._ending)
	for pr in props:
		var path := "res://assets/props/%s.glb" % pr[0]
		if not ResourceLoader.exists(path):
			continue
		var n: Node3D = load(path).instantiate()
		add_child(n)
		var p: Vector3 = center + pr[1]
		var yaw := rng.randf() * TAU
		if pr[0] == "campfire":
			fire.append(n)
		if pr[0] == "tent":
			yaw = atan2(-pr[1].x, -pr[1].z)     # (its opening, the model's +Z, toward the fire)
		if pr[0] == "crate":
			Placement.lay_on_ground(n, terrain, p, float(pr[2]), yaw)
			crates.append(n)
		else:
			Placement.put_on_ground(n, terrain, p, float(pr[2]), yaw)
		if pr[0] == "tent":
			Placement.add_box_collision(n)
	Placement.add_joint_collision(crates)
	return fire
