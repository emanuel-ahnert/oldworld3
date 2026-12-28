class_name Farm
extends Node3D
## A farm out in the country (design/world.md): a farmhouse (Farmhouse) and a
## barn, a pig pen with pigs rooting about (monsters, like boars: Spawner), fields with their crop (not in the North: wheat in
## the grasslands, lavender by the sea, pumpkins in the Unholy lands) and farmers working them,
## friendly to the hero. No monsters camp near it (Spawner), no trees grow on it (Scatter).
## Built by the settlement (Settlement.build); positions zone-local.
## A family's farm ("Applegate's Farm", its name shown on walking in): the farmer and his wife
## are Applegates, each pig has a name. The farmer's quest (Quests.take_farm): walking up to
## them, the hero is asked to put down one of their pigs by name; they go and stand by the pen
## meanwhile, mourn it when it dies ("Oh poor Herbert!"), thank him and hand him the reward
## there. Another pig killed instead: they are upset.

const BARN := "res://assets/buildings/barn.glb"
const CLEAR := 42.0              ## m round the middle kept free of monsters
const CROPS := {"grassland": "wheat", "mediterranean": "lavender", "unholy": "pumpkin", "undead": "pumpkin"}
## The layout, farm-local (+Z toward the town): [x, z] of the buildings, the pen, the fields.
## The fields in the middle; the farmhouse at their head and the barn on their right, both
## with their doors toward them; the pig pen on their left by the house.
const HOUSE_AT := Vector2(0.0, -9.0)
const BARN_AT := Vector2(19.0, 10.0)
const PEN := Rect2(-23.0, 2.0, 8.0, 8.0)
const FIELDS := [Rect2(-11.0, 1.0, 22.0, 8.0), Rect2(-11.0, 11.0, 22.0, 8.0)]

var terrain: Terrain
var index := 0                   ## in Zone.farms
var family := ""
var farm_name := ""              ## "Applegate's Farm"
var house: Farmhouse
var _man: Villager
var _wife: Villager
var crop := ""
var robed := false        ## the farmers in the desert's white robes (Villager.desert_dress)
var _basis := Basis()
var _center := Vector3.ZERO


