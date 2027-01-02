class_name SideQuests
extends RefCounted
## The side quests (design/quests.md), each once per zone (Quests.finds, "type@x,z"):
##   bottle     a message in a bottle by the water: a treasure map, a chest dug up where it shows
##   soldier    a dying soldier by a road: his sword to his wife in the town
##   idol       a cursed idol in a ruin (Unholy and Undead lands): the dead rise; it drains the
##              hero's health until a wizard destroys it
##   wrappings  a mummy's wrappings on an altar by the pyramids (Ancient Desert): his servant
##              rises; slain, he leaves a scarab amulet a wizard buys
##   hides      the leatherworker wants pelts of the zone's beasts (they drop while it is open)
##   ore        the blacksmith's mine was taken by raiders: their foreman slain, a sack of ore
##              back to him, and he forges something fine
##   caravan    the merchant's caravan was waylaid on a road: its crates back to him
##   raid       raiders fall on a farm as the hero comes by: driven off, the farmer pays (Farm)
##   kidnap     raiders took a mother's child to their camp for a ransom: the kidnappers slain,
##              the child led home to the town
##   pirates    a ship run aground on a sea beach, its crew falling upon the town's people: the
##              fisherman wants them dead (PirateShip; not in the Unholy and Undead lands)
##   worm       a wizard in the deserts wants a tooth of the sandworm (Sandworm); its slayer finds
##              one on it without being asked, too
## The world's pieces are placed with the zone (place, from Spawner.generate), the townsfolk's
## offers and hand-ins come through Settlement (greet, town_process).

const REACH := 1.8               ## m: walking onto a thing picks it up
const TALK := 3.0                ## m: this close one speaks to the hero
const RAIDERS_NEAR := 90.0       ## m: a quest's raiders are there once the hero comes this near


## The level of what a zone's townsfolk ask for and pay in: the middle of its range.
static func level_of(z: Zone) -> int:
	return ZoneTypes.low(z.difficulty) + ZoneTypes.LEVELS / 2 - 1


## The level of a piece out in the world, by its place (zone-local: a child of the spawner).
static func level_at(z: Zone, n: Node3D) -> int:
	return z.level_at(n.position.x, n.position.z)


## The raiders of a land: its own campers, else bandits.
static func raider_kind(z: Zone) -> String:
	for k in z.info.enemies:
		if k in ["bandit", "nomad", "corsair", "berserker", "cultist"]:
			return String(k)
	return {"ancient": "nomad", "undead": "cultist"}.get(z.type, "bandit")


static func plural(kind: String) -> String:
	return Quests._plural(String(EnemyData.get_kind(kind).name))


static func zone_key(z: Zone) -> String:
	return Quests.key_of(z.cell)


## Horizontal distance from the hero (INF without one; a big drop in height counts as far).
static func hero_dist(n: Node3D) -> float:
	var p := World.player
	if p == null or not n.is_inside_tree():
		return INF
	var d := p.global_position - n.global_position
	if absf(d.y) > 4.0:
		return INF
	return Vector2(d.x, d.z).length()


## A quest's enemy: no respawn, counted by its tag, registered with the zone.
static func spawn(z: Zone, kind: String, level: int, at: Vector3, tag: String, champion := "") -> Enemy:
	var e := Enemy.new()
	at.y = World.height_at(at.x, at.z)
	e.setup(kind, level, at, champion)
	e.no_respawn = true
	e.quest_tag = tag
	e.prepare()
	z.spawner.add_child(e)
	e.global_position = at
	e.home = at
	z.enemies.append(e)
	World.enemies.append(e)
	return e


## A quest item for the bags (it can't be worn, sold or thrown away).
static func item(item_name: String, kind: String, ilvl: int, text: String) -> Dictionary:
	return {"name": item_name, "slot": "quest", "kind": kind, "ilvl": ilvl, "rarity": "epic", "stats": {}, "text": text}


static func bag_index(p: Player, kind: String) -> int:
	for i in p.bag.size():
		if String(p.bag[i].get("kind", "")) == kind:
			return i
	return -1


static func take_item(p: Player, kind: String) -> void:
	var i := bag_index(p, kind)
	if i >= 0:
		p.bag.remove_at(i)
		p.inventory_changed.emit()


## Puts a quest item in the bags (false, said, when they are full).
static func give_item(p: Player, it: Dictionary) -> bool:
	if p.bag.size() >= Items.BAG_SIZE:
		p.message.emit("Your bags are full: make room to take the %s" % String(it.name).to_lower())
		return false
	p.add_item(it)
	p.looted.emit(String(it.name), Items.color(it), 0)
	return true


## What `who` said on giving quest `q`, kept with it for the tracker (Quests.words). Returns the words.
static func told(q: Dictionary, who: String, words: String) -> String:
	q["by"] = who
	q["said"] = words
	return words


## A new side quest: said, its sound.
static func started(p: Player, q: Dictionary) -> void:
	p.message.emit("New quest: %s" % q.title)
	Audio.sfx("stat_up", -6.0)
	p.quests_changed.emit()
	p.saved_point.emit()


static func progress(p: Player, q: Dictionary) -> void:
	if int(q.have) >= int(q.need):
		p.message.emit("%s: complete! %s" % [q.title, String(q.get("done_msg", "Ready to turn in."))])
		Audio.sfx("stat_up")
	p.quests_changed.emit()


## A side quest handed in: `who` says `line`, money and XP, an item of `rarity` ("" none).
## False (nothing done) when the bags have no room for the item. `gives`: the quest item handed
## over for it (its kind), out of the bags first: its room takes the reward.
static func pay(p: Player, q: Dictionary, z: Zone, who: String, line: String, rarity := "rare", gives := "") -> bool:
	var frees := 1 if gives != "" and bag_index(p, gives) >= 0 else 0
	if rarity != "" and p.bag.size() - frees >= Items.BAG_SIZE:
		if Combatant.now() > _full_told + 5.0 or Combatant.now() < _full_told:       # (asked every frame by some)
			_full_told = Combatant.now()
			p.message.emit("Your bags are full: make room for your reward")
		return false
	if frees > 0:
		take_item(p, gives)
	if who != "" and line != "":
		p.npc_say(who, line)
	p.quests.active.erase(q)
	p.quests.set_find(String(q.find), String(q.get("find_key", q.zone)), "done")
	var gained := Quests.reward_xp(q, p.stats.level)
	var cash := Quests.reward_money(q)
	p.money += cash
	var got := ""
	if rarity != "":
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var it := Items.generate(int(q.level), rarity, p.cls, rng)
		p.add_item(it)
		got = ", " + String(it.name)
	var outgrown := z != null and ZoneTypes.outgrown(z.difficulty, p.stats.level)
	var shown := int(gained * Rules.XP_RATE * (ZoneTypes.OUTGROWN_XP if outgrown else 1.0))
	p.message.emit("%s done: %d XP, %s%s" % [q.title, shown, Items.money_text(cash), got])
	Audio.sfx("level_up", -4.0)
	p._gain_xp(gained)
	p.inventory_changed.emit()
	p.quests_changed.emit()
	p.saved_point.emit()
	return true


static var _full_told := -10.0


# --- materials and shapes ---------------------------------------------------------------