## Where a zone's farms go: 150-330 m from the settlement, near a road but off it, on open
## level ground, away from the landmarks, graveyards, dungeons and each other. [{pos, yaw}]
static func spots(terrain: Terrain, info: Dictionary, seed: int, avoid: Array[Vector3]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 230
	for n in int(info.get("farms", 0)):
		for tries in 1500:
			var a := rng.randf() * TAU
			var d := rng.randf_range(150.0, 330.0) * Terrain.SIZE / 1024.0      # (spread with the zone: set for 1024 m)
			var x := sin(a) * d
			var z := cos(a) * d
			var road := terrain.road_distance(x, z)
			if road < 26.0 or road > 70.0 or terrain.lake_distance(x, z) < 28.0:
				continue
			if terrain.normal_at(x, z).y < 0.95 or not terrain.open_ground(x, z, 22.0):
				continue
			if avoid.any(func(q): return Vector2(q.x - x, q.z - z).length() < 75.0):
				continue
			if Settlement.shrine_spots(terrain).any(func(s): return Vector2(s.x - x, s.z - z).length() < 45.0):
				continue
			if out.any(func(o): return Vector2(o.pos.x - x, o.pos.z - z).length() < 140.0):
				continue
			out.append({"pos": Vector3(x, terrain.height_at(x, z), z), "yaw": atan2(-x, -z)})
			break
	return out


## The middle of a farm's pig pen, zone-local (Spawner puts the pigs there).
static func pen_center(f: Dictionary) -> Vector3:
	var c := PEN.get_center()
	var p: Vector3 = Vector3(f.pos) + Basis(Vector3.UP, float(f.yaw)) * Vector3(c.x, 0, c.y)
	return Vector3(p.x, 0, p.z)


## The points round a farm kept free of trees (Scatter: Graveyard.CLEARING m each).
static func clearings(f: Dictionary) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var b := Basis(Vector3.UP, float(f.yaw))
	for q in [Vector2(0, -9), Vector2(-12, 5), Vector2(12, 5), Vector2(-12, 16), Vector2(12, 16), Vector2(-19, 6), Vector2(19, 10)]:
		out.append(Vector3(f.pos) + b * Vector3(q.x, 0, q.y))
	return out


static func build(parent: Node3D, p_terrain: Terrain, f: Dictionary, zone_type: String, info: Dictionary, seed: int, p_index := 0) -> Farm:
	var farm := Farm.new()
	farm.name = "Farm"
	farm.terrain = p_terrain
	farm.index = p_index
	farm.family = family_of(f)
	farm.farm_name = ("%s' Farm" if farm.family.ends_with("s") else "%s's Farm") % farm.family
	farm.crop = String(CROPS.get(zone_type, ""))
	farm.robed = zone_type in Villager.ROBED_LANDS
	parent.add_child(farm)
	farm._make(f, info, seed, zone_type)
	return farm


func _at(q: Vector2) -> Vector3:
	var p := _center + _basis * Vector3(q.x, 0, q.y)
	return Vector3(p.x, terrain.height_at(p.x, p.z), p.z)


func _make(f: Dictionary, info: Dictionary, seed: int, zone_type: String) -> void:
	_center = Vector3(f.pos)
	_basis = Basis(Vector3.UP, float(f.yaw))
	var yaw := float(f.yaw)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, _center.x, "farm"])
	# The farmhouse, the land's own (Farmhouse), and the barn beside it; both facing the yard.
	var hp := _at(HOUSE_AT)
	house = Farmhouse.build(self, terrain, hp, yaw, zone_type, float(info.get("grime", 0.35)))
	var zone := _zone()
	if zone:
		zone.bare_rects.append([Vector2(hp.x, hp.z), yaw, Vector2(Farmhouse.W / 2.0, Farmhouse.D / 2.0)])      # (no grass through its floor)
	_put(BARN, _at(BARN_AT), 9.5, yaw + PI / 2)        # its doors toward the fields (-X)
	_pen(rng)
	if crop != "":
		for r: Rect2 in FIELDS:
			_field(r, rng)
	# Farmers: going about the fields, the pen and the yard.
	var spots: Array = [_at(Vector2(0, -3)), _at(Vector2(14, 10)), _at(PEN.get_center() + Vector2(PEN.size.x * 0.5 + 1.2, 0))]
	for r: Rect2 in (FIELDS if crop != "" else []):
		for k in 3:
			spots.append(_at(r.position + Vector2(rng.randf() * r.size.x, rng.randf() * r.size.y)))
	if crop == "":
		spots.append(_at(Vector2(4, 6)))
		spots.append(_at(Vector2(-6, 12)))
	for i in 2:
		var v := Villager.new()
		v.look = Villager.farmer_look(rng, "male" if i % 2 == 0 else "female")      # a farmer and his wife
		v.spots = spots
		v.robed = robed
		var first: Array = MEN if i == 0 else WOMEN
		v.title = "%s %s" % [first[rng.randi() % first.size()], family]
		v.role = "Farmer"
		v.setup("farmer", spots[i] - Vector3(0, spots[i].y, 0), terrain, true, seed + 31 + i)
		v.ground = house.ground
		add_child(v)
		if i == 0:
			_man = v
		else:
			_wife = v
	add_to_group("farms")


# --- the family, the pigs and the farmer's quest -------------------------------------------

## Family names for the farms (made up, homely), and the farmers' first names.
const FAMILIES := ["Applegate", "Thornbury", "Hedgecombe", "Butterworth", "Fairweather", "Oakshott", "Brambleby",
	"Haywood", "Millward", "Ashcombe", "Whitlock", "Barleycorn", "Greenaway", "Turnbull", "Cobbold", "Pennyfeather",
	"Mossop", "Ditchfield", "Hollowell", "Merriweather", "Bancroft", "Fenwick", "Goodbody", "Kettleby", "Lambkin",
	"Nettleton", "Pickering", "Rowntree", "Stubbs", "Tillman", "Yardley", "Haverford", "Cotterill", "Puddifoot",
	"Swallowtail", "Woolcombe", "Honeysett", "Buttercup", "Furrow", "Hayloft"]
const MEN := ["Tom", "Will", "Ned", "Hal", "Jack", "Rob", "Giles", "Bert", "Sam", "Harry", "Ben", "Walt", "Jem", "Abe"]
const WOMEN := ["Mary", "Annie", "Bess", "Joan", "Meg", "Nell", "Kate", "Alice", "Rose", "Molly", "Agnes", "Liz", "Hetty", "Martha"]
## What you'd call a pig.
const PIGS := ["Herbert", "Hilde", "Gertrude", "Bertha", "Rosie", "Truffles", "Hamlet", "Clementine", "Mabel",
	"Otto", "Bruno", "Frieda", "Gustav", "Ernie", "Dolly", "Pumpkin", "Chops", "Snuffles", "Trudy", "Waldo",
	"Agatha", "Percy", "Doris", "Horace", "Porkington", "Babette", "Oinkus", "Lady Trotter", "Sir Snoutley",
	"Mudpie", "Rasher", "Petunia", "Bluebell", "Barnaby", "Winifred", "Humphrey", "Ottoline", "Crackling"]
const SOWS := ["Hilde", "Gertrude", "Bertha", "Rosie", "Clementine", "Mabel", "Frieda", "Dolly", "Trudy", "Agatha",
	"Doris", "Babette", "Lady Trotter", "Petunia", "Bluebell", "Winifred", "Ottoline"]

const OFFER_R := 15.0            ## m from a farmer: they call the hero over and ask (at 5 m only one who bumped into them was asked)
const TURN_IN_R := 10.0          ## m from the farmer: the quest handed in
const NEAR := 30.0               ## m from the middle: on the farm (its name shown)

var _in := -1                    ## the hero on the farm: -1 not known yet (starting there: no banner)
var _asked := false              ## asked already (the quest is taken at once; not asked twice)
var _thanking := false           ## the pig mourned and the thanks being said: no hand-in meanwhile
var _thanked := false            ## thanked for it already (the hero was too far off to hand it in then)
var _turn_in_at := 0.0           ## not before then (bags full: asked again in a while)


static func family_of(f: Dictionary) -> String:
	return FAMILIES[absi(hash([snappedf(float(f.pos.x), 0.1), snappedf(float(f.pos.z), 0.1), "family"])) % FAMILIES.size()]


## `n` names for a farm's pigs, all different (the same farm always the same names).
static func pig_names(f: Dictionary, n: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([snappedf(float(f.pos.x), 0.1), snappedf(float(f.pos.z), 0.1), "pigs"])
	var pool := PIGS.duplicate()
	var out := []
	for i in mini(n, pool.size()):
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out


func _zone() -> Zone:
	return get_parent().get_parent() as Zone if get_parent() else null


func _key() -> String:
	var z := _zone()
	return Quests.key_of(z.cell) if z else ""


## Which of its two troubles a farm has first: the pig or the raid, the other one on a later visit.
## The farms of a zone take turns, which begins is chance. (The raid always came first, so hardly
## anyone was ever asked about a pig.)
func _pig_first() -> bool:
	for a in ["--pig-first", "--raid-first"]:
		if a in OS.get_cmdline_user_args():
			return a == "--pig-first"            # test
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Game.seed, _key(), "farm first"])
	return (rng.randi_range(0, 1) + index) % 2 == 0


## The pig comes before the raid here, and is still to be asked for.
func _pig_due(p: Player) -> bool:
	return _pig_first() and not _asked and not p.quests.farm_done(_key(), index) and _pigs().any(func(e): return e.pet_name != "")


## The farm's pigs alive.
func _pigs() -> Array:
	var z := _zone()
	if z == null:
		return []
	return z.enemies.filter(func(e): return is_instance_valid(e) and e.farm_i == index and e.kind == "pig" and not e.stats.dead)


## Raiders about: the two into the house, the door shut behind them (true); over: out again, to
## stand before the steps. Each call sees to the door; false once they are out and it is shut.
var _hiding := false
var _coming_out := false


func _hide(on: bool) -> void:
	if on == _hiding:
		return
	_hiding = on
	_coming_out = not on
	var way := house.way_in()
	if on:
		_send(_man, way, house.at(-1.3, 0.4), 4.0)
		_send(_wife, way, house.at(1.9, 0.2), 4.0)
		_face_out(PI)
	else:
		way.reverse()
		var front := Farmhouse.D / 2.0 + Farmhouse.STEP_TOP + 2.4
		_send(_man, way, house.at(Farmhouse.DOOR_X - 0.9, front), Villager.WALK * 1.4)
		_send(_wife, way, house.at(Farmhouse.DOOR_X + 0.9, front), Villager.WALK * 1.4)
		_face_out(0.0)


## `way` as far as it still lies before them (called back halfway in, or already inside).
func _send(v: Villager, way: Array[Vector3], to: Vector3, speed: float) -> void:
	var w: Array[Vector3] = way.duplicate()
	if _hiding and house.indoors(v.position) or (not _hiding and not house.indoors(v.position)):
		w.clear()
	v.route = w
	v.stay = to
	v.stay_speed = speed


func _face_out(turn: float) -> void:
	var g := global_transform.basis * (_basis * Vector3(0, 0, 1))
	_man.stay_face = atan2(-g.x, -g.z) + turn
	_wife.stay_face = _man.stay_face