static func mat(c: Color, rough := 0.85, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = glow
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func part(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.visibility_range_end = 120.0
	parent.add_child(mi)
	return mi


static func box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


static func cyl(r_top: float, r_bot: float, h: float, seg := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	return c


static func ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	return s


## A soft star now and then over a find (as GoldenFigure's glint): call tick() each frame.
class Glint extends MeshInstance3D:
	var t := randf() * 2.6

	func _init(size := 0.4, c := Color(1.0, 0.92, 0.6)) -> void:
		var q := QuadMesh.new()
		q.size = Vector2(size, size)
		mesh = q
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		var tex := GradientTexture2D.new()
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		var gr := Gradient.new()
		gr.set_color(0, Color(c, 1.0))
		gr.set_color(1, Color(c, 0.0))
		tex.gradient = gr
		gm.albedo_texture = tex
		gm.albedo_color = Color(1, 1, 1, 0)
		material_override = gm
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func _process(dt: float) -> void:
		t = fmod(t + dt, 2.6)
		var k := clampf(1.0 - absf(t - 0.3) / 0.3, 0.0, 1.0)
		(material_override as StandardMaterial3D).albedo_color.a = 0.1 + k * k * 0.8


## A find's light: a shaft of gold standing on it and a glow about it, to be seen over the grass from
## a good way off (a glint alone was overlooked).
class Shine extends Node3D:
	const TALL := 3.6
	static var _tex := {}
	var _mats: Array[StandardMaterial3D] = []
	var _t := randf() * TAU

	func _init(c := Color(1.0, 0.8, 0.28)) -> void:
		_pane(Vector2(0.75, TALL), TALL * 0.5, c, "shaft")
		_pane(Vector2(1.7, 1.7), 0.35, c, "glow")

	func _pane(size: Vector2, y: float, c: Color, kind: String) -> void:
		var q := QuadMesh.new()
		q.size = size
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA          # (mixed, not added: it shows on snow and sand by day too)
		m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if kind == "shaft" else BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_texture = _picture(kind)
		m.albedo_color = c
		_mats.append(m)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.y = y
		add_child(mi)

	static func _picture(kind: String) -> Texture2D:
		if not _tex.has(kind):
			var im := Image.create(32, 64, false, Image.FORMAT_RGBA8)
			for y in 64:
				for x in 32:
					var u := (x + 0.5) / 16.0 - 1.0
					var v := (y + 0.5) / 64.0                # (0 at the top)
					var a := 0.0
					if kind == "shaft":
						a = pow(1.0 - absf(u), 1.6) * pow(v, 1.3) * smoothstep(1.0, 0.93, v)
					else:
						a = pow(maxf(0.0, 1.0 - Vector2(u, v * 2.0 - 1.0).length()), 1.8)
					im.set_pixel(x, y, Color(1, 1, 1, a))
			_tex[kind] = ImageTexture.create_from_image(im)
		return _tex[kind]

	func _process(dt: float) -> void:
		_t = fmod(_t + dt * 2.2, TAU)
		for m in _mats:
			m.albedo_color.a = 0.8 + 0.2 * sin(_t)


# --- placing them with the zone ---------------------------------------------------------

## A spot in the zone (zone-local, on the ground) passing `ok` (x, z) -> bool, else INF.
static func find_spot(terrain: Terrain, rng: RandomNumberGenerator, ok: Callable, from := 90.0, to := 0.0, tries := 400) -> Vector3:
	var reach := to if to > 0.0 else Terrain.HALF - 40.0
	for k in tries:
		var a := rng.randf() * TAU
		var d := rng.randf_range(from, reach)
		var x := terrain.hub().x + sin(a) * d
		var z := terrain.hub().y + cos(a) * d
		if absf(x) > Terrain.HALF - 30.0 or absf(z) > Terrain.HALF - 30.0 or terrain.town_d(x, z) < from:
			continue
		if ok.call(x, z):
			return Vector3(x, terrain.height_at(x, z), z)
	return Vector3.INF


## The zone's side quests' pieces (Spawner.generate, after its monsters and camps).
static func place(sp: Spawner, seed: int, terrain: Terrain) -> void:
	var z := sp.zone
	if terrain.ocean:
		return
	var key := zone_key(z)
	var want := func(t: String) -> bool: return Stories.has_side(z, t)
	var clear := func(x: float, zz: float, r: float) -> bool:
		if sp._near_dungeon(x, zz) or not terrain.open_ground(x, zz, r) or not sp._walkable_to(terrain, x, zz):
			return false
		return not sp.groups.any(func(g): return Vector2(x - g.pos.x, zz - g.pos.z).length() < 30.0)
	var rng := RandomNumberGenerator.new()
	# The bottle, on a shore; the treasure's place somewhere else in the zone.
	rng.seed = hash([seed, "bottle"])
	var shore := _shore(sp, terrain, rng)
	if shore != Vector3.INF and want.call("bottle"):
		rng.seed = hash([seed, "bottle dig"])
		var dig := find_spot(terrain, rng, func(x, zz):
			return terrain.normal_at(x, zz).y > 0.9 and terrain.lake_distance(x, zz) > 10.0 and terrain.road_distance(x, zz) > 10.0 \
				and Vector2(x - shore.x, zz - shore.z).length() > 120.0 and clear.call(x, zz, 4.0), 100.0)
		if dig != Vector3.INF:
			var b := Bottle.new()
			b.setup(z, dig)
			b.position = shore
			b.rotation.y = rng.randf() * TAU
			sp.add_child(b)
			var t := Treasure.new()
			t.setup(z)
			t.position = dig
			sp.add_child(t)
			sp.side["bottle"] = b
			sp.side["treasure"] = t
	# The soldier, by a road (most zones).
	rng.seed = hash([seed, "soldier"])
	if rng.randf() < 0.7 and want.call("soldier"):
		var at := find_spot(terrain, rng, func(x, zz):
			var rd := terrain.road_distance(x, zz)
			return rd > Terrain.ROAD_WIDTH * 0.5 + 2.0 and rd < Terrain.ROAD_WIDTH * 0.5 + 5.0 and terrain.normal_at(x, zz).y > 0.9 \
				and terrain.lake_distance(x, zz) > 6.0 and clear.call(x, zz, 2.0), 120.0, 380.0, 900)
		if at != Vector3.INF:
			var s := Soldier.new()
			s.setup(z, rng)
			s.position = at
			s.rotation.y = rng.randf() * TAU
			sp.add_child(s)
			sp.side["soldier"] = s
	# The idol, in a ruin.
	if not z.ruins.is_empty() and want.call("idol"):
		rng.seed = hash([seed, "idol"])
		var r: Dictionary = z.ruins[rng.randi() % z.ruins.size()]
		var ip: Vector3 = r.pos
		var idol := Idol.new()
		idol.zone = z
		idol.position = Vector3(ip.x, terrain.height_at(ip.x, ip.z), ip.z)
		idol.rotation.y = float(r.yaw)
		sp.add_child(idol)
		sp.side["idol"] = idol
	# The wrappings' altar, by the pyramids.
	if z.type == "ancient" and not z.landmarks.is_empty() and want.call("wrappings"):
		rng.seed = hash([seed, "altar"])
		var lm: Vector3 = z.landmarks[0]
		var at := Vector3.INF
		for k in 300:
			var a := rng.randf() * TAU
			var d := rng.randf_range(45.0, 90.0)
			var x := lm.x + sin(a) * d
			var zz := lm.z + cos(a) * d
			if terrain.normal_at(x, zz).y > 0.93 and clear.call(x, zz, 3.0) and terrain.road_distance(x, zz) > 8.0 \
					and z.landmarks.all(func(l): return Vector2(x - l.x, zz - l.z).length() > 40.0):
				at = Vector3(x, terrain.height_at(x, zz), zz)
				break
		if at != Vector3.INF:
			var al := Altar.new()
			al.zone = z
			al.position = at
			al.rotation.y = atan2(lm.x - at.x, lm.z - at.z)
			sp.add_child(al)
			sp.side["altar"] = al
	# The old mine, at a mountain's foot (planned with the zone, Zone.compute), where he can walk to.
	if not z.mine.is_empty() and want.call("ore"):
		var front := Vector3(z.mine.pos) + Basis(Vector3.UP, float(z.mine.yaw)) * Vector3(0, 0, 6.0)
		if sp._walkable_to(terrain, front.x, front.z):
			var m := Mine.new()
			m.zone = z
			m.position = z.mine.pos
			m.rotation.y = float(z.mine.yaw)
			sp.add_child(m)
			sp.side["mine"] = m
	# The caravan's wreck, on a road.
	rng.seed = hash([seed, "caravan"])
	var wp := find_spot(terrain, rng, func(x, zz):
		var rd := terrain.road_distance(x, zz)
		return rd < Terrain.ROAD_WIDTH * 0.5 and terrain.normal_at(x, zz).y > 0.93 and terrain.lake_distance(x, zz) > 10.0 \
			and clear.call(x, zz, 3.0) and terrain.open_ground(x, zz, 7.0), 150.0, 380.0, 1500)
	if wp != Vector3.INF and want.call("caravan"):
		var w := Wreck.new()
		w.zone = z
		w.position = wp
		w.rotation.y = rng.randf() * TAU
		sp.add_child(w)
		sp.side["wreck"] = w
	# The kidnappers' camp: one of the zone's camps (people's, not goblins').
	var camps := sp.groups.filter(func(g): return g.get("camp", false) and g.kind != "goblin")
	if not camps.is_empty() and z.settlement and want.call("kidnap"):
		rng.seed = hash([seed, "kidnap"])
		var g: Dictionary = camps[rng.randi() % camps.size()]
		var kc := KidnapCamp.new()
		kc.zone = z
		kc.group = g
		kc.position = g.pos
		sp.add_child(kc)
		sp.side["kidnap"] = kc
	# The pirates' ship, on a beach of the sea.
	if z.settlement and want.call("pirates"):
		var taken: Array = [z.landmarks, z.farms.map(func(f): return f.pos), z.ruins.map(func(r): return r.pos), sp.groups.map(func(g): return g.pos),
			sp.side.values().map(func(n): return (n as Node3D).position)].reduce(func(a, b): return Array(a) + Array(b), [])
		var ps := PirateShip.spot(terrain, z.type, seed, taken)
		if not ps.is_empty():
			var ship := PirateShip.new()
			ship.zone = z
			ship.position = ps.pos
			ship.rotation.y = float(ps.yaw)
			if sp._walkable_to(terrain, ship.to_local2(Vector2(1, 14)).x, ship.to_local2(Vector2(1, 14)).z):
				sp.add_child(ship)
				sp.side["pirates"] = ship
			else:
				ship.free()
	if OS.get_cmdline_user_args().has("--side-log"):
		for k in sp.side:
			print("SIDE %s %s at %s" % [key, k, ((sp.side[k] as Node3D).position + z.position).snapped(Vector3.ONE)])     # test


## A spot on a river bank or a lake shore (zone-local), a few metres from the water, or INF:
## along the rivers and round the lakes (a random search seldom hit the narrow strip).
static func _shore(sp: Spawner, terrain: Terrain, rng: RandomNumberGenerator) -> Vector3:
	var cands: Array[Vector2] = []
	for r in terrain.rivers:
		var pts: PackedVector2Array = r.pts
		for i in range(1, pts.size() - 1, 3):
			var dir := (pts[i + 1] - pts[i - 1]).normalized()
			var side := Vector2(-dir.y, dir.x) * (1.0 if rng.randf() < 0.5 else -1.0)
			cands.append(pts[i] + side * (float(r.width) * 0.5 + rng.randf_range(2.0, 5.0)))
	for l in terrain.lakes:
		for k in 24:
			var a := rng.randf() * TAU
			cands.append(Vector2(l.center) + Vector2(cos(a), sin(a)) * (float(l.radius) + rng.randf_range(2.0, 6.0)))
	for i in range(cands.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := cands[i]
		cands[i] = cands[j]
		cands[j] = tmp
	for c in cands:
		var ld := terrain.lake_distance(c.x, c.y)
		if absf(c.x) > Terrain.HALF - 30.0 or absf(c.y) > Terrain.HALF - 30.0 or terrain.town_d(c.x, c.y) < 80.0:
			continue
		if ld < 1.2 or ld > 6.0 or terrain.is_water(c.x, c.y) or terrain.normal_at(c.x, c.y).y < 0.8:
			continue
		if sp._near_dungeon(c.x, c.y) or not sp._walkable_to(terrain, c.x, c.y):
			continue
		if sp.groups.any(func(g): return Vector2(c.x - g.pos.x, c.y - g.pos.z).length() < 30.0):
			continue
		return Vector3(c.x, terrain.height_at(c.x, c.y), c.y)
	return Vector3.INF


# --- the townsfolk ----------------------------------------------------------------------

## A townsperson with a trade greets the hero (Settlement): their side quest's offer or its
## hand-in, true when they said that (instead of their greeting). `trade`: merchant, wizard,
## tanner, leatherworker, blacksmith.
static func greet(st: Settlement, p: Player, trade: String, who: String) -> bool:
	var z := st.get_parent() as Zone
	var key := zone_key(z)
	match trade:
		"wizard":
			# The cursed idol (destroyed) and the scarab amulet (bought), from any zone.
			for kind in ["cursed_idol", "scarab_amulet"]:
				if bag_index(p, kind) < 0:
					continue
				var q := p.quests.find_quest("idol" if kind == "cursed_idol" else "wrappings")
				if q.is_empty():
					q = {"find": "idol" if kind == "cursed_idol" else "wrappings", "zone": key, "title": "The cursed idol" if kind == "cursed_idol" else "The scarab amulet",
						"level": level_of(z), "big": true}
					p.quests.active.append(q)
				var line: String = (IDOL_SAYS if kind == "cursed_idol" else SCARAB_SAYS).pick_random()
				pay(p, q, z, who, line, "rare" if kind == "cursed_idol" else "", kind)
				return true
			# The sandworm's tooth: brought (from any desert), or asked for.
			for wq in p.quests.active:
				if String(wq.get("find", "")) == "worm" and int(wq.have) >= int(wq.need):
					pay(p, wq, z, who, (TOOTH_THANKS as Array).pick_random(), "epic", "worm_tooth")
					return true
			var q := p.quests.find_quest("worm", key)
			if not q.is_empty():
				p.npc_say(who, "The bones, out in the deep sand: that is where it feeds. When the sand begins to sink, run.")
				return true
			var worm: Sandworm = z.spawner.worm if z.spawner else null
			if worm and p.quests.find_state("worm", key) == "" and not p.stats.in_combat() and offered(z, p.quests, "worm"):
				q = p.quests.take_find("worm", z, worm.champion, worm.stats.level, {"big": true, "kind": "sandworm",
					"goal": [worm.ground.x, worm.ground.z], "tag": worm.quest_tag,
					"hint": "slay the sandworm at its hunting ground", "done_hint": "its tooth to %s the wizard" % who})
				p.npc_say(who, told(q, who, "You have seen the sand move, out in the dunes? They call it %s. A tooth of it is worth more to me than this whole town. Look for the bones, and keep off the open sand until you are ready." % worm.champion))
				started(p, q)
				return true
		"leatherworker", "tanner":
			if trade != pelt_buyer(st)[0]:
				return false
			var q := p.quests.find_quest("hides", key)
			if not q.is_empty():
				if int(q.have) >= int(q.need):
					pay(p, q, z, who, (PELT_THANKS as Array).pick_random() % String(q.pelts).to_lower(), "uncommon")
				else:
					p.npc_say(who, "Still short of %s: %d more, and mind you don't ruin them." % [String(q.pelts).to_lower(), int(q.need) - int(q.have)])
				return true
			if p.quests.find_state("hides", key) == "" and not p.stats.in_combat() and offered(z, p.quests, "hides"):
				var beast := beast_of(z)
				if beast == "":
					return false
				var pelts: String = BEASTS[beast][1]
				var need := 4 if EnemyData.get_kind(beast).tier == "elite" else 6
				q = p.quests.take_find("hides", z, "%s for %s" % [pelts, who], level_of(z) + 1,
					{"kind": beast, "need": need, "pelts": pelts, "pelt": String(BEASTS[beast][0]),
					"hint": "from the %s" % plural(beast).to_lower(),
					"done_hint": "to %s the %s" % [who, trade]})
				p.npc_say(who, told(q, who, "I'm short of %s. Bring me %d and I'll make it worth your while: they're no good to me torn to shreds, mind." % [pelts.to_lower(), need]))
				started(p, q)
				return true
		"blacksmith":
			var q := p.quests.find_quest("ore", key)
			if bag_index(p, "iron_ore") >= 0:
				# (Another zone's ore: that quest is done with it, it stayed open for good.)
				if q.is_empty() or int(q.have) < int(q.need):
					for o in p.quests.active:
						if String(o.get("find", "")) == "ore" and int(o.have) >= int(o.need):
							q = o
				if q.is_empty():
					q = {"find": "ore", "zone": key, "title": "The old mine", "level": level_of(z) + 1, "big": true}
					p.quests.active.append(q)
				pay(p, q, z, who, (ORE_THANKS as Array).pick_random(), "epic", "iron_ore")
				return true
			if not q.is_empty():
				if int(q.have) >= int(q.need):         # (its sack went to another smith, before that was put right: another one)
					q.have = 0
					q.erase("carry")
					p.quests_changed.emit()
				p.npc_say(who, "The mine, friend. No ore, no work.")
				return true
			var mine: Mine = z.spawner.side.get("mine") if z.spawner else null
			if mine and p.quests.find_state("ore", key) == "" and not p.stats.in_combat() and offered(z, p.quests, "ore"):
				q = p.quests.take_find("ore", z, "The old mine", level_of(z) + 1, {"big": true,
					"goal": [mine.global_position.x, mine.global_position.z], "tag": "ore@" + key, "count_tag": false,
					"hint": "a sack of ore from the old mine", "done_hint": "to %s the blacksmith" % who})
				p.npc_say(who, told(q, who, "No ore's come down from the old mine in weeks: %s moved in, with a foreman meaner than the lot of them. Run them off and bring me a sack of ore, and I'll forge you something worth having." % plural(raider_kind(z)).to_lower()))
				started(p, q)
				return true
		"merchant":
			var q := p.quests.find_quest("caravan", key)
			if not q.is_empty():
				if int(q.have) >= int(q.need):
					pay(p, q, z, who, (CARAVAN_THANKS as Array).pick_random(), "rare")
				else:
					p.npc_say(who, "Any sign of my crates? %d of them, on the road." % (int(q.need) - int(q.have)))
				return true
			var wreck: Wreck = z.spawner.side.get("wreck") if z.spawner else null
			if wreck and p.quests.find_state("caravan", key) == "" and not p.stats.in_combat() and offered(z, p.quests, "caravan"):
				q = p.quests.take_find("caravan", z, "The lost caravan", level_of(z) + 1, {"big": true, "need": Wreck.CRATES,
					"goal": [wreck.global_position.x, wreck.global_position.z], "tag": "caravan@" + key, "count_tag": false,
					"hint": "its crates, on the road", "done_hint": "to %s the merchant" % who})
				p.npc_say(who, told(q, who, "My caravan never came in. If you find it on the road, bring back what you can: %d crates, and there's coin in it for you." % Wreck.CRATES))
				started(p, q)
				return true
	return false


## The beast of zone z whose pelts are wanted, "" if it has none.
static func beast_of(z: Zone) -> String:
	for k in z.info.enemies:
		if BEASTS.has(k):
			return String(k)
	return ""


## Whether zone z's townsfolk offer the hero quest `t` now (one of the town's plan: Quests.town_plan).
static func offered(z: Zone, quests: Quests, t: String) -> bool:
	return t in quests.town_plan(z).given


## Which quests zone z's townsfolk have still to give, on offer now or later (of Quests.GIVEN).
static func offers(z: Zone, quests: Quests) -> Array:
	if z.settlement == null:
		return []
	var key := zone_key(z)
	var side: Dictionary = z.spawner.side if z.spawner else {}
	var there := {"hides": Stories.has_side(z, "hides") and beast_of(z) != "" and String(pelt_buyer(z.settlement)[1]) != "",
		"ore": side.get("mine") != null and z.settlement.crafters.any(func(c): return c.trade == "blacksmith"),
		"caravan": side.get("wreck") != null, "kidnap": side.get("kidnap") != null, "pirates": side.get("pirates") != null,
		"worm": z.spawner != null and z.spawner.worm != null and z.spawner.worm.ground != Vector3.INF and not z.spawner.worm.stats.dead}
	return Quests.GIVEN.filter(func(t): return there[t] and quests.find_state(t, key) == "" and quests.find_quest(t, key).is_empty())


## The mark over the townsperson with trade `who` (greet's trades, "mother", "wife"): "?" a quest
## to hand in to them, "!" one they offer now, "".
static func mark_of(st: Settlement, p: Player, who: String) -> String:
	var z := st.get_parent() as Zone
	var key := zone_key(z)
	var gives := ""                    # the quest that is theirs to give (Quests.GIVEN)
	match who:
		"wizard":
			if not p.quests.book_quests().is_empty() or bag_index(p, "cursed_idol") >= 0 or bag_index(p, "scarab_amulet") >= 0 \
					or p.quests.active.any(func(q): return String(q.get("find", "")) == "worm" and int(q.have) >= int(q.need)):
				return "?"
			gives = "worm"
		"wife":
			return "?" if not p.quests.find_quest("soldier", key).is_empty() and bag_index(p, "soldier_sword") >= 0 else ""
		"merchant":
			if p.lamp_at() >= 0 or p.figure_at(key) >= 0:
				return "?"
			gives = "caravan"
		"blacksmith":
			if bag_index(p, "iron_ore") >= 0:
				return "?"
			gives = "ore"
		"leatherworker", "tanner":
			if who != pelt_buyer(st)[0]:
				return ""
			gives = "hides"
		"mother":
			gives = "kidnap"
		"fisherman":
			gives = "pirates"
	if gives == "":
		return ""
	var q := p.quests.find_quest(gives, key)
	if not q.is_empty():
		if gives == "kidnap":
			return "?" if String(q.get("stage", "")) != "" else ""      # (her child on the way home, or there)
		return "?" if gives != "ore" and int(q.have) >= int(q.need) else ""      # (the ore: the sack itself, above)
	return "!" if offered(z, p.quests, gives) else ""


## The marks over the town's people and its notice board brought up to date (Settlement, now and then).
static func town_marks(st: Settlement, p: Player) -> void:
	for n in st.get_children() if st.index == 0 else []:
		var v := n as Villager
		if v == null:
			continue
		var who := {"Mother": "mother", "SoldiersWife": "wife", "Fisherman": "fisherman"}.get(String(v.name), v.outfit) as String
		if who in ["merchant", "wizard", "tanner", "leatherworker", "blacksmith", "mother", "wife", "fisherman"]:
			v.mark(mark_of(st, p, who))
	if st.board_name:
		QuestMark.put(st.board_name, p.quests.board_mark(st.get_parent() as Zone), 0.0, st.board_name_h)


## Who in the town wants the pelts, [trade, name]: the leatherworker (the tanner in a town without one).
static func pelt_buyer(st: Settlement) -> Array:
	for c: Dictionary in st.crafters:
		if c.trade == "leatherworker":
			return [c.trade, String(c.name)]
	return ["tanner", st.tanner_name]


const BEASTS := {
	"wolf": ["Wolf Pelt", "Wolf Pelts"], "bear": ["Bear Pelt", "Bear Pelts"], "boar": ["Boar Hide", "Boar Hides"],
	"snow_wolf": ["Snow Wolf Pelt", "Snow Wolf Pelts"], "dire_wolf": ["Dire Wolf Pelt", "Dire Wolf Pelts"],
	"sand_snake": ["Snakeskin", "Snakeskins"], "scorpion": ["Scorpion Carapace", "Scorpion Carapaces"],
	"cobra": ["Cobra Skin", "Cobra Skins"], "crab": ["Crab Shell", "Crab Shells"], "scarab": ["Scarab Shell", "Scarab Shells"],
	"ice_troll": ["Troll Hide", "Troll Hides"], "ghoul": ["Ghoul Hide", "Ghoul Hides"],
}
const PELT_THANKS := ["Fine %s, hardly a scratch on them. Here, you've earned this.", "The %s! Now I can get back to work. Take this, with my thanks.",
	"That's the %s I needed. A fair price, and a little more."]
const ORE_THANKS := ["Good iron, this. Give me a moment... There. Finest I've made in years, and it's yours.",
	"The mine's free, the forge is hot. Take this: forged it for someone like you.",
	"Ore at last! Here, I had this on the anvil for whoever brought it back."]
const CARAVAN_THANKS := ["My crates! Every last one. Here, you've more than earned this.", "Not a seal broken. You're an honest one. Take this, with my thanks.",
	"That's my stock back on the shelves. Here's your share, friend."]
const IDOL_SAYS := ["Put it down! Slowly... There. Whatever lived in it is gone now. Take this, and go and rest.",
	"You carried that all the way here? Brave or mad. It's done now: it won't trouble anyone again.",
	"Gods, I can feel it from here. Give it to me... It's broken. Here, for your trouble."]
const SCARAB_SAYS := ["A servant's scarab, from the pyramids! I'll pay well for this, very well.",
	"Do you know what this is? No? Good. I'll give you a fair price, and ask no questions.",
	"The old kings' scarab... yes, I'll take it, and gladly. Here."]


const TOOTH_THANKS := ["Gods above, look at the size of it. You really did it. Take this: I had it put by for a day like today.",
	"A tooth, whole, and you with all your limbs. I would not have wagered on either. Here, you've earned it.",
	"Do you hear that? Nothing. No rumbling in the night. The town owes you, and so do I."]


## Zone z's sandworm fell to the hero (Enemy.on_slain): a tooth of it, for a wizard who asked for one, or
## to be sold to one.
static func worm_slain(z: Zone) -> void:
	var p := World.player
	var key := zone_key(z)
	var q := p.quests.find_quest("worm", key)
	if q.is_empty() and p.quests.find_state("worm", key) != "":
		return
	var worm := z.spawner.worm
	var got := give_item(p, item("Sandworm's Tooth", "worm_tooth", worm.stats.level,
		"As long as a forearm, and still sharp. A wizard of the deserts would give a great deal for it."))
	if not q.is_empty():
		q["carry"] = true                # (counted by its tag: on_kill; the tooth goes along anywhere)
		q.erase("goal")
	elif got:
		q = p.quests.take_find("worm", z, worm.champion, worm.stats.level, {"carry": true, "big": true, "have": 1, "kind": "sandworm",
			"done_hint": "its tooth to a wizard"})
		p.say(told(q, "You", "A tooth as long as my arm. A wizard would pay well for this."), 5.0)
		started(p, q)


## The townsfolk the side quests bring into the town (Settlement, every frame): the soldier's
## wife (once his sword is on its way) and the kidnapped child's mother.
static func town_process(st: Settlement, p: Player) -> void:
	var z := st.get_parent() as Zone
	var key := zone_key(z)
	# The soldier's wife: there while his sword is on its way to her.
	var sq := p.quests.find_quest("soldier", key)
	var wife := st.get_node_or_null("SoldiersWife") as Villager
	if not sq.is_empty() and wife == null:
		wife = town_npc(st, "SoldiersWife", String(sq.wife), "Soldier's wife", Vector3(9.5, 0, -2.5), "female", hash([key, "wife"]))
	if wife and not sq.is_empty() and bag_index(p, "soldier_sword") >= 0 and wife.global_position.distance_to(p.global_position) < TALK:
		pay(p, sq, z, String(sq.wife), (WIFE_SAYS as Array).pick_random() % String(sq.soldier), "rare", "soldier_sword")
	# The pelts: a quest from when the tanner asked for them is the leatherworker's now.
	var hq := p.quests.find_quest("hides", key)
	if not hq.is_empty():
		var buyer := pelt_buyer(st)
		var hint := "to %s the %s" % [buyer[1], buyer[0]]
		if String(hq.done_hint) != hint:
			hq.done_hint = hint
			hq.title = "%s for %s" % [hq.pelts, buyer[1]]
			p.quests_changed.emit()
	# The fisherman: there until the pirates are dealt with.
	var ship: PirateShip = z.spawner.side.get("pirates") if z.spawner else null
	if ship:
		ship.town_process(st, p)
	# The mother: there until her child is home.
	var kc: KidnapCamp = z.spawner.side.get("kidnap") if z.spawner else null
	if kc == null:
		return
	var state := p.quests.find_state("kidnap", key)
	var mother := st.get_node_or_null("Mother") as Villager
	if mother == null and (state != "done" or kc.child):
		mother = town_npc(st, "Mother", kc.mother_name, "", Vector3(-5.0, 0, 5.5), "female", hash([key, "mother"]))
	if mother == null:
		return
	var kq := p.quests.find_quest("kidnap", key)
	var near := mother.global_position.distance_to(p.global_position) < TALK
	if kq.is_empty() and state == "" and near and not kc.asked and not p.stats.in_combat():
		if offered(z, p.quests, "kidnap"):
			kc.ask(p, mother)
	elif not near and kq.is_empty():
		kc.asked = false


## A townsperson for a side quest, standing at `at` (zone-local) on the plaza.
static func town_npc(st: Settlement, id: String, title: String, role: String, at: Vector3, body: String, seed: int, dressed := {}) -> Villager:
	var z := st.get_parent() as Zone
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var v := Villager.new()
	v.name = id
	v.title = title
	v.role = role
	var look := Villager.townsfolk_look(rng)
	look.mh = body
	v.look = look if dressed.is_empty() else dressed
	v.setup("villager", at, st.ground, false, seed)
	v.robed = z.type in Villager.ROBED_LANDS
	st.add_child(v)
	return v


const WIFE_SAYS := ["His sword... %s's sword. I knew it, I knew when he didn't come home. Thank you for bringing it to me. Take this: he'd want you to have it.",
	"No... %s. Oh, no. Thank you for coming all this way to tell me. Please, take this. I can't look at it.",
	"%s's. He promised he'd come back. At least I know now. Thank you, stranger."]


# --- kills ------------------------------------------------------------------------------

## An enemy fell to the hero (Player.on_kill): a side quest's own (by its tag), the leatherworker's
## pelts, a servant's last breath.
static func on_kill(p: Player, e: Enemy) -> void:
	if e.on_slain.is_valid():
		e.on_slain.call()
	for q in p.quests.active:
		if not q.has("find") or int(q.have) >= int(q.need):
			continue
		if e.quest_tag != "" and String(q.get("tag", "")) == e.quest_tag and q.get("count_tag", true):
			q.have = int(q.have) + 1
			progress(p, q)
		elif String(q.find) == "story" and String(q.get("do", "")) == "kill" and String(q.kind) == e.kind and e.controller == null:
			q.have = int(q.have) + 1                        # (the story's hunts: StoryWorks)
			if int(q.have) >= int(q.need) and World.zones:
				var z := World.zones.zone_at(p.global_position)
				if z and z.tale and is_instance_valid(z.tale.giver):
					q.goal = [z.tale.giver.global_position.x, z.tale.giver.global_position.z]
			progress(p, q)
		elif String(q.find) == "hides" and String(q.kind) == e.kind and randf() < 0.6:
			q.have = int(q.have) + 1
			p.looted.emit("%s (%d/%d)" % [String(q.pelt), int(q.have), int(q.need)], Items.QUEST_COLOR, 0)
			progress(p, q)


## The cursed idol's drain (Player, every frame): while it is in the bags, every CURSE_EVERY s
## a little of the hero's health (never below CURSE_FLOOR of it).
const CURSE_EVERY := 4.0
const CURSE_TAKE := 0.02
const CURSE_FLOOR := 0.3
static var _curse_at := 0.0


static func tick(p: Player) -> void:
	var t := Combatant.now()
	if t < _curse_at:
		return
	_curse_at = t + CURSE_EVERY
	if p.stats.dead or p.stats.warded() or bag_index(p, "cursed_idol") < 0:
		return
	var take := roundi(p.stats.max_hp * CURSE_TAKE)
	if p.stats.hp - take < p.stats.max_hp * CURSE_FLOOR:
		return
	p.stats.hp -= take
	World.float_text(p.global_position + Vector3(0, 2.2, 0), "-%d" % take, Color(0.55, 0.85, 0.3), 30, p)


# --- the pieces in the world ------------------------------------------------------------

## 1. The message in a bottle: a green bottle with a scroll in it, lying on the shore. Picked
## up, the quest is on and the treasure's place shows on the minimap (Treasure).
class Bottle extends Node3D:
	var zone: Zone
	var dig := Vector3.ZERO           ## zone-local

	func setup(p_zone: Zone, p_dig: Vector3) -> void:
		zone = p_zone
		dig = p_dig
		name = "Bottle"
		var glass := SideQuests.mat(Color(0.3, 0.62, 0.38, 0.65), 0.08)
		var root := Node3D.new()
		root.rotation = Vector3(0, 0, PI / 2)            # (on its side)
		root.position.y = 0.05
		add_child(root)
		SideQuests.part(root, SideQuests.cyl(0.05, 0.05, 0.2), glass, Vector3.ZERO)
		SideQuests.part(root, SideQuests.cyl(0.018, 0.04, 0.06), glass, Vector3(0, 0.13, 0))
		SideQuests.part(root, SideQuests.cyl(0.018, 0.018, 0.05), glass, Vector3(0, 0.18, 0))
		SideQuests.part(root, SideQuests.cyl(0.02, 0.017, 0.03), SideQuests.mat(Color(0.5, 0.34, 0.18)), Vector3(0, 0.215, 0))
		SideQuests.part(root, SideQuests.cyl(0.028, 0.028, 0.15), SideQuests.mat(Color(0.88, 0.82, 0.66)), Vector3(0, -0.01, 0))
		var g := SideQuests.Glint.new(0.35, Color(0.75, 1.0, 0.85))
		g.position.y = 0.12
		add_child(g)

	func _process(_dt: float) -> void:
		var p := World.player
		if p == null or zone == null:
			return
		var key := SideQuests.zone_key(zone)
		if p.quests.find_state("bottle", key) != "" or not p.quests.find_quest("bottle", key).is_empty():
			visible = false
			return
		visible = true
		if p.stats.dead or SideQuests.hero_dist(self) > SideQuests.REACH:
			return
		var w := zone.to_global(dig)
		var q := p.quests.take_find("bottle", zone, "A message in a bottle", SideQuests.level_at(zone, self),
			{"goal": [w.x, w.z], "hint": "dig where the map shows"})
		p.looted.emit("Message in a Bottle", Items.QUEST_COLOR, 0)
		p.say(SideQuests.told(q, "You", "A map, with a cross on it. Something's buried out there."), 5.0)
		SideQuests.started(p, q)


## The treasure's place: a little cairn of stones. The bottle's quest on, coming close digs the
## chest up (a rich one, opened as any chest); dug, it stays there (Quests.finds "dug").
class Treasure extends Node3D:
	var zone: Zone
	var chest: Chest
	var _dug := false

	func setup(p_zone: Zone) -> void:
		zone = p_zone
		name = "Treasure"
		var stone := SideQuests.mat(Color(0.5, 0.48, 0.45))
		for k in 4:
			var a := TAU * k / 4.0
			SideQuests.part(self, SideQuests.ball(0.15 - 0.015 * k), stone, Vector3(cos(a) * 0.17, 0.08, sin(a) * 0.17))
		SideQuests.part(self, SideQuests.ball(0.12), stone, Vector3(0, 0.22, 0))

	func _chest(rise: bool) -> void:
		_dug = true
		chest = Chest.new()
		chest.setup("%s:bottle" % SideQuests.zone_key(zone), SideQuests.level_at(zone, self) + 1, zone.terrain)
		chest.rich = true
		chest.position = position + Vector3(1.4, 0, 0)
		chest.position.y = zone.terrain.height_at(chest.position.x, chest.position.z)
		get_parent().add_child.call_deferred(chest)
		zone.chests.append(chest)
		if rise:
			var y := chest.position.y
			chest.position.y = y - 1.0
			var tw := chest.create_tween()
			tw.tween_property(chest, "position:y", y, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			SpellFx.puff(zone.to_global(chest.position) + Vector3(0, 0.6, 0), Color(0.6, 0.5, 0.35))

	func _process(_dt: float) -> void:
		var p := World.player
		if p == null or _dug or p.stats.dead:
			return
		var key := SideQuests.zone_key(zone)
		if p.quests.find_state("bottle", key) in ["dug", "done"]:
			_chest(false)                  # (dug up before; here, not in _ready: the first zone is built before the save is applied)
			return
		var q := p.quests.find_quest("bottle", key)
		if q.is_empty():
			return
		q.goal = [global_position.x, global_position.z]      # (taken when it still lay elsewhere)
		if SideQuests.hero_dist(self) > 3.5:
			return
		_chest(true)
		p.quests.set_find("bottle", key, "dug")
		q.have = 1
		p.say("Here it is!", 3.0)
		SideQuests.pay(p, q, zone, "", "", "")


## 2. The dying soldier by the road, in mail, on his back in his blood. Coming close, he asks
## the hero to take his sword to his wife in the town, and dies.
class Soldier extends Node3D:
	var zone: Zone
	var soldier_name := ""
	var wife_name := ""
	var _model: Humanoid
	var _bubble: SpeechBubble
	var _lie: Node3D               ## he and his blood, laid along the slope
	var _blood: MeshInstance3D
	var _lies_in := 3.0            ## s till he has fallen (one of a few ways) and is laid down

	const NAMES := ["Aldric", "Bram", "Cedric", "Dunstan", "Edmund", "Godfrey", "Harold", "Ivo", "Lothar", "Osric", "Roland", "Wystan"]
	const WIVES := ["Agnes", "Beatrix", "Cecily", "Edith", "Elinor", "Gwen", "Hilda", "Isolde", "Mabel", "Rosamund", "Matilda", "Sybil"]

	func setup(p_zone: Zone, rng: RandomNumberGenerator) -> void:
		zone = p_zone
		name = "Soldier"
		var men := FolkNames.of(FolkNames.MEN, zone.type, NAMES)
		var wives := FolkNames.of(FolkNames.WOMEN, zone.type, WIVES)
		soldier_name = zone.free_name(men, rng.randi() % men.size())
		wife_name = zone.free_name(wives, rng.randi() % wives.size(), true)

	func _ready() -> void:
		_lie = Node3D.new()
		add_child(_lie)
		_model = Humanoid.new()
		_lie.add_child(_model)
		_model.build({"mh": "male", "dress": {"gear/mail_chest": Color(0.55, 0.56, 0.58), "trousers": Color(0.3, 0.24, 0.18),
			"gear/belt": Color(0.2, 0.13, 0.08), "gear/leather_feet": Color(0.25, 0.16, 0.1), "hair": Color(0.3, 0.2, 0.1),
			"beard_short": Color(0.3, 0.2, 0.1)}})
		_model.anim.set_move("death")
		_model.position.y = -0.16              # (the fall ends that far over the ground)
		_blood = SideQuests.part(_lie, SideQuests.cyl(0.55, 0.55, 0.01, 20), SideQuests.mat(Color(0.2, 0.01, 0.01), 0.7), Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1.0, 1.0, 1.4))
		(_blood.material_override as StandardMaterial3D).metallic_specular = 0.1      # (the sky in it made it purple in the shade)
		_blood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func say(text: String) -> void:
		if _bubble == null:
			_bubble = SpeechBubble.new()
			_bubble.speaker = self
			_bubble.height = 0.9
			add_child(_bubble)
		_bubble.show_text(text)
		if World.player:
			World.player.heard.emit(soldier_name, text)
		if OS.get_cmdline_user_args().has("--print-speech"):
			print("SAY %s: %s" % [soldier_name, text])      # test

	func _process(dt: float) -> void:
		var p := World.player
		if _lies_in > 0.0 and p and World.dungeon == null:
			_lies_in -= dt
			if _lies_in <= 0.0:
				var hips := _lie.to_local(_model.bone_global("Hips"))
				var mid := Vector3(hips.x, 0, hips.z) if hips.is_finite() else Vector3.ZERO
				_blood.position = mid + Vector3(0, 0.02, 0)
				World.lay(_lie, 0.8, mid)
		if p == null or zone == null or p.stats.dead:
			return
		var key := SideQuests.zone_key(zone)
		if p.quests.find_state("soldier", key) != "" or not p.quests.find_quest("soldier", key).is_empty():
			QuestMark.put(self, "", 0.9)
			return
		QuestMark.put(self, "!", 0.9, 0.0, _bubble)
		if SideQuests.hero_dist(self) > SideQuests.TALK or p.stats.in_combat():
			return
		if p.bag.size() >= Items.BAG_SIZE:
			if not _full_said:
				_full_said = true
				say("Make room... for my sword...")
			return
		var it := SideQuests.item("Soldier's Sword", "soldier_sword", SideQuests.level_at(zone, self),
			"%s's sword, notched and bloodied. His wife %s waits for him in %s." % [soldier_name, wife_name, zone.town_name])
		SideQuests.give_item(p, it)
		var town := zone.settlement.global_position
		var q := p.quests.take_find("soldier", zone, "The soldier's sword", SideQuests.level_at(zone, self),
			{"carry": true, "soldier": soldier_name, "wife": wife_name, "goal": [town.x, town.z], "goal_done": true,
			"have": 1, "done_hint": "to %s in %s" % [wife_name, zone.town_name]})
		p.quests.set_find("soldier", key, "told")
		say(SideQuests.told(q, soldier_name, "Traveller... I won't see %s again. Take my sword to my wife, %s. Tell her... tell her I tried." % [zone.town_name, wife_name]))
		SideQuests.started(p, q)

	var _full_said := false


## 3. The cursed idol in a ruin: a squat stone figure with green eyes on a plinth. Picked up,
## the ruin's dead rise round it; in the bags it drains the hero (SideQuests.tick) until a
## wizard destroys it.
class Idol extends Node3D:
	var zone: Zone
	var _shown := true

	func _ready() -> void:
		name = "Idol"
		var stone := SideQuests.mat(Color(0.2, 0.24, 0.2), 0.7)
		SideQuests.part(self, SideQuests.box(Vector3(0.45, 0.5, 0.45)), SideQuests.mat(Color(0.45, 0.43, 0.4)), Vector3(0, 0.25, 0))
		SideQuests.part(self, SideQuests.cyl(0.07, 0.11, 0.22), stone, Vector3(0, 0.61, 0))
		SideQuests.part(self, SideQuests.ball(0.08), stone, Vector3(0, 0.78, 0))
		var eye := SideQuests.mat(Color(0.5, 1.0, 0.3), 0.5, 0.0, 3.0)
		for s in [-1.0, 1.0]:
			SideQuests.part(self, SideQuests.ball(0.014), eye, Vector3(0.028 * s, 0.795, -0.07))
		var l := OmniLight3D.new()
		l.light_color = Color(0.5, 1.0, 0.35)
		l.light_energy = 0.7
		l.omni_range = 3.5
		l.position = Vector3(0, 0.9, -0.3)
		add_child(l)

	func _process(_dt: float) -> void:
		var p := World.player
		if p == null or zone == null:
			return
		var key := SideQuests.zone_key(zone)
		var gone := p.quests.find_state("idol", key) != "" or SideQuests.bag_index(p, "cursed_idol") >= 0
		for c in get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).position.y > 0.5 or c is OmniLight3D:
				(c as Node3D).visible = not gone
		if gone or p.stats.dead or SideQuests.hero_dist(self) > SideQuests.REACH:
			return
		var it := SideQuests.item("Cursed Idol", "cursed_idol", SideQuests.level_at(zone, self),
			"A squat stone idol with green eyes. It is cold, and it drinks your strength. A wizard would know how to break it.")
		if not SideQuests.give_item(p, it):
			return
		p.quests.set_find("idol", key, "taken")
		var q := p.quests.take_find("idol", zone, "The cursed idol", SideQuests.level_at(zone, self) + 1,
			{"carry": true, "big": true, "have": 1, "done_hint": "to a wizard, before it drains you"})
		p.say(SideQuests.told(q, "You", "It's cold... and it's taking something from me. I need a wizard."), 5.0)
		SideQuests.started(p, q)
		# The ruin's dead rise round it.
		for k in 4:
			var a := TAU * k / 4.0 + 0.4
			var at := global_position + Vector3(cos(a), 0, sin(a)) * 5.5
			var e := SideQuests.spawn(zone, "skeleton", SideQuests.level_at(zone, self), at, "idol@" + key)
			e.rise_from_ground()
			e.engage(false)
		SpellFx.puff(global_position + Vector3(0, 0.8, 0), Color(0.5, 1.0, 0.35))


## 5. The mummy's wrappings on an altar by the pyramids. Taken, his servant rises out of the
## sand and attacks; slain, he leaves a scarab amulet a wizard buys.
class Altar extends Node3D:
	var zone: Zone
	var servant: Enemy
	var _cloth: Node3D

	func _ready() -> void:
		name = "Altar"
		var sand := SideQuests.mat(Color(0.78, 0.68, 0.5))
		SideQuests.part(self, SideQuests.box(Vector3(1.7, 0.85, 0.9)), sand, Vector3(0, 0.425, 0))
		SideQuests.part(self, SideQuests.box(Vector3(1.9, 0.1, 1.05)), sand, Vector3(0, 0.9, 0))
		for s in [-1.0, 1.0]:
			SideQuests.part(self, SideQuests.cyl(0.08, 0.1, 1.2, 8), sand, Vector3(1.4 * s, 0.6, 0))
			SideQuests.part(self, SideQuests.ball(0.12), SideQuests.mat(Color(0.95, 0.6, 0.2), 0.6, 0.0, 1.5), Vector3(1.4 * s, 1.28, 0))
		_cloth = Node3D.new()
		add_child(_cloth)
		var linen := SideQuests.mat(Color(0.86, 0.82, 0.7), 0.95)
		for k in 3:
			SideQuests.part(_cloth, SideQuests.cyl(0.07, 0.07, 0.75, 10), linen, Vector3(-0.25 + 0.2 * k, 1.02, 0.05 * k), Vector3(0, 0.2 * k, PI / 2))

	func _process(_dt: float) -> void:
		var p := World.player
		if p == null or zone == null:
			return
		var key := SideQuests.zone_key(zone)
		var state := p.quests.find_state("wrappings", key)
		_cloth.visible = state == "" and servant == null
		if servant and not is_instance_valid(servant):
			servant = null
		if state != "" or servant or p.stats.dead or SideQuests.hero_dist(self) > SideQuests.REACH + 0.6:
			return
		# Taken: the servant out of the sand.
		var at := global_position + global_basis * Vector3(0, 0, 3.0)
		servant = SideQuests.spawn(zone, "mummy", SideQuests.level_at(zone, self) + 1, at, "", "Cursed Servant")
		servant.on_slain = _slain
		servant.rise_from_ground()
		servant.callout("Who disturbs the king's rest?", Color(0.9, 0.8, 0.5))
		servant.engage(false)
		p.say("Wrappings... and something under the sand is moving.", 4.0)
		SpellFx.puff(at + Vector3(0, 0.5, 0), Color(0.8, 0.7, 0.45))

	func _slain() -> void:
		var p := World.player
		var key := SideQuests.zone_key(zone)
		servant = null
		var it := SideQuests.item("Scarab Amulet", "scarab_amulet", SideQuests.level_at(zone, self) + 1,
			"A gold scarab on a cord, from the neck of a king's servant. A wizard would pay well for it.")
		if not SideQuests.give_item(p, it):
			return                       # (bags full: woken again on coming back)
		p.quests.set_find("wrappings", key, "slain")
		var q := p.quests.take_find("wrappings", zone, "The scarab amulet", SideQuests.level_at(zone, self) + 1,
			{"carry": true, "big": true, "have": 1, "done_hint": "sell it to a wizard"})
		p.say(SideQuests.told(q, "You", "A scarab of gold. A wizard would give a good deal for this."), 5.0)
		SideQuests.started(p, q)


## 7. The old mine: a timbered mouth in a rock outcrop at a mountain's foot, nailed shut with
## boards, rails running out of it to an ore cart, ore heaped beside them (tools/pipeline/mine.py).
## The blacksmith's quest on, raiders hold it, a foreman among them; with them gone the hero takes
## a sack of ore. Faces +Z, away from the mountain.
class Mine extends Node3D:
	var zone: Zone
	var crew: Array[Enemy] = []
	var _ore: Node3D

	const FOREMEN := ["Brakka", "Gorm", "Hask", "Varn", "Ulgar", "Krell", "Dorn", "Mogg"]
	const MODEL := "res://assets/props/mine.glb"
	const TRACK := 0.7               ## m of rails in the model's piece
	const RAILS := 9                 ## pieces of them

	## Its place in the zone: where a mountain rises steeply behind it (the border's range, a
	## ridge) from ground fairly level in front, clear of roads, water and `taken`; the best of
	## many, rather nearer the town. {pos, yaw} or {}. (Run on the zone's worker thread.)
	static func spot(terrain: Terrain, seed: int, taken: Array[Vector3]) -> Dictionary:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, "mine foot"])
		var a0 := rng.randf() * TAU
		var best := {}
		var best_score := 0.0
		for k in 120:
			var dir := Vector2.from_angle(a0 + TAU * k / 120.0)
			var d := 190.0
			while d < Terrain.HALF * 1.35:
				d += 4.0
				var p := dir * d
				if absf(p.x) > Terrain.HALF - 45.0 or absf(p.y) > Terrain.HALF - 45.0:
					break
				var h := terrain.height_at(p.x, p.y)
				var g := Vector2(terrain.height_at(p.x + 6.0, p.y) - terrain.height_at(p.x - 6.0, p.y),
					terrain.height_at(p.x, p.y + 6.0) - terrain.height_at(p.x, p.y - 6.0)) / 12.0
				if g.length() < 0.2:
					continue
				var up := g.normalized()
				var side := Vector2(-up.y, up.x)
				var b := p + up * 9.0
				var rise := terrain.height_at(b.x, b.y) - h
				if rise < 4.5:
					continue
				var rough := 0.0
				for o: Vector2 in [-up * 3.0, -up * 7.0, -up * 12.0, -up * 4.0 + side * 5.0, -up * 4.0 - side * 5.0]:
					rough = maxf(rough, absf(terrain.height_at(p.x + o.x, p.y + o.y) - h))
				if rough > 2.2:
					continue
				var score := minf(rise, 9.0) - rough * 1.5 - d * 0.006 + 6.0
				if score <= best_score or terrain.road_distance(p.x, p.y) < 22.0 or terrain.lake_distance(p.x, p.y) < 16.0 \
						or terrain.river_distance(p.x, p.y) < 14.0 or terrain.in_sea(p.x, p.y) or terrain.sea_distance(p.x, p.y) < 25.0 or terrain._in_volcano(p, 40.0) \
						or taken.any(func(t): return Vector2(t.x, t.z).distance_to(p) < 60.0):
					continue
				best_score = score
				best = {"pos": Vector3(p.x, h, p.y), "yaw": atan2(-up.x, -up.y)}
		return best

	## The ground before it levelled out to its floor, a little way into the slope too.
	static func level_yard(terrain: Terrain, at: Dictionary) -> void:
		var c := Vector2(at.pos.x, at.pos.z)
		var back := Basis(Vector3.UP, -float(at.yaw))
		var f := Basis(Vector3.UP, float(at.yaw)) * Vector3(0, 0, 3.0)
		var h0 := (float(at.pos.y) + terrain.height_at(c.x + f.x, c.y + f.z)) * 0.5
		var hs := terrain.heights
		terrain._each_sample(c - Vector2(22, 22), c + Vector2(22, 22), func(k: int, p: Vector2):
			var l := back * Vector3(p.x - c.x, 0, p.y - c.y)
			var w := (1.0 - smoothstep(6.0, 12.0, absf(l.x))) * smoothstep(-4.0, -2.0, l.z) * (1.0 - smoothstep(8.0, 17.0, l.z))
			hs[k] = lerpf(hs[k], h0, w))
		terrain.heights = hs
		at["pos"] = Vector3(c.x, h0, c.y)

	func _ready() -> void:
		name = "Mine"
		var model: Node3D = load(MODEL).instantiate()
		add_child(model)
		var parts := {}
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = 220.0
			parts[String(mi.name)] = mi
		var rock: MeshInstance3D = parts.rock
		var g: Dictionary = zone.info.ground
		var rm := ShaderMaterial.new()
		rm.shader = load("res://shaders/outcrop.gdshader")
		rm.set_shader_parameter("rock_tex", load(g.rock))
		rm.set_shader_parameter("top_tex", load(g.get("rock_top", g.rock)))
		rm.set_shader_parameter("tint", zone.info.get("rock_tint", Color.WHITE))
		rm.set_shader_parameter("moss", zone.info.get("rock_moss", Color(0, 0, 0, 0)))
		rm.set_shader_parameter("snow", minf(1.0, float(zone.info.get("snow", 0.0))))
		rock.material_override = rm
		rock.visibility_range_end = 700.0            # (part of the mountain: seen from afar)
		(parts.dark as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var body := StaticBody3D.new()
		add_child(body)
		var solid := func(shape: Shape3D, at: Vector3) -> void:
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.position = at
			body.add_child(cs)
		solid.call(rock.mesh.create_trimesh_shape(), Vector3.ZERO)
		var gate := BoxShape3D.new()
		gate.size = Vector3(3.6, 3.2, 1.6)
		solid.call(gate, Vector3(0, 1.4, 0.0))
		# The rails, piece by piece over the ground, the cart on them.
		var track: MeshInstance3D = parts.track
		for i in RAILS:
			var z0 := 0.6 + TRACK * i
			var y0 := _ground(0, z0)
			var y1 := _ground(0, z0 + TRACK)
			var t := track if i == 0 else track.duplicate() as MeshInstance3D
			if i > 0:
				model.add_child(t)
			t.position = Vector3(0, (y0 + y1) * 0.5, z0 + TRACK * 0.5)
			t.rotation.x = -atan2(y1 - y0, TRACK)
		var cart: MeshInstance3D = parts.cart
		cart.position = Vector3(0, _ground(0, 5.0), 5.0)
		cart.rotation.x = -atan2(_ground(0, 5.5) - _ground(0, 4.5), 1.0)
		var tub := BoxShape3D.new()
		tub.size = Vector3(1.2, 1.4, 1.7)
		solid.call(tub, cart.position + Vector3(0, 0.7, 0))
		_ore = parts.ore
		_ore.position = Vector3(3.0, _ground(3.0, 3.6), 3.6)

	## The ground at local (x, z), from its floor.
	func _ground(x: float, z: float) -> float:
		var w := position + Basis(Vector3.UP, rotation.y) * Vector3(x, 0, z)
		return zone.terrain.height_at(w.x, w.z) - position.y

	func _process(_dt: float) -> void:
		var p := World.player
		if p == null or zone == null:
			return
		var key := SideQuests.zone_key(zone)
		var q := p.quests.find_quest("ore", key)
		if q.is_empty() or int(q.have) >= int(q.need) or p.stats.dead:
			return
		if q.has("goal"):
			q.goal = [global_position.x, global_position.z]      # (taken when the mine still lay elsewhere)
		var d := SideQuests.hero_dist(self)
		if crew.is_empty() and d < SideQuests.RAIDERS_NEAR:
			_crew(key)
		var od := Vector2(_ore.global_position.x - p.global_position.x, _ore.global_position.z - p.global_position.z).length()
		if od > 2.2 or absf(_ore.global_position.y - p.global_position.y) > 3.0:
			return
		if crew.any(func(e): return is_instance_valid(e) and not e.stats.dead):
			if Combatant.now() > _told_at:
				_told_at = Combatant.now() + 6.0
				p.message.emit("Not while the foreman's crew stands guard.")
			return
		var it := SideQuests.item("Sack of Iron Ore", "iron_ore", SideQuests.level_at(zone, self),
			"Good iron ore from the old mine, for the blacksmith.")
		if not SideQuests.give_item(p, it):
			return
		q.have = 1
		q.carry = true
		q.erase("goal")
		SideQuests.progress(p, q)

	var _told_at := 0.0

	func _crew(key: String) -> void:
		var kind := SideQuests.raider_kind(zone)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([key, "foreman"])
		var foreman := "%s the Foreman" % FOREMEN[rng.randi() % FOREMEN.size()]
		for k in 3:
			var at := global_position + global_basis * ([Vector3(-3.2, 0, 5.5), Vector3(1.6, 0, 7.6), Vector3(4.6, 0, 5.8)][k] as Vector3)
			crew.append(SideQuests.spawn(zone, kind, SideQuests.level_at(zone, self) + (1 if k == 1 else 0), at, "ore@" + key, foreman if k == 1 else ""))


## 10. The waylaid caravan: the merchant's wagon slumped on its broken axle on the road, its load
## spilled (tools/pipeline/wagon.py), its crates strewn about, the raiders who did it still there
## once the merchant's quest is on. The hero takes the crates.
class Wreck extends Node3D:
	var zone: Zone
	var raiders: Array[Enemy] = []
	var crates: Array[Node3D] = []
	var _wagon: Node3D

	const CRATES := 4

	func _ready() -> void:
		name = "Wreck"
		var wood := SideQuests.mat(Color(0.42, 0.3, 0.18))
		_wagon = load("res://assets/props/wagon_wreck.glb").instantiate()
		for mi: MeshInstance3D in _wagon.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = 160.0
		add_child(_wagon)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var hull := BoxShape3D.new()
		hull.size = Vector3(2.9, 1.8, 1.6)
		cs.shape = hull
		cs.position = Vector3(-0.1, 0.9, 0)
		body.add_child(cs)
		_wagon.add_child(body)
		var path := "res://assets/props/crate.glb"
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([position.x, "crates"])
		for k in CRATES:
			var a := TAU * k / CRATES + rng.randf_range(-0.3, 0.3)
			var c := Node3D.new()
			c.position = Vector3(cos(a), 0, sin(a)) * rng.randf_range(3.6, 5.5)
			add_child(c)
			if ResourceLoader.exists(path):
				var n: Node3D = load(path).instantiate()
				c.add_child(n)
				var b := Placement._aabb(n)
				var s := 0.75 / maxf(b.size.x, 0.01)
				n.scale = Vector3.ONE * s
				n.position = Vector3(-b.get_center().x * s, -b.position.y * s, -b.get_center().z * s)
				n.rotation.y = rng.randf() * TAU
			else:
				SideQuests.part(c, SideQuests.box(Vector3(0.7, 0.6, 0.7)), wood, Vector3(0, 0.3, 0))
			crates.append(c)

	func _ready_ground() -> void:
		# The wagon laid on the road's slope.
		var o := _wagon.global_position
		var sx := World.height_at(o.x + 1.5, o.z) - World.height_at(o.x - 1.5, o.z)
		var sz := World.height_at(o.x, o.z + 1.5) - World.height_at(o.x, o.z - 1.5)
		var up := Vector3(-sx, 3.0, -sz).normalized()
		var b := global_transform.basis.orthonormalized()
		_wagon.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * b, Vector3(o.x, World.height_at(o.x, o.z), o.z))
		for c in crates:
			var g := global_transform * c.position
			c.global_position.y = World.height_at(g.x, g.z)
			World.lay(c, 0.4)

	var _grounded := false

	func _process(_dt: float) -> void:
		if not _grounded and is_inside_tree() and World.dungeon == null:
			_grounded = true
			_ready_ground()
		var p := World.player
		if p == null or zone == null:
			return
		var key := SideQuests.zone_key(zone)
		var q := p.quests.find_quest("caravan", key)
		var state := p.quests.find_state("caravan", key)
		# Which crates he has (numbers in the save come back as floats; a quest from before the
		# list was kept: the first ones). Any of them can be the next: they went in a fixed order
		# once, and at a crate whose turn it wasn't nothing happened.
		if not q.is_empty() and not q.has("crates"):
			q.crates = range(int(q.get("have", 0)))
		var taken: Array = (q.crates as Array).map(func(i): return int(i)) if not q.is_empty() else []
		for i in crates.size():
			crates[i].visible = not (i in taken) and state != "done"
		if q.is_empty() or int(q.have) >= int(q.need) or p.stats.dead:
			return
		if q.has("goal"):
			q.goal = [global_position.x, global_position.z]      # (taken when it still lay elsewhere)
		if raiders.is_empty() and SideQuests.hero_dist(self) < SideQuests.RAIDERS_NEAR:
			var kind := SideQuests.raider_kind(zone)
			for k in 3:
				var a := TAU * k / 3.0
				raiders.append(SideQuests.spawn(zone, kind, SideQuests.level_at(zone, self), global_position + Vector3(cos(a), 0, sin(a)) * 6.0, "caravan@" + key))
		for i in crates.size():
			var c := crates[i]
			if i in taken or Vector2(c.global_position.x - p.global_position.x, c.global_position.z - p.global_position.z).length() >= SideQuests.REACH:
				continue
			(q.crates as Array).append(i)
			q.have = (q.crates as Array).size()
			p.looted.emit("Merchant's Crate (%d/%d)" % [int(q.have), int(q.need)], Items.QUEST_COLOR, 0)
			Audio.sfx("stat_up", -8.0)
			if int(q.have) >= int(q.need):
				q.erase("goal")
			SideQuests.progress(p, q)
			return                             # (one at a time)


## 17. The kidnappers' camp (one of the zone's camps) and the child they took. Her mother asks
## in the town (town_process); with the camp's people slain, the child follows the hero home
## and runs to the mother there. A boy or a girl (Villager.child_look).
class KidnapCamp extends Node3D:
	var zone: Zone
	var group: Dictionary
	var child: Villager
	var asked := false
	var mother_name := ""
	var child_name := ""
	var _cry_at := 0.0
	var _waiting := false
	var _resumed := false            ## the open quest's camp marked (ask, _resume)
	var _pay_at := 0.0

	const MOTHERS := ["Alys", "Bertha", "Elsbeth", "Hedda", "Ida", "Juliana", "Margery", "Odile", "Petra", "Wynn"]
	const GIRLS := ["Lina", "Mira", "Tilda", "Ella", "Nell", "Rosa", "Greta", "Ada", "Lucy", "Lotte"]
	const BOYS := ["Pip", "Tom", "Emil", "Finn", "Jory", "Oskar", "Wim", "Bram", "Nico", "Ansel"]
	var boy := false

	func _ready() -> void:
		name = "KidnapCamp"
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([SideQuests.zone_key(zone), "kidnap names"])
		var mothers := FolkNames.of(FolkNames.WOMEN, zone.type, MOTHERS)
		var girls := FolkNames.of(FolkNames.GIRLS, zone.type, GIRLS)
		mother_name = zone.free_name(mothers, rng.randi() % mothers.size(), true)
		var girl := rng.randi() % girls.size()
		boy = rng.randf() < 0.5
		if boy:
			var boys := FolkNames.of(FolkNames.BOYS, zone.type, BOYS)
			child_name = zone.free_name(boys, rng.randi() % boys.size())
		else:
			child_name = zone.free_name(girls, girl, true)

	## An open quest taken up again (a save loaded, the hero back in the zone): the camp's people
	## marked again (they came back unmarked: the slain didn't count and the child stayed bound), no
	## more wanted than there are; the child and the place as the quest has them (from before there
	## were boys, or with the camp elsewhere then).
	func _resume(q: Dictionary, key: String) -> void:
		_resumed = true
		var was := String(q.title).trim_prefix("Ransom for ")
		if was != "":
			child_name = was
			boy = String(q.get("hint", "")).begins_with("free him")
		var alive := _alive()
		for e: Enemy in alive:
			e.quest_tag = "kidnap@" + key
		if String(q.get("stage", "")) == "":
			q.goal = [global_position.x, global_position.z]
			if int(q.have) < int(q.need):
				q.need = mini(int(q.need), int(q.have) + maxi(1, alive.size()))

	func _alive() -> Array:
		return (group.members as Array).filter(func(e): return is_instance_valid(e) and not (e as Enemy).stats.dead)

	## The mother asks the hero (town_process): the camp's people marked, counted.
	func ask(p: Player, mother: Villager) -> void:
		asked = true
		var key := SideQuests.zone_key(zone)
		var alive := _alive()
		for e: Enemy in alive:
			e.quest_tag = "kidnap@" + key
		_resumed = true
		var ransom := Items.money_text(SideQuests.level_at(zone, self) * 1200)
		var camp := global_position
		var q := p.quests.take_find("kidnap", zone, "Ransom for %s" % child_name, SideQuests.level_at(zone, self) + 1,
			{"big": true, "need": maxi(1, alive.size()), "have": 0 if not alive.is_empty() else 1, "tag": "kidnap@" + key,
			"goal": [camp.x, camp.z], "hint": "free %s from the %s camp" % ["him" if boy else "her", EnemyData.get_kind(String(group.kind)).name.to_lower()],
			"done_hint": "free %s and bring %s home" % [child_name, "him" if boy else "her"], "done_msg": "Free %s." % child_name, "goal_done": true})
		mother.say(SideQuests.told(q, mother.title, "Please, you have to help me! %s took my little %s to their camp. They want %s for %s, more than I'll see in my life. Bring %s back to me!"
			% [SideQuests.plural(String(group.kind)), child_name, ransom, "him" if boy else "her", "him" if boy else "her"]))
		SideQuests.started(p, q)

	func _process(dt: float) -> void:
		var p := World.player
		if p == null or zone == null or zone.settlement == null:
			return
		var key := SideQuests.zone_key(zone)
		var q := p.quests.find_quest("kidnap", key)
		if q.is_empty():
			if p.quests.find_state("kidnap", key) != "done":
				# Dropped (the hero left the zone): the child is back at the camp, not where it was left.
				_resumed = false
				if child:
					child.queue_free()
					child = null
			return
		if not _resumed:
			_resume(q, key)
		var stage := String(q.get("stage", ""))
		if stage == "home":
			# The thanks, a moment after they meet; again while his bags are full (or after a load).
			var mum := zone.settlement.get_node_or_null("Mother") as Villager
			if mum and Combatant.now() > _pay_at and not p.stats.dead and mum.global_position.distance_to(p.global_position) < 12.0:
				_pay_at = Combatant.now() + 6.0
				SideQuests.pay(p, q, zone, mother_name, "Thank you, thank you. I've nothing to match it, but take this. Please.", "rare")
			return
		if child == null and (SideQuests.hero_dist(self) < SideQuests.RAIDERS_NEAR or stage == "follow"):
			_make_child(p, stage)
		if child == null:
			return
		var d := child.global_position.distance_to(p.global_position)
		if stage == "":
			# Held at the camp: calling out as the hero comes; free once they are all slain.
			if int(q.have) < int(q.need) and _alive().is_empty():
				q.have = q.need                # (nobody left to hold the child, whoever slew them)
				SideQuests.progress(p, q)
			if int(q.have) < int(q.need):
				if d < 30.0 and Combatant.now() > _cry_at:
					_cry_at = Combatant.now() + 9.0
					child.say(["Help! Help me!", "Let me go!", "I want my mother!"].pick_random())
				return
			if d < SideQuests.TALK and not p.stats.dead:
				q.stage = "follow"
				q.goal = [zone.settlement.global_position.x, zone.settlement.global_position.z]
				q.done_hint = "bring %s home to %s" % [child_name, mother_name]
				child.say("You came for me! Take me home, please, take me home!")
				p.quests_changed.emit()
			return
		if stage == "follow":
			# At the hero's heels; home (by her mother) it's done.
			var mother := zone.settlement.get_node_or_null("Mother") as Villager
			if mother and child.global_position.distance_to(mother.global_position) < 9.0:
				q.stage = "home"
				child.stay = mother.position + Vector3(0.9, 0, 0.6)
				child.stay_speed = Villager.WALK * 3.0
				mother.say("%s! Oh, my %s! You're safe..." % [child_name, child_name])
				_pay_at = Combatant.now() + 3.0
				return
			if d > 45.0:
				if not _waiting:
					_waiting = true
					child.say("Wait! Don't leave me here!")
				child.stay = child.position
				return
			_waiting = false
			var behind := p.global_position - (p.global_position - child.global_position).normalized() * 2.0
			child.stay = zone.settlement.to_local(behind) if d > 2.6 else child.position
			child.stay_speed = clampf(d * 1.6, Villager.WALK, 6.5)

	func _make_child(p: Player, stage: String) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([SideQuests.zone_key(zone), "child"])
		var v := Villager.new()
		v.name = "Child"
		v.title = child_name
		v.tall = Villager.CHILD_TALL
		v.look = Villager.child_look(rng, "boy" if boy else "girl")
		var at := zone.settlement.to_local(global_position + Vector3(2.2, 0, 1.0))
		if stage == "follow":
			at = zone.settlement.to_local(p.global_position + Vector3(1.5, 0, 1.5))
		v.setup("child", at, zone.settlement.ground, false, rng.randi())
		v.robed = zone.type in Villager.ROBED_LANDS
		zone.settlement.add_child(v)
		v.stay = at
		child = v