func _see_to_door() -> void:
	if not _hiding and not _coming_out:
		return
	var open := false
	var out := true
	for v: Villager in [_man, _wife]:
		var inside := house.indoors(v.position)
		var near := house.door_dist(v.position) < (4.5 if _hiding else 2.0)
		if _hiding:
			open = open or (near and not v.route.is_empty())      # (until the last is through)
		else:
			open = open or inside or near
			out = out and not inside and v.route.is_empty()
	house.open = open
	for v: Villager in [_man, _wife]:
		v.visible = not (house.shut() and house.indoors(v.position))       # (their names showed through the walls)
	if _coming_out and out and not open:
		_coming_out = false


func _process(_dt: float) -> void:
	var p := World.player
	if p == null or _man == null or _wife == null:
		return
	_see_to_door()
	var hero := p.global_position
	var mid := to_global(_center)
	if Combatant.now() >= _mark_at and hero.distance_to(mid) < 120.0:
		_mark_at = Combatant.now() + 0.4
		_man.mark(_mark(p))
	var inside := Vector2(hero.x - mid.x, hero.z - mid.z).length() < NEAR
	if inside and _in == 0 and Combatant.now() - p.respawned_at > 3.0:
		p.entered_town.emit(farm_name, "")         # (its name, like a town's)
	_in = 1 if inside else 0
	_point_here(p, mid)
	if _raid(p, inside):
		return                                     # (raiders on the farm: SideQuests "raid")
	if _rest:
		_rest = inside
		return                                     # (thanked for the one trouble: the other another time)
	var key := _key()
	var q := p.quests.farm_quest(key, index)
	if not q.is_empty() and not _pig_known:
		_check_pig(p, q)
	# While the quest is open, the two stand by the pen watching (until it is handed in).
	var watching := not q.is_empty()
	if watching and _man.stay == Vector3.INF:
		_to_pen()
	elif not watching and _man.stay != Vector3.INF and not _thanking and not _coming_out:
		_man.stay = Vector3.INF
		_wife.stay = Vector3.INF
	if p.stats.dead:
		return
	if q.is_empty():
		if _asked or p.quests.farm_done(key, index) or p.stats.in_combat():
			return
		var close := _man.global_position.distance_to(hero) < OFFER_R or _wife.global_position.distance_to(hero) < OFFER_R
		if close:
			_offer(p)
		return
	if int(q.have) >= int(q.need) and not _thanking and Combatant.now() >= _turn_in_at \
			and _man.global_position.distance_to(hero) < TURN_IN_R:
		if not _thanked:
			_man.say("Thank you for your help.", 4.0)
			_thanked = true
		if p.hand_in_farm(q, _zone()):
			_rest = true
			_man.stay = Vector3.INF
			_wife.stay = Vector3.INF
		else:
			_turn_in_at = Combatant.now() + 5.0     # (bags full: asked again in a while)


var _mark_at := 0.0


## The farm's quests (its raid, its pig) lead here on the minimap, to the raiders or the pig and
## back again for the thanks (Quests.has_way).
func _point_here(p: Player, mid: Vector3) -> void:
	var rkey := "%s:%d" % [_key(), index]
	for q in p.quests.active:
		if not q.has("goal") and ((String(q.get("find", "")) == "raid" and String(q.get("find_key", "")) == rkey)
				or (q.has("farm") and String(q.zone) == _key() and int(q.farm) == index)):
			q.goal = [mid.x, mid.z]
			q.goal_done = true


## The mark over the farmer: "?" the raid or the pig seen to, "!" the pig still to be asked for
## (not while a raid is to come first, or just paid for), "".
func _mark(p: Player) -> String:
	var key := _key()
	var rkey := "%s:%d" % [key, index]
	for q in p.quests.active:
		if String(q.get("find", "")) == "raid" and String(q.get("find_key", "")) == rkey:
			return "?" if int(q.have) >= int(q.need) else ""
	var fq := p.quests.farm_quest(key, index)
	if not fq.is_empty():
		return "?" if int(fq.have) >= int(fq.need) else ""
	if _asked or _rest or p.quests.farm_done(key, index) or (p.quests.find_state("raid", rkey) != "done" and not _pig_due(p)):
		return ""
	return "!" if _pigs().any(func(e): return e.pet_name != "") else ""


## The raid (SideQuests "raid", once per farm): the first time the hero comes onto the farm
## (_pig_first: only once the pig is seen to and he has been away), raiders come running at it from the far side; the farmers run for the
## house, shut the door and stay in until they are slain, then come out and the farmer pays. True while it holds
## the farm (no pig quest meanwhile).
const RAIDERS := 3
## They came for this farm and don't give up like wild ones (Enemy.LEASH): they start on its far
## side, so the hero at its near edge is some 50 m from their home already.
const RAID_LEASH := 130.0
const RAID_GRACE := 20.0
var _raided := false             ## the raid begun this visit (its raiders out)
var _rest := false               ## the raid or the pig just paid for: the other not until the hero has been away


func _raid(p: Player, inside: bool) -> bool:
	var z := _zone()
	if z == null or z.spawner == null:
		return false
	var zkey := _key()
	var rkey := "%s:%d" % [zkey, index]
	if p.quests.find_state("raid", rkey) == "done":
		return false
	var q := {}
	for aq in p.quests.active:
		if String(aq.get("find", "")) == "raid" and String(aq.get("find_key", "")) == rkey:
			q = aq
	if q.is_empty():
		if _raided or _hiding:
			_raided = false                        # (dropped, leaving the zone: again next time)
			_hide(false)
		if not inside or p.stats.dead or p.stats.in_combat() or Combatant.now() - p.respawned_at < 3.0 \
				or not p.quests.farm_quest(zkey, index).is_empty() or _rest or _pig_due(p):
			return false
		var kind := SideQuests.raider_kind(z)
		_raiders(p, z, "raid@" + rkey, RAIDERS)
		q = p.quests.take_find("raid", z, "Defend %s" % farm_name, SideQuests.level_of(z) + 1,
			{"big": true, "need": RAIDERS, "tag": "raid@" + rkey, "find_key": rkey,
			"hint": "drive off the %s" % SideQuests.plural(kind).to_lower(), "done_hint": "to the %ss" % family})
		_man.say("%s! Get to the house!" % SideQuests.plural(kind), 3.5)
		var tw := create_tween()
		tw.tween_callback(func(): _wife.say("Help us, please!", 3.0)).set_delay(1.2)
		_hide(true)
		SideQuests.started(p, q)
		return true
	if int(q.have) < int(q.need):
		_hide(true)
		if not _raided:
			# A save loaded in the middle of the raid: what is left of them, once he is back on the farm.
			if inside and not p.stats.dead and Combatant.now() - p.respawned_at >= 3.0:
				_raiders(p, z, "raid@" + rkey, int(q.need) - int(q.have))
		elif _raiders_left("raid@" + rkey).is_empty():
			q.have = q.need                        # (none left, whoever slew them)
			SideQuests.progress(p, q)
		return true
	# Driven off: they come out again; the farmer pays once the hero comes to him.
	_hide(false)
	if _coming_out:
		return true
	if _man.global_position.distance_to(p.global_position) < TURN_IN_R and not p.stats.in_combat() and Combatant.now() >= _turn_in_at:
		if SideQuests.pay(p, q, z, _man.title if _man.title != "" else "", "", "rare"):
			_man.say("They're gone... thank the gods you came by when you did. Take this, it's the least we owe you.", 5.0)
			_man.stay = Vector3.INF
			_wife.stay = Vector3.INF
			_raided = false
			_rest = true
		else:
			_turn_in_at = Combatant.now() + 5.0
	return true


func _raiders_left(tag: String) -> Array:
	return _zone().enemies.filter(func(e): return is_instance_valid(e) and e.quest_tag == tag and not e.stats.dead)


## `n` raiders at the farm: those left from an earlier visit, the rest new, running at it from the
## side away from the hero.
func _raiders(p: Player, z: Zone, tag: String, n: int) -> void:
	_raided = true
	var left := _raiders_left(tag)
	for e: Enemy in left:
		e.engage(false)
	var mid := to_global(_center)
	var away := Vector3(mid.x - p.global_position.x, 0, mid.z - p.global_position.z).normalized()
	if away.length() < 0.5:
		away = Vector3.FORWARD
	var side := away.cross(Vector3.UP)
	for k in range(left.size(), n):
		var at := mid + away * 26.0 + side * (k - (RAIDERS - 1) * 0.5) * 3.0
		var e := SideQuests.spawn(z, SideQuests.raider_kind(z), SideQuests.level_of(z), at, tag)
		e.leash = RAID_LEASH
		e.leash_grace = RAID_GRACE
		e.engage(false)


var _pig_known := false          ## the open quest's pig is one of the farm's (_check_pig)


## A quest from when the farm's pigs had other names: about one of those it has.
func _check_pig(p: Player, q: Dictionary) -> void:
	var z := _zone()
	var pigs := z.enemies.filter(func(e): return is_instance_valid(e) and e.farm_i == index and e.pet_name != "") if z else []
	if pigs.is_empty():
		return
	_pig_known = true
	if int(q.have) >= int(q.need) or pigs.any(func(e): return e.pet_name == String(q.pig)):
		return
	var n: String = pigs[0].pet_name
	q.merge({"pig": n, "plural": n, "farm_name": farm_name, "title": "Help the farmer: %s" % n}, true)
	p.quests_changed.emit()


## The farmer asks: one of the pigs alive, by name.
func _offer(p: Player) -> void:
	var pigs := _pigs().filter(func(e): return e.pet_name != "")
	if pigs.is_empty():
		return
	_asked = true
	var pig: Enemy = pigs[randi() % pigs.size()]
	var n := pig.pet_name
	_man.say("Our %s has turned nasty: bit my wife twice this week. I haven't the heart... would you see to %s for us?"
		% [n, "her" if n in SOWS else "him"])
	var tw := create_tween()
	tw.tween_callback(func(): _wife.say("Mind you leave the others be!", 4.5)).set_delay(3.5)
	p.quests.take_farm(_zone(), index, farm_name, n, pig.stats.level)
	p.message.emit("New quest: Help the farmer: %s" % n)
	Audio.sfx("stat_up", -6.0)
	p.quests_changed.emit()
	_to_pen()


## The two to the pen's gate, side by side, facing the pigs.
func _to_pen() -> void:
	var gate := PEN.get_center() + Vector2(PEN.size.x * 0.5 + 1.4, 0)
	_man.stay = _at(gate + Vector2(0, -0.8))
	_wife.stay = _at(gate + Vector2(0, 0.8))
	var d := _basis * Vector3(-1, 0, 0)            # (toward the pen)
	var g := global_transform.basis * d
	_man.stay_face = atan2(-g.x, -g.z)
	_wife.stay_face = _man.stay_face


## One of a farm's pigs died to the hero (Player): the quest's pig mourned, thanked for,
## handed in; another one: dismay.
static func pig_killed(e: Enemy) -> void:
	var cell := Vector2i(roundi(e.home.x / Terrain.SIZE), roundi(e.home.z / Terrain.SIZE))
	for n in e.get_tree().get_nodes_in_group("farms"):
		var f := n as Farm
		if f and f.index == e.farm_i and f._zone() and f._zone().cell == cell:
			f._pig_died(e)
			return


func _pig_died(e: Enemy) -> void:
	var p := World.player
	if p == null or _man == null or _wife == null:
		return
	var key := _key()
	var q := p.quests.farm_quest(key, index)
	if not q.is_empty() and int(q.have) < int(q.need) and String(q.pig) == e.pet_name:
		p.quests.farm_pig(key, index, e.pet_name)
		p.message.emit("%s: complete! Ready to turn in." % q.title)
		Audio.sfx("stat_up")
		p.quests_changed.emit()
		_thanking = true
		_wife.say("Oh poor %s!" % e.pet_name, 3.0)
		var tw := create_tween()
		tw.tween_callback(func(): _man.say("Thank you for your help.", 4.0)).set_delay(2.2)
		tw.tween_callback(func():
			_thanking = false
			_thanked = true).set_delay(1.4)          # (handed in now if he's near, else when he comes back)
		return
	if p.global_position.distance_to(e.global_position) > 45.0:
		return
	var lines: Array
	if not q.is_empty() and int(q.have) < int(q.need):
		lines = ["Oh no, not %s! It's %s we meant!" % [e.pet_name, q.pig], "Not %s! Not that one!" % e.pet_name,
			"%s?! We said %s!" % [e.pet_name, q.pig], "Oh no, not those pigs! Only %s!" % q.pig]
	else:
		lines = ["Oh no, not %s!" % e.pet_name, "Hey! Those are our pigs!", "%s! What did %s ever do to you?" % [e.pet_name, e.pet_name],
			"Leave our pigs alone!"]
	var who := _wife if randf() < 0.6 else _man
	who.say(lines[randi() % lines.size()], 3.5)


func _put(path: String, at: Vector3, size: float, yaw: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var n: Node3D = load(path).instantiate()
	add_child(n)
	Placement.put_on_ground(n, terrain, Vector3(at.x, 0, at.z), size, yaw, false, 0.15)
	Placement.add_footing(n, path)
	Placement.add_planks(n, path)          # (wooden doors, boards and a floor where the grass showed inside)
	Placement.add_box_collision(n)


# --- the pig pen ---------------------------------------------------------------------------

## A rail fence round PEN (posts every 1.5 m, two rails), a gap for a gate toward the fields.
## The pigs inside are monsters of their own (Spawner: "pig", one group, keeping to the pen).
func _pen(rng: RandomNumberGenerator) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.26, 0.16)
	wood.roughness = 0.95
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	add_child(body)
	var c := [PEN.position, PEN.position + Vector2(PEN.size.x, 0), PEN.end, PEN.position + Vector2(0, PEN.size.y), PEN.position]
	for side in 4:
		var a: Vector2 = c[side]
		var b: Vector2 = c[side + 1]
		var n := ceili(a.distance_to(b) / 1.5)
		for i in n:
			var q0 := a.lerp(b, float(i) / n)
			var q1 := a.lerp(b, float(i + 1) / n)
			if side == 1 and i == n / 2:
				continue                    # the gate, toward the yard
			var w0 := _at(q0)
			var w1 := _at(q1)
			_box(st, w0 + Vector3(0, 0.5, 0), Vector3(0.1, 1.1, 0.1), 0.0)
			for h in [0.45, 0.85]:
				var mid := (w0 + w1) * 0.5 + Vector3(0, h, 0)
				var flat := Vector2(w1.x - w0.x, w1.z - w0.z)
				_box(st, mid, Vector3(flat.length(), 0.07, 0.05), -flat.angle())
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			var flat2 := Vector2(w1.x - w0.x, w1.z - w0.z)
			bs.size = Vector3(flat2.length(), 1.2, 0.2)
			cs.shape = bs
			cs.position = (w0 + w1) * 0.5 + Vector3(0, 0.6, 0)
			cs.rotation.y = -flat2.angle()
			body.add_child(cs)
	var mi := MeshInstance3D.new()
	st.generate_normals()
	mi.mesh = st.commit()
	mi.material_override = wood
	mi.visibility_range_end = 160.0
	add_child(mi)



## A box (centre, size, yaw) into the surface tool, its faces outward (Godot: clockwise front).
static func _box(st: SurfaceTool, c: Vector3, s: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var h := s * 0.5
	var corners := []
	for k in 8:
		corners.append(c + b * Vector3(h.x * (1 if k & 1 else -1), h.y * (1 if k & 2 else -1), h.z * (1 if k & 4 else -1)))
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		st.add_vertex(corners[f[0]])
		st.add_vertex(corners[f[1]])
		st.add_vertex(corners[f[2]])
		st.add_vertex(corners[f[0]])
		st.add_vertex(corners[f[2]])
		st.add_vertex(corners[f[3]])


# --- the fields ----------------------------------------------------------------------------

## A field (farm-local rect): plowed soil following the ground, furrows across it, the crop in
## rows on the ridges.
func _field(r: Rect2, rng: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := ceili(r.size.x / 0.5)
	var nz := ceili(r.size.y / 0.3)
	var grid := []
	for j in nz + 1:
		var row := []
		for i in nx + 1:
			var q := r.position + Vector2(r.size.x * i / nx, r.size.y * j / nz)
			var w := _at(q)
			var ridge := j % 2 == 0
			row.append([w + Vector3(0, 0.07 if ridge else 0.02, 0), Color(0.33, 0.23, 0.14) if ridge else Color(0.2, 0.13, 0.08)])
		grid.append(row)
	for j in nz:
		for i in nx:
			var a: Array = grid[j][i]
			var b: Array = grid[j][i + 1]
			var c: Array = grid[j + 1][i + 1]
			var d: Array = grid[j + 1][i]
			for v in [a, b, c, a, c, d]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	st.generate_normals()
	var soil := MeshInstance3D.new()
	soil.mesh = st.commit()
	var sm := StandardMaterial3D.new()
	sm.vertex_color_use_as_albedo = true
	sm.vertex_color_is_srgb = true            # (read as linear, the soil came out pale tan)
	sm.roughness = 1.0
	soil.material_override = sm
	soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	soil.visibility_range_end = 220.0
	add_child(soil)
	# The crop on the ridges.
	var mesh: Mesh = _crop_mesh()
	if mesh == null:
		return
	var step: Vector2 = {"wheat": Vector2(0.32, 0.6), "lavender": Vector2(0.9, 1.2), "pumpkin": Vector2(1.3, 1.2)}[crop]
	var xs: Array = []
	var x := 0.3
	while x < r.size.x - 0.2:
		var z := 0.3
		while z < r.size.y - 0.2:
			if crop != "pumpkin" or rng.randf() < 0.6:
				xs.append(Vector2(x + rng.randf_range(-0.08, 0.08), z))
			z += step.y
		x += step.x
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for k in xs.size():
		var q: Vector2 = r.position + xs[k]
		var w := _at(q) + Vector3(0, 0.05, 0)
		var s: float = {"wheat": rng.randf_range(0.85, 1.15), "lavender": rng.randf_range(0.8, 1.1), "pumpkin": rng.randf_range(0.7, 1.3)}[crop]
		mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), w))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_end = 140.0
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if crop == "wheat" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mmi)


static var _meshes := {}


func _crop_mesh() -> Mesh:
	if _meshes.has(crop):
		return _meshes[crop]
	var m: Mesh = null
	match crop:
		"wheat":
			m = _wheat_mesh()
		"pumpkin":
			m = _pumpkin_mesh()
		"lavender":
			m = _glb_mesh("res://assets/nature/lavender.glb", 0.75)
	_meshes[crop] = m
	return m


## A tuft of wheat: five stalks (crossed thin quads), each with a heavier golden ear on top.
static func _wheat_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for s in 5:
		var base := Vector3(rng.randf_range(-0.09, 0.09), 0, rng.randf_range(-0.09, 0.09))
		var lean := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		var h := rng.randf_range(0.85, 1.05)
		var top := base + lean + Vector3(0, h, 0)
		for k in 2:
			var side := Vector3(0.012, 0, 0) if k == 0 else Vector3(0, 0, 0.012)
			var eside := side * 2.6
			var ear0 := base.lerp(top, 0.8)
			for q in [[base, ear0, side, Color(0.62, 0.55, 0.28), Color(0.78, 0.66, 0.32)], [ear0, top + Vector3(0, 0.05, 0), eside, Color(0.85, 0.68, 0.3), Color(0.92, 0.78, 0.4)]]:
				var a: Vector3 = q[0]
				var b: Vector3 = q[1]
				var w: Vector3 = q[2]
				var verts := [[a - w, q[3]], [a + w, q[3]], [b + w, q[4]], [b - w, q[4]]]
				for idx in [0, 1, 2, 0, 2, 3]:
					st.set_color(verts[idx][1])
					st.set_normal(Vector3.UP)
					st.add_vertex(verts[idx][0])
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.9
	mesh.surface_set_material(0, mat)
	return mesh


## A pumpkin: a squat ribbed ball, orange, darker in the grooves, a short brown stem.
static func _pumpkin_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lat := 8
	var lon := 24
	var pts := []
	for i in lat + 1:
		var t := PI * i / lat
		var row := []
		for j in lon + 1:
			var p := TAU * j / lon
			var rib := 1.0 + 0.09 * cos(p * 8.0)
			var r := 0.3 * sin(t) * rib
			var y := 0.2 - 0.2 * cos(t)
			var groove := clampf(0.5 + 0.5 * cos(p * 8.0), 0.0, 1.0)
			row.append([Vector3(cos(p) * r, y, sin(p) * r), Color(0.62, 0.28, 0.06).lerp(Color(0.92, 0.5, 0.12), groove)])
		pts.append(row)
	for i in lat:
		for j in lon:
			var a: Array = pts[i][j]
			var b: Array = pts[i][j + 1]
			var c: Array = pts[i + 1][j + 1]
			var d: Array = pts[i + 1][j]
			for v in [a, b, c, a, c, d]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	_box(st, Vector3(0, 0.43, 0), Vector3(0.05, 0.1, 0.05), 0.3)
	st.generate_normals()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.6
	mesh.surface_set_material(0, mat)
	return mesh


## A glTF model's first mesh, scaled to `height` m with its bottom at 0 (lavender).
static func _glb_mesh(path: String, height: float) -> Mesh:
	if not ResourceLoader.exists(path):
		return null
	var scene: Node3D = load(path).instantiate()
	var mis := scene.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty():
		scene.free()
		return null
	var src: Mesh = (mis[0] as MeshInstance3D).mesh
	var aabb := src.get_aabb()
	var s := height / maxf(aabb.size.y, 0.001)
	var st := SurfaceTool.new()
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		st.clear()
		st.create_from(src, si)
		var arrays := st.commit_to_arrays()
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for k in v.size():
			v[k] = Vector3((v[k].x - aabb.get_center().x) * s, (v[k].y - aabb.position.y) * s, (v[k].z - aabb.get_center().z) * s)
		arrays[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var m := src.surface_get_material(si)
		if path.get_file().get_basename() in Scatter.CARD_TREES and m is BaseMaterial3D:
			# A procedural plant (the lavender): its leaf cards and stems as the wild ones, in
			# the wind.
			var box := Vector4(0.0, 0.0, 0.0, height)
			var give := float(Scatter.WIND.get(path.get_file().get_basename(), 1.0))
			m = Scatter.leaf_material(m, Color.WHITE, 0.0, box, give) if (m as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED \
				else Scatter.bark_material(m, Color.WHITE, box, give)
		out.surface_set_material(si, m)
	scene.free()
	return out
