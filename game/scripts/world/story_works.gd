class_name StoryWorks
extends Node3D
## Plays a zone's main story (Stories.DATA; design/stories.md): its giver in the hub settlement,
## the places of its steps, what stands there, and what its end does to the zone. A child of the
## zone at its middle: positions are zone-local.
##
## The step the hero is on lies with him (Quests.story_of: id, step, done); it is asked for and
## handed in by walking up to the giver, its quest in Quests.active has "find": "story". Leaving the
## zone drops the open step (Main._on_entered_zone), the ones before it stay done. Everything here
## is made from that state at runtime (the start zone is built before the save is read), so a step
## dropped, or a game loaded in the middle of one, sets itself up again: no step can be stuck.
##
## STEP KINDS ("do"), all with at (how high in the zone's levels, 0 .. 1), title, ask, hint, thanks:
##   kill    kind, need: so many of the zone's own (they stand near `at`; added if it has too few)
##   defend  place "farm", foes, waves [n, n, ..]: raiders on a farm, wave by wave
##   find    who (role), foes, guards, found: someone held out in the wild, his guards first
##   (any step may have "set": what stands at its place, StoryMark.set_piece)
##   free    foes, captives, freed [lines]: cages at a camp, each opened by walking up to it
##   burn    foes, need, what ("stores" | "engines" | one of StoryMark.DONE), place ("camps" | "wild" | "hills" |
##           "graveyards"): each done by walking up to it once its guards are down
##   fetch   need, what (ITEMS), took: things lying about one place
##   scout   seen: a place to be looked at
##   talk    who (role), site (index in the story's sites), found: someone in another settlement
##   boss    place "dungeon": its king; "castle" | "village": the villain (lord: kind, name) before the
##           keep or the hall of the hostile site, whose gate stands open from then on
##   slay    foes: these, one each, place "road" | "wild"; took: what the hero says over them
## defend's place may be "gate": the hub's own; scout's "army": a camp of the villain's soldiers.

const TALK := 3.4                ## m: this close the giver speaks
const CALL := 15.0               ## m: this close they call a hero over who has not heard them yet
const NEXT_AFTER := 6.5          ## s after the thanks: the next step is told, if the hero still stands there
const NEAR := 90.0               ## m: a step's people and guards are there once the hero comes this near
const SEARCH := 60.0             ## m: this near a fetch step's place, the tracker says that the pieces lie on the ground
const LOSE := 260.0              ## m: and its guards go again beyond this
const APART := 200.0             ## m between the places of steps, where the zone has the room
const TICK := 0.2                ## s between looks

const GIVER_AT := Vector3(3.0, 0, -10.0)          ## on the hub's plaza, before the inn: the first one sees of it
const ITEM_RARITY := ["uncommon", "rare"]         ## the steps' rewards: the first, the others; the last one's is epic
const MONEY := 90                                 ## bronze x the step's level

var zone: Zone
var data := {}
var places: Array = []           ## per step: {pos, ...} (zone-local)
var giver: Villager
var names := {}                  ## the text's {words}
var _seed := 0

var _live := -1                  ## the step set up now (-1 none)
var _nodes: Array[Node] = []     ## what it has put there
var _npc: Villager
var _spawned := false            ## its enemies are out
var _at_tick := 0.0
var _say_next := 0.0             ## when the next step is told (0: not waiting)
var _called := false
var _cry_at := 0.0
var _full_at := 0.0
var _wave_at := 0.0
var _farm: Farm
var _ended := false              ## the ending is done to the zone (this visit)
var _talk_at := 0.0


# --- planning (with the zone, on its building thread) ---------------------------------------

func plan(p_zone: Zone, seed: int) -> void:
	zone = p_zone
	data = Stories.data(zone.story)
	_seed = hash([seed, "story"])
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	names = {"town": zone.town_name, "zone": zone.zone_name, "farm": "the farmers", "Farm": "The farmers", "giver": String(data.giver),
		"villain": String(zone.person.get("full", "")), "town2": zone.settlements[1].town_name if zone.settlements.size() > 1 else zone.town_name}
	var used: Array[Vector3] = []
	for s: Dictionary in data.steps:
		var at := _place(s, rng, used)
		places.append(at)
		if at.has("pos"):
			used.append(at.pos)
	for i in data.steps.size():
		if data.steps[i].has("who"):
			places[i]["name"] = _person_name(i)
	_make_giver()
	if OS.get_cmdline_user_args().has("--story-log"):
		for i in places.size():
			var s: Dictionary = data.steps[i]
			var q: Vector3 = places[i].get("pos", Vector3.INF)
			print("STORY %s %s step %d %s at %s level %d (wants %d), %.0f m from the hub%s" % [Quests.key_of(zone.cell), zone.story, i, s.do, (q + zone.position).snapped(Vector3.ONE),
				zone.level_at(q.x, q.z), Stories.step_level(s, zone.difficulty), Vector2(q.x - zone.terrain.hub().x, q.z - zone.terrain.hub().y).length(),
				"" if places[i].get("sure", true) else " UNSURE"])       # test


## Where step `s` is: {pos, and what stands there}. Never without one: the looser the later tries.
func _place(s: Dictionary, rng: RandomNumberGenerator, used: Array[Vector3]) -> Dictionary:
	var want := float(s.at)
	# How well a place suits: its level, and not on top of another step's.
	var cost := func(p: Vector3) -> float:
		var c := absf(zone.level_t(p.x, p.z) - want) * 4.0
		for u in used:
			c += maxf(0.0, 1.0 - Vector2(u.x - p.x, u.z - p.z).length() / APART) * 2.0
		return c
	match String(s.do):
		"kill":
			var gs := zone.spawner.groups.filter(func(g): return g.kind == s.kind)
			if gs.size() < 3:
				# (too few of them here: a few more, for the hunt)
				for k in 3:
					var p := _wild(want, rng, used, cost, 26.0)
					zone.spawner._spawn_group(String(s.kind), p, rng, zone.terrain)
				gs = zone.spawner.groups.filter(func(g): return g.kind == s.kind)
			if zone.difficulty == 1 and want <= 0.1:
				# (a new hero's first errand: the ones right outside the town, Spawner._beginners)
				var hub := zone.terrain.hub()
				return {"pos": _best(gs.map(func(g): return g.pos), func(p: Vector3): return Vector2(p.x, p.z).distance_to(hub))}
			return {"pos": _best(gs.map(func(g): return g.pos), cost)}
		"defend" when s.place == "gate":
			var gs := _hub_gates()
			if gs.is_empty():
				return {"pos": _wild(want, rng, used, cost), "sure": false}
			# (the one toward the villain's seat)
			var seat := zone.seats()[0] if not zone.seats().is_empty() else Vector2.ZERO
			var best_g: Array = gs[0]
			for g: Array in gs:
				if (g[1] as Vector3).dot(Vector3(seat.x, 0, seat.y) - g[0]) > (best_g[1] as Vector3).dot(Vector3(seat.x, 0, seat.y) - best_g[0]):
					best_g = g
			return {"pos": _down((best_g[0] as Vector3) + (best_g[1] as Vector3) * 15.0), "out": best_g[1]}
		"slay":
			return {"pos": _roadside(rng, used, cost) if s.place == "road" else _wild(want, rng, used, cost)}
		"defend" when s.place in ["road", "graveyard", "wild"]:
			if s.place == "graveyard" and not zone.graveyards.is_empty():
				return {"pos": _down(_best(zone.graveyards, cost)), "beside": 15.0}
			return {"pos": _roadside(rng, used, cost) if s.place == "road" else _wild(want, rng, used, cost)}
		"find" when s.place == "mine" and not zone.mine.is_empty():
			var mp: Vector3 = zone.mine.pos
			return {"pos": _down(mp + Basis(Vector3.UP, float(zone.mine.yaw)) * Vector3(2.5, 0, 9.0))}
		"defend":
			if zone.farms.is_empty():
				return {"pos": _wild(want, rng, used, cost), "sure": false}
			var p := _best(zone.farms.map(func(f): return f.pos), cost)
			for i in zone.farms.size():
				if zone.farms[i].pos == p:
					names["Farm"] = "The %ss" % Farm.family_of(zone.farms[i], zone.type)
					names["farm"] = "the %ss" % Farm.family_of(zone.farms[i], zone.type)
					return {"pos": p, "farm": i}
		"free", "burn":
			var n := int(s.need) if s.do == "burn" else 1
			if String(s.place) == "hills":
				# (where they are seen from far: high ground, over what lies round it)
				var flat := cost
				cost = func(p: Vector3) -> float:
					var low := 0.0
					for k in 6:
						var d := Vector2.from_angle(TAU * k / 6.0) * 46.0
						low += zone.terrain.height_at(clampf(p.x + d.x, -660.0, 660.0), clampf(p.z + d.y, -660.0, 660.0)) / 6.0
					return float(flat.call(p)) - clampf((p.y - low) / 6.0, -1.0, 2.0) * 1.5
			var out: Array[Vector3] = []
			var kinds: Array = s.foes if s.get("foes") is Array else [s.get("foes", "")]
			var camps: Array = zone.spawner.groups.filter(func(g): return g.get("camp", false) and String(s.place) in ["camp", "camps"] and g.kind in kinds).map(func(g): return g.pos)
			if s.place == "graveyards":
				camps = zone.graveyards.map(func(g): return _down(g + Vector3(0, 0, 17.0)))
			var near := func(p: Vector3) -> float:
				# (several: round the first one, each a walk from the others)
				var c: float = cost.call(p)
				if not out.is_empty():
					c += absf(Vector2(out[0].x - p.x, out[0].z - p.z).length() - 140.0) / 120.0
					for o in out:
						c += maxf(0.0, 1.0 - o.distance_to(p) / 70.0) * 6.0
				return c
			for k in n:
				var left := camps.filter(func(c): return not out.has(c) and not used.has(c) and zone.spawner._walkable_to(zone.terrain, c.x, c.z))
				if left.is_empty():
					out.append(_wild(want, rng, used + out, near, 24.0))
				else:
					out.append(_best(left, near))
			return {"pos": out[0], "all": out}
		"fetch":
			var c := _wild(want, rng, used, cost)
			var out: Array[Vector3] = []
			for k in int(s.need):
				for tries in 60:
					var a := TAU * (k + rng.randf() * 0.7) / int(s.need)
					var r := rng.randf_range(9.0, 34.0)
					var q := Vector3(c.x + sin(a) * r, 0, c.z + cos(a) * r)
					if zone.terrain.normal_at(q.x, q.z).y > 0.88 and zone.terrain.lake_distance(q.x, q.z) > 2.0 \
							and zone.spawner._walkable_to(zone.terrain, q.x, q.z) or tries == 59:
						out.append(_down(q if tries < 59 else c + Vector3(k * 1.5, 0, 0)))
						break
			return {"pos": c, "all": out}
		"find", "scout":
			return {"pos": _wild(want, rng, used, cost, 36.0, 26.0 if s.get("place", "") == "army" else 8.0)}
		"talk" when s.get("place", "") == "farm" and not zone.farms.is_empty():
			var fp: Vector3 = _best(zone.farms.map(func(f): return f.pos), cost)
			for f: Dictionary in zone.farms:
				if f.pos == fp:
					names["Farm"] = "The %ss" % Farm.family_of(f, zone.type)
					names["farm"] = "the %ss" % Farm.family_of(f, zone.type)
					return {"pos": _down(fp + Basis(Vector3.UP, float(f.yaw)) * Vector3(2.0, 0, 9.0))}
			return {"pos": fp}
		"talk" when s.has("place"):
			return {"pos": _wild(want, rng, used, cost)}
		"talk":
			var i := mini(int(s.get("site", 1)), zone.settlements.size() - 1)
			var st := zone.settlements[i]
			return {"pos": st.position + _down_in(st, GIVER_AT), "site": i}
		"boss":
			for i: int in zone.strongholds:
				var c: Vector2 = zone.terrain.sites[i].pos
				return {"pos": _down(Vector3(c.x, 0, c.y) + zone.strongholds[i].lord_at), "site": i, "hold": zone.strongholds[i]}
			if not zone.dungeons.is_empty():
				return {"pos": zone.dungeons[0].pos, "dungeon": 0}
	return {"pos": _wild(want, rng, used, cost), "sure": false}


## The hub's ways out: [[place, direction] ..], zone-local.
func _hub_gates() -> Array:
	var st := zone.settlement
	var out := []
	var gs: Array = st.town.gates if st.town else st.castle.gates if st.castle else []
	for g: Dictionary in gs:
		out.append([st.position + (g.at as Vector3), g.out])
	if gs.is_empty():
		for a in Palisade.gate_angles(st.ground):
			out.append([st.position + Vector3(sin(a), 0, cos(a)) * Palisade.RADIUS, Vector3(sin(a), 0, cos(a))])
	return out


## A place on one of the roads, out in the land.
func _roadside(rng: RandomNumberGenerator, used: Array, cost: Callable) -> Vector3:
	var t := zone.terrain
	var all: Array[Vector3] = []
	for pts in t.roads:
		for p in Terrain._resample(pts, 12.0):
			if t.town_d(p.x, p.y) > 110.0 and maxf(absf(p.x), absf(p.y)) < Terrain.HALF - 90.0 and not t.is_water(p.x, p.y) and t.lake_distance(p.x, p.y) > 12.0 \
					and not used.any(func(u): return Vector2(u.x - p.x, u.z - p.y).length() < 60.0):
				all.append(Vector3(p.x, t.height_at(p.x, p.y), p.y))
	return _best(all, cost) if not all.is_empty() else _wild(0.5, rng, used, cost)


func _best(all: Array, cost: Callable) -> Vector3:
	var best: Vector3 = all[0]
	var low := INF
	for p: Vector3 in all:
		var c: float = cost.call(p)
		if c < low:
			low = c
			best = p
	return best


## A place out in the land by `cost`: level open ground the hero can walk to, clear of the roads, the
## water, the farms, the dungeons and the monsters' groups (`gap` m).
func _wild(_want: float, rng: RandomNumberGenerator, used: Array, cost: Callable, gap := 36.0, lake := 8.0) -> Vector3:
	var t := zone.terrain
	var good: Array[Vector3] = []
	for pass_ in 3:
		for tries in 900:
			if good.size() >= 60:
				break
			var x := rng.randf_range(-Terrain.HALF + 60.0, Terrain.HALF - 60.0)
			var z := rng.randf_range(-Terrain.HALF + 60.0, Terrain.HALF - 60.0)
			if t.town_d(x, z) < 110.0 or t.town_d(x, z, true) < Spawner.CAMP_SAFE or t.lake_distance(x, z) < [lake, lake, 8.0][pass_] or t.road_distance(x, z) < 16.0 or t.normal_at(x, z).y < 0.9 \
					or not t.open_ground(x, z, [9.0, 6.0, 3.0][pass_]) or zone.spawner._near_dungeon(x, z) or not zone.spawner._walkable_to(t, x, z):
				continue
			if pass_ < 2 and zone.spawner.groups.any(func(g): return Vector2(x - g.pos.x, z - g.pos.z).length() < gap * (1.0 - pass_ * 0.4)):
				continue
			if used.any(func(u): return Vector2(x - u.x, z - u.z).length() < 40.0):
				continue
			good.append(Vector3(x, t.height_at(x, z), z))
		if good.size() >= 12:
			break
	if good.is_empty():
		var h := t.hub() + Vector2(0, Spawner.CAMP_SAFE)
		return Vector3(h.x, t.height_at(h.x, h.y), h.y)
	return _best(good, cost)


func _down(p: Vector3) -> Vector3:
	return Vector3(p.x, zone.terrain.height_at(p.x, p.z), p.z)


static func _down_in(st: Settlement, p: Vector3) -> Vector3:
	return Vector3(p.x, st.ground.height_at(p.x, p.z), p.z)


const MEN := ["Aldric", "Bennet", "Colm", "Corwin", "Derrick", "Edmund", "Gareth", "Hollis", "Jory", "Kester", "Linden", "Martin", "Nevin", "Orrin", "Rafe", "Simon", "Tam", "Wyll"]
const WOMEN := ["Ailith", "Bryony", "Cecily", "Edith", "Elinor", "Gwen", "Hazel", "Isolde", "Jenna", "Lettice", "Mabel", "Nora", "Orla", "Rowena", "Sabine", "Tamsin", "Una", "Winnie"]

## Those who lead a settlement, a watch or a clan: always men. The others (a poet, a healer, a
## scout ..) may be women.
const LEADERS := ["Reeve", "Captain of the Watch", "Lord's Marshal", "Elder", "Huntmaster", "Shieldmaster", "Keeper of the Hearth", "Harbour Master",
	"Keeper of the Well", "Master of the Fountains", "Master of the Dig", "Governor", "Captain of the Last Watch", "Warden of the Gate"]

## Step `i`'s person, or the giver (GIVER).
const GIVER := 99

func _woman(i: int) -> bool:
	var role := String(data.giver) if i == GIVER else String(data.steps[i].get("who", ""))
	return role not in LEADERS and absi(hash([_seed, i, "woman"])) % 2 == 0


func _person_name(i: int) -> String:
	var all: Array = FolkNames.of(FolkNames.WOMEN, zone.type, WOMEN) if _woman(i) else FolkNames.of(FolkNames.MEN, zone.type, MEN)
	return zone.free_name(all, absi(hash([_seed, "who", i])), _woman(i))


func _make_giver() -> void:
	var st := zone.settlement
	names["giver_name"] = _person_name(GIVER)
	giver = SideQuests.town_npc(st, "StoryGiver", String(names.giver_name), String(data.giver), GIVER_AT, "female" if _woman(GIVER) else "male", hash([_seed, "giver"]),
		data.get("giver_look", {}))


## A text of the story with its {names}; step `i`'s own people.
func text(t: String, i := -1) -> String:
	var n := names.duplicate()
	if i >= 0 and places[i].has("name"):
		n["who"] = places[i].name
	else:
		for k in range(i if i >= 0 else places.size() - 1, -1, -1):
			if places[k].has("name"):
				n["who"] = places[k].name          # (the last one met)
				break
	return t.format(n)


# --- the story with the hero ---------------------------------------------------------------

func _process(_dt: float) -> void:
	var now := Combatant.now()
	if now < _at_tick and now > _at_tick - 5.0:
		return
	_at_tick = now + TICK
	var p := World.player
	if p == null or World.dungeon != null or not zone.contains(p.global_position):
		return
	var s := p.quests.story_of(zone)
	if s.is_empty():
		return
	_farm_waits(s)
	if s.done:
		if _live >= 0:
			_clear()
		if not _ended:
			_ending(p)
		giver.mark("")
		_chat(p, data.get("after", []))
		return
	var q := p.quests.find_quest("story", Quests.key_of(zone.cell))
	if q.is_empty():
		if _live >= 0:
			_clear()
	elif _live != int(q.step):
		_clear()
		_begin(p, q)
	if not q.is_empty() and int(q.have) < int(q.need) and not p.stats.dead:
		_run(p, q)
	_talk(p, s, q)
	_chat(p, data.get("during", []))


## The farm the raiders come to has no troubles of its own (its pig) until that step is over.
func _farm_waits(s: Dictionary) -> void:
	for i in data.steps.size():
		if data.steps[i].do == "defend" and places[i].has("farm"):
			var f := _farm_of(i)
			if f:
				f.story_busy = not s.done and int(s.step) <= i


func _farm_of(i: int) -> Farm:
	for f in zone.works.get_children():
		if f is Farm and f.index == int(places[i].farm):
			return f
	return null


## At the giver: the thanks and the reward, the next step asked for.
func _talk(p: Player, s: Dictionary, q: Dictionary) -> void:
	var now := Combatant.now()
	var d := giver.global_position.distance_to(p.global_position)
	var ready := not q.is_empty() and int(q.have) >= int(q.need)
	giver.mark("?" if ready else "!" if q.is_empty() else "")
	if d > CALL + 8.0:
		_called = false
		_say_next = 0.0
	if p.stats.dead or p.stats.in_combat():
		return
	if ready and d < TALK + 2.0:
		_hand_in(p, s, q)
		return
	if not q.is_empty() or _say_next > now:
		return
	if d < TALK + (4.0 if _say_next > 0.0 else 0.0):
		_say_next = 0.0
		_ask(p, int(s.step))
	elif d < CALL and not _called and now - p.respawned_at > 2.5:
		_called = true
		giver.say("You there, with the weapon! A word, if you have a moment." if int(s.step) == 0 else "There you are. Come here, there's more.", 4.0)


func _ask(p: Player, i: int) -> void:
	var st: Dictionary = data.steps[i]
	var need := 1
	match String(st.do):
		"kill", "fetch", "burn":
			need = int(st.need)
		"free":
			need = int(st.captives)
		"defend":
			need = (st.waves as Array).reduce(func(a, b): return a + b)
		"slay":
			need = (st.foes as Array).size()
		"boss":
			need = 1 + (st.get("with", []) as Array).size()
		"find":
			need = int(st.get("guards", 0)) + 1
	var extra := {"step": i, "need": need, "do": st.do, "tag": _tag(i), "count_tag": st.do in ["defend", "find", "slay"] or (st.do == "boss" and places[i].has("hold")), "big": true,
		"hint": text(String(st.hint), i), "done_hint": "speak to %s in %s" % [names.giver_name, names.town], "goal_done": true, "goal": _world(places[i].pos)}
	if st.do == "kill":
		extra.erase("tag")
		extra["kind"] = st.kind
	if st.do == "boss" and places[i].has("dungeon"):
		extra["king"] = true
		_fresh_king(p, i)
	var q := p.quests.take_find("story", zone, text(String(st.title), i), Stories.step_level(st, zone.difficulty), extra)
	giver.say(SideQuests.told(q, names.giver_name, text(String(st.ask), i)))
	SideQuests.started(p, q)


## The dungeon's king may have been slain before the hero was sent for him: the lair then has a new
## one, and is laid out anew (Quests.lairs: its next round).
func _fresh_king(p: Player, i: int) -> void:
	if not places[i].has("dungeon"):
		return
	var key := Quests.key_of(zone.cell)
	if not p.quests.lair_dead(key, p.quests.lair_round(key)).is_empty():
		p.quests.lairs[key] = {"round": p.quests.lair_round(key) + 1, "dead": []}


func _hand_in(p: Player, s: Dictionary, q: Dictionary) -> void:
	var i := int(q.step)
	var last: bool = i == data.steps.size() - 1
	if p.bag.size() >= Items.BAG_SIZE:
		if Combatant.now() > _full_at:
			_full_at = Combatant.now() + 6.0
			p.message.emit("Your bags are full: make room for your reward")
		return
	giver.say(text(String(data.steps[i].thanks), i))
	p.quests.active.erase(q)
	s.step = i + 1
	s.done = last
	var level := Stories.step_level(data.steps[i], zone.difficulty)
	var xp := Stories.step_xp(zone.story, i, zone.difficulty, p.stats.level)
	var cash := level * MONEY * (3 if last else 1)
	p.money += cash
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var it := Items.generate(level + (1 if last else 0), "epic" if last else ITEM_RARITY[mini(i, 1)], p.cls, rng)
	p.add_item(it)
	var outgrown := ZoneTypes.outgrown(zone.difficulty, p.stats.level)
	p.message.emit("%s done: %d XP, %s, %s" % [q.title, int(xp * Rules.XP_RATE * (ZoneTypes.OUTGROWN_XP if outgrown else 1.0)), Items.money_text(cash), it.name])
	Audio.sfx("level_up", -4.0)
	p._gain_xp(xp)
	_clear()
	_say_next = Combatant.now() + NEXT_AFTER
	p.inventory_changed.emit()
	p.quests_changed.emit()
	p.saved_point.emit()


func _world(at: Vector3) -> Array:
	return [snappedf(at.x + zone.position.x, 0.1), snappedf(at.z + zone.position.z, 0.1)]


func _tag(i: int) -> String:
	return "story%d@%s" % [i, Quests.key_of(zone.cell)]


## The step is done: back to the giver.
func _done(p: Player, q: Dictionary) -> void:
	q.have = q.need
	var g := giver.global_position
	q.goal = [snappedf(g.x, 0.1), snappedf(g.z, 0.1)]
	SideQuests.progress(p, q)
	p.saved_point.emit()


## One more of several done.
func _one(p: Player, q: Dictionary, marked: String, k: int) -> void:
	var l: Array = q.get(marked, [])
	l.append(k)
	q[marked] = l
	q.have = l.size()
	if int(q.have) >= int(q.need):
		_done(p, q)
	else:
		SideQuests.progress(p, q)


static func _has(q: Dictionary, marked: String, k: int) -> bool:
	return (q.get(marked, []) as Array).any(func(x): return int(x) == k)         # (from JSON: floats)


# --- a step set up, run and cleared --------------------------------------------------------

func _begin(_p: Player, q: Dictionary) -> void:
	var i := int(q.step)
	_live = i
	_spawned = false
	_wave_at = 0.0
	if i >= data.steps.size():
		return
	var st: Dictionary = data.steps[i]
	var open := int(q.have) < int(q.need)
	var at: Vector3 = places[i].pos
	if open and st.do != "kill":
		q.goal = _world(at)                      # (a save from a world laid out a little differently)
	if st.has("set"):
		var on := Node3D.new()
		on.position = _down(at)
		_add(on)
		StoryMark.set_piece(on, String(st["set"]), zone.terrain, hash([_seed, i, "set"]))
	match String(st.do):
		"find", "talk":
			if open:
				_npc = Villager.new()
				_npc.title = places[i].name
				_npc.role = String(st.who)
				var rng := RandomNumberGenerator.new()
				rng.seed = hash([_seed, "look", i])
				_npc.look = Villager.townsfolk_look(rng)
				_npc.look.mh = "female" if _woman(i) else "male"
				_npc.setup("villager", at, zone.terrain, false, rng.randi())
				_npc.robed = zone.type in Villager.ROBED_LANDS
				_add(_npc)
				if st.do == "find":
					_npc.stay = at
		"free":
			for k in int(st.captives):
				var a := TAU * k / int(st.captives) + 0.6
				var c := Cage.new()
				c.woman = (k + absi(_seed)) % 2 == 0
				c.seed = hash([_seed, i, k])
				c.terrain = zone.terrain
				c.type = zone.type
				c.position = _down(at + Vector3(cos(a), 0, sin(a)) * 6.5)
				c.rotation.y = atan2(-cos(a), -sin(a))
				c.opened = _has(q, "got", k)
				_add(c)
		"burn":
			for k in (places[i].all as Array).size():
				var h: Node3D = StoryMark.new() if StoryMark.DONE.has(st.what) else Stores.new()
				if h is StoryMark and st.has("tint"):
					h.tint = st.tint
				h.what = String(st.what)
				h.terrain = zone.terrain
				h.seed = hash([_seed, i, k])
				h.burnt = _has(q, "got", k)
				h.position = _down((places[i].all[k] as Vector3) + Vector3(-5.2, 0, 3.0))
				_add(h)
		"fetch":
			for k in (places[i].all as Array).size():
				if not _has(q, "got", k):
					var t := Thing.new()
					t.what = String(st.what)
					t.k = k
					t.position = places[i].all[k]
					_add(t)
		"defend":
			if places[i].has("farm"):
				_farm = _farm_of(i)
		"scout":
			if st.get("place", "") == "army":
				var c := ArmyCamp.new()
				c.terrain = zone.terrain
				c.seed = hash([_seed, i])
				c.position = at
				_add(c)
		"boss":
			if places[i].has("hold"):
				places[i].hold.shut(false)


func _add(n: Node3D) -> void:
	add_child(n)
	_nodes.append(n)


## The step is over (handed in, or dropped): what it put there goes, its enemies too.
func _clear() -> void:
	if _live >= 0 and _live < data.steps.size():
		for e in _foes(_live):
			_remove(e)
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	_npc = null
	if _farm:
		_farm._hide(false)
		_farm = null
	_live = -1
	_spawned = false


func _foes(i: int) -> Array:
	var tag := _tag(i)
	return zone.enemies.filter(func(e): return is_instance_valid(e) and e.quest_tag == tag and not e.stats.dead)


func _remove(e: Enemy) -> void:
	zone.enemies.erase(e)
	World.enemies.erase(e)
	if World.player and World.player.target == e:
		World.player.target = null
	e.queue_free()


## Where the open step's things to gather still lie (world x, z), for the minimap.
func pieces() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for n: Variant in _nodes:
		if is_instance_valid(n) and n is Thing and n.is_inside_tree():
			out.append(Vector2(n.global_position.x, n.global_position.z))
	return out


func _run(p: Player, q: Dictionary) -> void:
	var i := int(q.step)
	var st: Dictionary = data.steps[i]
	var at: Vector3 = places[i].pos + zone.position
	var d := Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length()
	match String(st.do):
		"defend":
			_defend(p, q, st, i, d)
		"find":
			if not _spawned and d < NEAR:
				_guards(i, at, int(st.get("guards", 0)) - int(q.have), 4.5)
			elif _spawned and d > LOSE:
				_unguard(i)
			if not _spawned or _npc == null:
				return
			var left := _foes(i).size()
			if int(q.have) < int(q.need) - 1 and left == 0:
				q.have = int(q.need) - 1               # (whoever slew them)
				p.quests_changed.emit()
			if left > 0:
				if d < 38.0 and Combatant.now() > _cry_at:
					_cry_at = Combatant.now() + 9.0
					_npc.say(["Over here! Help!", "Behind you! No, the other one!", "Somebody! Please!"].pick_random(), 3.0)
				return
			if d < 12.0 and String(q.hint) != "speak to %s" % _npc.title:
				q.hint = "speak to %s" % _npc.title
				p.quests_changed.emit()
			if _npc.global_position.distance_to(p.global_position) < TALK and not p.stats.in_combat():
				_npc.say(text(String(st.found), i))
				_done(p, q)
				_go_home(_npc, 7.0)
		"talk":
			if _npc and _npc.global_position.distance_to(p.global_position) < TALK and not p.stats.in_combat():
				_npc.say(text(String(st.found), i))
				_npc.mark("")
				_done(p, q)
			elif _npc:
				_npc.mark("?")
		"free":
			if not _spawned and d < NEAR:
				_guards(i, at, int(st.get("guards", 4)), 9.5)
			elif _spawned and d > LOSE:
				_unguard(i)
			var k := -1
			for c: Node in _nodes:
				if c is Cage:
					k += 1
					if c.opened:
						continue
					var cd: float = (c as Cage).global_position.distance_to(p.global_position)
					if cd < 30.0 and Combatant.now() > _cry_at:
						_cry_at = Combatant.now() + 8.0
						c.captive.say(["In here! Get us out!", "Look out, there's more of them!", "The latch is on the outside!"].pick_random(), 3.0)
					if cd < 2.6 and not p.stats.in_combat():
						c.open()
						c.captive.say((st.freed as Array)[k % (st.freed as Array).size()], 4.0)
						_go_home(c.captive, 3.0)
						_one(p, q, "got", k)
		"burn":
			if not _spawned and st.has("foes") and (places[i].all as Array).any(func(a): return _flat(a + zone.position, p.global_position) < NEAR):
				_spawned = true
				for k in (places[i].all as Array).size():
					if not _has(q, "got", k):
						_guards(i, (places[i].all[k] as Vector3) + zone.position, int(st.get("guards", 2)), 7.5)
			var k := -1
			var near := INF
			for h: Node in _nodes:
				if h is Stores or h is StoryMark:
					k += 1
					if h.burnt:
						continue
					var hd := _flat((h as Node3D).global_position, p.global_position)
					if hd < (4.2 if h is StoryMark else 3.2) and not p.stats.in_combat():
						h.light()
						_one(p, q, "got", k)
					elif hd < near:
						near = hd
						if int(q.have) < int(q.need):
							q.goal = _world((h as Node3D).position)
		"fetch":
			if not _spawned and d < NEAR and st.has("foes"):
				_guards(i, at, int(st.get("guards", 3)), 12.0)
			for t: Node in _nodes.duplicate():
				if t is Thing and SideQuests.hero_dist(t) < SideQuests.REACH:
					_nodes.erase(t)
					t.queue_free()
					p.looted.emit(Thing.NAMES.get(t.what, "Something"), Items.QUEST_COLOR, 0)
					_one(p, q, "got", t.k)
					if int(q.have) == int(q.need) and st.has("took"):
						p.say(text(String(st.took), i), 5.0)
			if int(q.have) < int(q.need):
				# The arrow goes to the nearest piece still lying there (all are marked on the minimap:
				# pieces), and near the place the tracker says how they are had (slaying the guards alone does nothing).
				var here := d < SEARCH
				var to := at - zone.position
				var best := INF
				for t: Node in _nodes:
					if t is Thing and _flat(t.global_position, p.global_position) < best:
						best = _flat(t.global_position, p.global_position)
						to = (t as Node3D).position
				q.goal = _world(to)
				var hint := text(String(st.hint), i) + (": on the ground, marked on the map" if here else "")
				if String(q.hint) != hint:
					q.hint = hint
					p.quests_changed.emit()
		"slay":
			if not _spawned and d < NEAR:
				_guards(i, at, int(q.need) - int(q.have), 2.2 if not st.has("set") else 6.0)
				if st.has("called") and not _foes(i).is_empty():
					_foes(i)[0].callout(text(String(st.called)), Color(1.0, 0.7, 0.4))
			elif _spawned and d > LOSE:
				_unguard(i)
		"boss":
			if places[i].has("hold"):
				if not _spawned and d < 130.0:
					_lord(i)
				elif _spawned and d > LOSE + 60.0:
					_unguard(i)
		"scout":
			if not _spawned and st.has("foes") and d < NEAR:
				_guards(i, at, int(st.get("guards", 4)), 15.0)
			elif _spawned and d > LOSE:
				_unguard(i)
			if d < float(st.get("near", 9.0)):
				p.say(text(String(st.seen), i), 6.0)
				_done(p, q)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## The villain, before the keep's door.
func _lord(i: int) -> void:
	_spawned = true
	var st: Dictionary = data.steps[i]
	var hold: Node3D = places[i].hold
	var e := Enemy.new()
	var at: Vector3 = places[i].pos + zone.position
	at.y += 0.3
	var title := text(String(st.lord[1]))
	e.setup(String(st.lord[0]), ZoneTypes.top(zone.difficulty), at, title, "", "boss")
	e.no_respawn = true
	e.quest_tag = _tag(i)
	e.prepare()
	zone.spawner.add_child(e)
	e.global_position = at
	e.home = at
	e.rotation.y = float(hold.lord_yaw) + PI
	zone.enemies.append(e)
	World.enemies.append(e)
	# Those who stand by them to the end.
	var by: Array = st.get("with", [])
	for k in by.size():
		var side := Vector3.RIGHT.rotated(Vector3.UP, float(hold.lord_yaw)) * (3.4 + 1.6 * (k / 2)) * (1.0 if k % 2 == 0 else -1.0)
		SideQuests.spawn(zone, String(by[k]), ZoneTypes.top(zone.difficulty) - 1, at + side, _tag(i)).rotation.y = float(hold.lord_yaw) + PI
	if st.has("says"):
		e.callout(text(String(st.says)), Color(1.0, 0.7, 0.4))


## `n` of the step's foes standing round `at` (world), `r` m out.
func _guards(i: int, at: Vector3, n: int, r: float) -> void:
	_spawned = true
	var kinds: Array = [data.steps[i].foes] if data.steps[i].foes is String else data.steps[i].foes
	for k in maxi(0, n):
		var a := TAU * k / n + 0.9
		var pos := at + Vector3(cos(a), 0, sin(a)) * r
		var e := SideQuests.spawn(zone, String(kinds[k % kinds.size()]), zone.level_at(at.x - zone.position.x, at.z - zone.position.z), pos, _tag(i))
		e.rotation.y = atan2(-cos(a), -sin(a))           # (facing outward)


## The hero has gone far: the guards too, until he is back.
func _unguard(i: int) -> void:
	for e in _foes(i):
		_remove(e)
	_spawned = false


## Freed: runs off toward the settlement, and is out of sight before long.
func _go_home(v: Villager, after: float) -> void:
	var tw := v.create_tween()
	tw.tween_interval(after)
	tw.tween_callback(func():
		var home := zone.terrain.hub()
		var par := v.get_parent() as Node3D
		var from := par.global_position - zone.position + par.global_basis * v.position
		var dir := Vector3(home.x - from.x, 0, home.y - from.z).normalized()
		v.ground = func(x: float, z: float) -> float:
			var w := par.global_transform * Vector3(x, 0, z) - zone.position
			return zone.terrain.height_at(w.x, w.z) + zone.position.y - par.global_position.y
		v.stay_speed = 4.6
		v.stay = par.global_transform.affine_inverse() * (zone.position + from + dir * 60.0))
	tw.tween_interval(9.0)
	tw.tween_callback(v.queue_free)


## The farm: once the hero is on it the first wave comes; each next one when the last is down.
const WAVE_REST := 4.0

func _defend(p: Player, q: Dictionary, st: Dictionary, i: int, d: float) -> void:
	if not _spawned:
		if d > (Farm.NEAR if _farm else 34.0 + float(places[i].get("beside", 0.0))) or Combatant.now() - p.respawned_at < 3.0:
			return
		_spawned = true
		q.hint = text(String(st.get("fight", st.hint)), i)
		p.quests_changed.emit()
		if _farm:
			_farm._man.say("They're coming! Into the house!", 3.5)
			_farm._hide(true)
	var waves: Array = st.waves
	var alive := _foes(i).size()
	var gone := int(q.have)
	if alive > 0:
		_wave_at = Combatant.now() + WAVE_REST
		return
	# Which wave he is in, by how many have fallen.
	var upto := 0
	var w := 0
	while w < waves.size() and upto + int(waves[w]) <= gone:
		upto += int(waves[w])
		w += 1
	if w >= waves.size():
		_done(p, q)
	elif Combatant.now() >= _wave_at and d < Farm.NEAR * 2.0:
		_raiders(p, i, upto + int(waves[w]) - gone, w)
		if w > 0:
			p.message.emit("More of them! Wave %d of %d" % [w + 1, waves.size()])
			Audio.sfx("alert", -6.0)


func _raiders(p: Player, i: int, n: int, w: int) -> void:
	var mid: Vector3 = places[i].pos + zone.position
	# The first from the far side, the others each from another.
	var a: float = atan2(mid.x - p.global_position.x, mid.z - p.global_position.z) + [0.0, 2.1, -2.1, PI][w % 4]
	var away := Vector3(sin(a), 0, cos(a))
	if places[i].has("out"):
		away = (places[i].out as Vector3).rotated(Vector3.UP, [0.0, 0.5, -0.5, 0.2][w % 4])
	var foes: Array = data.steps[i].foes if data.steps[i].foes is Array else [data.steps[i].foes]
	var side := away.cross(Vector3.UP)
	for k in n:
		var at := mid + away * 30.0 + side * (k - (n - 1) * 0.5) * 3.0
		var l := at - zone.position
		if zone.terrain.is_water(l.x, l.z):
			at = mid + away * 16.0 + side * (k - (n - 1) * 0.5) * 2.0
		var e := SideQuests.spawn(zone, String(foes[(k + w) % foes.size()]), maxi(zone.level_at(places[i].pos.x, places[i].pos.z), Stories.step_level(data.steps[i], zone.difficulty) - 1), at, _tag(i))
		e.leash = Farm.RAID_LEASH
		e.leash_grace = Farm.RAID_GRACE
		e.engage(false)


## A dungeon's boss fell (Player.on_kill): the king, if the story wanted him.
func boss_slain(p: Player, king: bool) -> void:
	var q := p.quests.find_quest("story", Quests.key_of(zone.cell))
	if king and not q.is_empty() and q.get("king", false) and int(q.have) < int(q.need):
		_done(p, q)


## The townsfolk about the story, now and then, as the hero passes them.
func _chat(p: Player, lines: Array) -> void:
	if lines.is_empty() or Combatant.now() < _talk_at or p.stats.in_combat():
		return
	for st in zone.settlements:
		if _flat(st.global_position, p.global_position) > st.radius:
			continue
		for v in st.get_children():
			if v is Villager and v.wander and not v.guard and v.title == "" and v.global_position.distance_to(p.global_position) < 5.0:
				_talk_at = Combatant.now() + 25.0
				v.say(text(String(lines.pick_random())))
				return


# --- the end --------------------------------------------------------------------------------

## The zone after the story: done once as the hero finishes it, and again each time the zone is
## built with it finished (the world is made anew, its state lies in Quests.stories).
func _ending(p: Player) -> void:
	_ended = true
	var now: bool = _say_next > Combatant.now() - 1.0           # (just now, not long ago)
	var followers: Array = data.get("followers", [])
	# The villain's people are gone for good, their camps' fires out.
	for g: Dictionary in zone.spawner.groups:
		if g.kind in followers:
			for e in g.members:
				if is_instance_valid(e):
					_remove(e)
			g.members = []
			for n in g.get("fire", []):
				if is_instance_valid(n):
					n.queue_free()
	for e: Enemy in zone.enemies.duplicate():
		if is_instance_valid(e) and e.kind in followers:
			_remove(e)
	# The board's quests on them are done.
	for q: Dictionary in p.quests.active:
		if q.zone == Quests.key_of(zone.cell) and not q.has("find") and String(q.get("kind", "")) in followers and int(q.have) < int(q.need):
			q.have = q.need
	for what: String in data.get("ending", []):
		match what:
			"clear_air":
				# (the haze over the land lifts)
				zone.info["fog_end"] = float(zone.info.get("fog_end", 0.0)) * 2.2
				zone.info["fog_density"] = float(zone.info.get("fog_density", 0.001)) * 0.3
				if DayNight.instance:
					DayNight.instance.set_zone(zone.info)
			"clear_sky":
				zone.info["storm"] = 0.0
				zone.info["weather"] = ""
			"lanterns":
				_lanterns()
			"burning":
				for si: int in zone.strongholds:
					zone.strongholds[si].burn()
			"fountain":
				_fountain(zone.settlements[0])
			"skeleton", "turned_to_stone":
				for si: int in zone.strongholds:
					if zone.strongholds[si] is Castle:
						_trophy(zone.strongholds[si], what)
			"shields":
				if zone.settlements[0].castle:
					_shields(zone.settlements[0].castle)
			"graves_quiet", "beacons", "statues":
				_keep_marks({"graves_quiet": "graves", "beacons": "beacons", "statues": ""}[what])
			"lair_closed":
				for n in zone.works.get_children():
					if n is DungeonEntrance and n.index == 0:
						n.seal()
			"freed":
				for si: int in zone.strongholds:
					zone.strongholds[si].freed(zone)
			"new_house":
				for st in zone.settlements:
					st.new_house()
	if now:
		p.entered_town.emit(text(String(data.finale)), "")
		p.message.emit("%s is finished: %s" % [data.title, text(String(data.finale))])
	p.quests_changed.emit()


# --- the things ------------------------------------------------------------------------------

static func _wood(c := Color(0.34, 0.24, 0.15)) -> StandardMaterial3D:
	return SideQuests.mat(c, 0.95)


## The town's fountain runs again: two basins of stone, water over their edges, palms and green round it.
func _fountain(st: Settlement) -> void:
	var root := Node3D.new()
	root.position = Vector3(1.0, st.ground.height_at(1.0, 9.5), 9.5)
	st.add_child(root)
	var stone := SideQuests.mat(Color(0.80, 0.68, 0.50), 0.9)
	var water := SideQuests.mat(Color(0.16, 0.42, 0.50), 0.06)
	water.metallic_specular = 0.9
	SideQuests.part(root, SideQuests.cyl(3.0, 3.15, 0.75, 28), stone, Vector3(0, 0.3, 0))
	SideQuests.part(root, SideQuests.cyl(2.7, 2.7, 0.06, 28), water, Vector3(0, 0.68, 0))
	SideQuests.part(root, SideQuests.cyl(0.28, 0.42, 1.9, 14), stone, Vector3(0, 1.3, 0))
	SideQuests.part(root, SideQuests.cyl(1.25, 0.4, 0.5, 20), stone, Vector3(0, 2.1, 0))
	SideQuests.part(root, SideQuests.cyl(1.12, 1.12, 0.06, 20), water, Vector3(0, 2.34, 0))
	for k in 9:
		# One jet up the middle, eight over the upper basin's edge.
		var a := TAU * k / 8.0
		var f := CPUParticles3D.new()
		f.amount = 40 if k == 8 else 22
		f.lifetime = 0.95 if k == 8 else 0.62
		f.direction = Vector3.UP if k == 8 else Vector3(sin(a), 0.5, cos(a))
		f.spread = 9.0 if k == 8 else 4.0
		f.gravity = Vector3(0, -9.0, 0)
		f.initial_velocity_min = 4.0 if k == 8 else 1.5
		f.initial_velocity_max = 4.5 if k == 8 else 1.8
		f.position = Vector3(0, 2.4, 0) + (Vector3.ZERO if k == 8 else Vector3(sin(a), 0, cos(a)) * 1.1)
		var q := QuadMesh.new()
		q.size = Vector2(0.09, 0.2)
		var m := SideQuests.mat(Color(0.82, 0.93, 1.0, 0.65), 0.2)
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		q.material = m
		f.mesh = q
		f.visibility_range_end = 90.0
		root.add_child(f)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 3.1
	sh.height = 1.6
	cs.shape = sh
	cs.position.y = 0.4
	body.add_child(cs)
	root.add_child(body)
	# Green tufts where the water splashes over.
	for k in 26:
		var a := TAU * k / 26.0 + 0.1 * sin(k * 7.0)
		SideQuests.part(root, SideQuests.cyl(0.0, 0.16, 0.5 + 0.25 * absf(sin(k * 3.0)), 5), SideQuests.mat(Color(0.28, 0.46, 0.14).lightened(0.12 * absf(sin(k * 5.0))), 1.0),
			Vector3(sin(a), 0.03, cos(a)) * (3.45 + 0.3 * sin(k * 11.0)) + Vector3(0, 0.15, 0), Vector3(0.25 * sin(k), a, 0.25 * cos(k)))


## What is left of the villain before his keep: the great serpent's bones over the steps, or the tyrant himself, in marble.
func _trophy(c: Castle, what: String) -> void:
	var fwd := Vector3(sin(c.lord_yaw), 0, cos(c.lord_yaw))
	var right := Vector3(fwd.z, 0, -fwd.x)
	if what == "turned_to_stone":
		var h := StoryMark.new()
		var g: Dictionary = c.gates[0]
		var out: Vector3 = g.out
		h.what = "statues"
		h.terrain = zone.terrain
		h.seed = _seed | 1                       # (a man)
		h.position = (g.at as Vector3) + out * 6.0 + Vector3(out.z, 0, -out.x) * (float(g.half) + 2.5)
		h.rotation.y = atan2(out.x, out.z) + PI
		c.add_child(h)
		return
	var bone := SideQuests.mat(Color(0.86, 0.82, 0.70), 0.9)
	var n := 46
	var was := Vector3.ZERO
	for i in n:
		var t := i / float(n - 1)
		var at: Vector3 = c.lord_at + fwd * (1.0 + 9.0 * t) + right * sin(t * 8.5) * (4.5 - 2.0 * t)
		var r := 0.85 * sin(PI * clampf(0.12 + t * 0.86, 0.0, 1.0)) + 0.08
		if i > 0:
			var dir := (at - was).normalized()
			var yaw := atan2(dir.x, dir.z)
			SideQuests.part(c, SideQuests.box(Vector3(0.22, 0.24, was.distance_to(at) * 0.8)), bone, (was + at) * 0.5 + Vector3(0, r + 0.12, 0), Vector3(0, yaw, 0))
			if i % 2 == 0 and i < n - 3:
				var rib := TorusMesh.new()
				rib.outer_radius = r + 0.05
				rib.inner_radius = r - 0.03
				rib.rings = 14
				rib.ring_segments = 5
				SideQuests.part(c, rib, bone, at + Vector3(0, r * 0.62, 0), Vector3(PI / 2, yaw, 0), Vector3(1.0, 1.0, 1.0))
		was = at
	# The skull at the far end, jaws open.
	var yaw := atan2(fwd.x, fwd.z)
	for up: float in [1.0, -1.0]:
		SideQuests.part(c, SideQuests.cyl(0.16, 0.5, 1.5, 10), bone, was + fwd * 0.9 + Vector3(0, 0.62 + 0.28 * up, 0), Vector3(PI / 2 - 0.22 * up, yaw, 0), Vector3(1.0, 1.0, 0.55))
		for side: float in [-0.22, 0.22]:
			SideQuests.part(c, SideQuests.cyl(0.0, 0.05, 0.42, 6), bone, was + fwd * 1.45 + right * side + Vector3(0, 0.62 + 0.1 * up, 0), Vector3(0.0 if up < 0.0 else PI, yaw, 0))
	for side: float in [-0.3, 0.3]:
		SideQuests.part(c, SideQuests.ball(0.13), SideQuests.mat(Color(0.05, 0.05, 0.04), 1.0), was + fwd * 0.5 + right * side + Vector3(0, 1.12, 0))


## Two clans at one gate: round shields of both, side by side over its arch.
func _shields(c: Castle) -> void:
	var g: Dictionary = c.gates[0]
	var out: Vector3 = g.out
	var side := Vector3(out.z, 0, -out.x)
	var yaw := atan2(out.x, out.z)
	var iron := SideQuests.mat(Color(0.35, 0.35, 0.37), 0.45, 0.7)
	var y := (float(g.high) + float(c.plan_.h) + 1.8) * 0.5 + 0.1
	for k in 4:
		var at: Vector3 = (g.at as Vector3) + side * (k - 1.5) * 1.55 + out * (float(c.plan_.tr) * 0.35 + 0.07) + Vector3(0, y, 0)
		var own := k % 2 == 0
		for ring: Array in [[0.7, 0.08, Color(0.55, 0.14, 0.10) if own else Color(0.14, 0.26, 0.46)], [0.4, 0.12, Color(0.82, 0.74, 0.56)]]:
			SideQuests.part(c, SideQuests.cyl(ring[0], ring[0], ring[1], 22), SideQuests.mat(ring[2], 0.85), at, Vector3(PI / 2, yaw, 0))
		SideQuests.part(c, SideQuests.ball(0.17), iron, at + out * 0.07)


## Lanterns on poles round the plaza of every friendly settlement: a feast, and no fear of the night.
func _lanterns() -> void:
	for st in zone.settlements:
		for k in 8:
			var a := TAU * (k + 0.5) / 8.0
			var at := Vector3(sin(a), 0, cos(a)) * 15.5
			if st.ground.road_distance(at.x, at.z) < 2.6:
				continue
			at.y = st.ground.height_at(at.x, at.z)
			SideQuests.part(st, SideQuests.cyl(0.05, 0.07, 3.0, 8), _wood(), at + Vector3(0, 1.5, 0))
			var c: Color = [Color(1.0, 0.6, 0.25), Color(1.0, 0.35, 0.25), Color(1.0, 0.8, 0.4)][k % 3]
			SideQuests.part(st, SideQuests.ball(0.24), SideQuests.mat(c, 0.8, 0.0, 1.8), at + Vector3(0, 3.1, 0), Vector3.ZERO, Vector3(1, 1.2, 1))
			if k % 2 == 0:
				var l := OmniLight3D.new()
				l.light_color = c
				l.light_energy = 1.4
				l.omni_range = 9.0
				l.position = at + Vector3(0, 3.0, 0)
				l.distance_fade_enabled = true
				l.distance_fade_begin = 70.0
				l.distance_fade_length = 20.0
				st.add_child(l)


## What the steps of a kind left behind stays (the beacons burn on, the graves are shut).
func _keep_marks(what: String) -> void:
	for i in data.steps.size():
		var st: Dictionary = data.steps[i]
		if st.do != "burn" or st.what != what:
			continue
		for k in (places[i].all as Array).size():
			var h := StoryMark.new()
			h.what = what
			h.terrain = zone.terrain
			h.seed = hash([_seed, i, k])
			h.burnt = true
			h.position = _down((places[i].all[k] as Vector3) + Vector3(-5.2, 0, 3.0))
			add_child(h)


## A cage of rough poles with someone in it; its door swings open.
class Cage extends Node3D:
	const W := 1.9
	const H := 2.15
	var terrain: Terrain
	var type := "grassland"
	var woman := false
	var opened := false
	var seed := 0
	var captive: Villager
	var _door: Node3D
	var _body: StaticBody3D

	func _ready() -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var h := W / 2.0
		for y in [0.08, H]:
			for s: float in [-1.0, 1.0]:
				Farm._box(st, Vector3(s * h, y, 0), Vector3(0.13, 0.13, W + 0.3), 0.0)
				Farm._box(st, Vector3(0, y, s * h), Vector3(W + 0.3, 0.13, 0.13), 0.0)
		for k in 7:
			var x := -h + W * k / 6.0
			Farm._box(st, Vector3(x, H / 2, -h), Vector3(0.07, H + 0.3, 0.07), 0.3)
			for s: float in [-1.0, 1.0]:
				Farm._box(st, Vector3(s * h, H / 2, x), Vector3(0.07, H + 0.3, 0.07), 0.2)
			Farm._box(st, Vector3(x, H + 0.06, 0), Vector3(0.08, 0.08, W + 0.5), 0.0)
		st.generate_normals()
		_mesh(self, st)
		_door = Node3D.new()
		_door.position = Vector3(-h, 0, h)
		add_child(_door)
		var dt := SurfaceTool.new()
		dt.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 6:
			Farm._box(dt, Vector3(0.12 + (W - 0.24) * k / 5.0, H / 2, 0), Vector3(0.07, H - 0.2, 0.07), 0.1)
		for y in [0.5, 1.6]:
			Farm._box(dt, Vector3(h, y, 0.05), Vector3(W - 0.1, 0.1, 0.06), 0.0)
		dt.generate_normals()
		_mesh(_door, dt)
		_body = StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(W, H, W)
		cs.shape = bs
		cs.position.y = H / 2
		_body.add_child(cs)
		add_child(_body)
		if opened:
			_door.rotation.y = -2.0
			return
		captive = Villager.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		captive.look = Villager.townsfolk_look(rng)
		captive.look.mh = "female" if woman else "male"
		captive.setup("villager", Vector3.ZERO, terrain, false, seed)
		captive.ground = func(_x, _z): return 0.0
		captive.robed = type in Villager.ROBED_LANDS
		captive.stay = Vector3(0.001, 0, 0)
		add_child(captive)
		captive.position = Vector3.ZERO

	func _mesh(on: Node3D, st: SurfaceTool) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = StoryWorks._wood()
		mi.visibility_range_end = 160.0
		on.add_child(mi)

	func open() -> void:
		opened = true
		Audio.sfx("door", -4.0)
		var tw := create_tween()
		tw.tween_property(_door, "rotation:y", -2.0, 0.7).set_trans(Tween.TRANS_QUAD)
		captive.stay_speed = Villager.WALK * 1.5
		captive.stay = Vector3(0, 0, W * 0.5 + 1.2)


## What the villain's people have piled up: crates, sacks and barrels under a hide (stores), or a
## siege engine in the making (engines: SiegeEngine). Lit, it burns down to black.
class Stores extends Node3D:
	var what := "stores"
	var terrain: Terrain
	var seed := 0
	var burnt := false
	var _wood: Array[MeshInstance3D] = []

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		rotation.y = rng.randf() * TAU
		if what == "engines" and ResourceLoader.exists("res://scripts/world/siege_engine.gd"):
			var e: Node3D = load("res://scripts/world/siege_engine.gd").new()
			e.set("seed", seed)
			add_child(e)
		else:
			_heap(rng)
		for mi in find_children("*", "MeshInstance3D", true, false):
			_wood.append(mi)
		if burnt:
			_char()

	func _heap(rng: RandomNumberGenerator) -> void:
		for c in [[Vector3(0, 0, 0), 1.0], [Vector3(1.05, 0, 0.1), 0.95], [Vector3(0.5, 0.78, 0.05), 0.85], [Vector3(-0.2, 0, 1.15), 0.9], [Vector3(1.9, 0, 0.9), 0.75]]:
			var n: Node3D = load("res://assets/props/crate.glb").instantiate()
			add_child(n)
			var box := Placement._aabb(n)
			var s := float(c[1]) / maxf(box.size.x, box.size.z)
			n.scale = Vector3.ONE * s
			n.rotation.y = rng.randf_range(-0.3, 0.3)
			n.position = (c[0] as Vector3) - Vector3(0, box.position.y * s, 0)
		var cloth := SideQuests.mat(Color(0.5, 0.42, 0.28), 1.0)
		for k in 6:
			var a := rng.randf() * TAU
			SideQuests.part(self, SideQuests.ball(0.36), cloth, Vector3(0.7 + cos(a) * 1.7, 0.2, 0.5 + sin(a) * 1.5), Vector3(0, rng.randf() * TAU, 0.2), Vector3(1.0, 0.72, 0.78))
		var oak := StoryWorks._wood(Color(0.3, 0.2, 0.12))
		for q in [Vector3(-1.1, 0.45, 0.2), Vector3(2.3, 0.45, -0.3)]:
			SideQuests.part(self, SideQuests.cyl(0.3, 0.3, 0.9, 14), oak, q)
			for y in [-0.3, 0.0, 0.3]:
				SideQuests.part(self, SideQuests.cyl(0.325, 0.325, 0.05, 14), SideQuests.mat(Color(0.2, 0.2, 0.21), 0.6, 0.7), q + Vector3(0, y, 0))
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.4, 1.5, 1.7)
		cs.shape = bs
		cs.position = Vector3(0.6, 0.75, 0.4)
		body.add_child(cs)
		add_child(body)

	func light() -> void:
		burnt = true
		Audio.sfx("fireball", -6.0, 0.8)
		var fires: Array[CPUParticles3D] = []
		var big := 3.0 if what == "stores" else 4.5
		for q in [Vector3(0, 0.9, 0.2), Vector3(1.2, 0.7, 0.5), Vector3(0.6, 1.4, 0.1)]:
			var f := DungeonEntrance.flames(big)
			f.position = q * (1.0 if what == "stores" else 1.7)
			add_child(f)
			fires.append(f)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.6, 0.25)
		l.light_energy = 3.0
		l.omni_range = 14.0
		l.position.y = 2.0
		add_child(l)
		var tw := create_tween()
		tw.tween_interval(5.0)
		tw.tween_callback(_char)
		tw.tween_interval(14.0)
		tw.tween_property(l, "light_energy", 0.0, 3.0)
		tw.tween_callback(func():
			for f in fires:
				f.emitting = false)

	func _char() -> void:
		var black := SideQuests.mat(Color(0.05, 0.045, 0.04), 1.0)
		for mi in _wood:
			if is_instance_valid(mi):
				mi.material_override = black


## The villain's soldiers in the field: rows of tents, fires, their banner.
class ArmyCamp extends Node3D:
	var terrain: Terrain
	var seed := 0

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var put := func(what: String, at: Vector3, size: float, yaw: float) -> void:
			var n: Node3D = load("res://assets/props/%s.glb" % what).instantiate()
			add_child(n)
			var w := position + at
			Placement.put_on_ground(n, terrain, w, size, yaw)
			n.position -= position
			if what != "campfire":
				Placement.add_box_collision(n)
		for r in 2:
			for k in 4:
				var x := (k - 1.5) * 6.4 + rng.randf_range(-0.4, 0.4)
				put.call("tent", Vector3(x, 0, -7.5 if r == 0 else 7.5), 3.6, 0.0 if r == 0 else PI)
		for x: float in [-7.0, 1.0, 8.0]:
			put.call("campfire", Vector3(x, 0, rng.randf_range(-1.5, 1.5)), 1.3, rng.randf() * TAU)
		for q in 4:
			put.call("crate", Vector3(14.0 + (q % 2) * 1.1, 0, -2.0 + q * 0.9), 0.85, rng.randf() * 0.4)
		var y := terrain.height_at(position.x - 3.0, position.z) - position.y
		SideQuests.part(self, SideQuests.cyl(0.07, 0.1, 7.0), SideQuests.mat(Color(0.3, 0.21, 0.13)), Vector3(-3, y + 3.5, 0))
		var flag := QuadMesh.new()
		flag.size = Vector2(2.2, 1.4)
		var cloth := SideQuests.mat(EnemyData.TABARD, 1.0)
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		SideQuests.part(self, flag, cloth, Vector3(-1.85, y + 6.2, 0))


## Something to be picked up.
class Thing extends Node3D:
	const NAMES := {"letter": "A sealed letter", "supplies": "A bundle of supplies", "herb": "Feverwort", "orders": "Marching orders", "chest": "The tax chest", "papers": "A page of the ledger", "medicine": "A crate of medicine", "goods": "A bale of stolen goods", "amulet": "The amulet", "jar": "A canopic jar", "crown": "The king's crown",
		"knife": "A bloodied knife", "plans": "The plans of the dam", "thread": "A ball of red thread", "key": "The key to the chain", "firewood": "A load of firewood", "names": "A torn page of names", "iron": "A lump of star iron", "oath": "A piece of the oath stone", "vessel": "The black vessel"}
	var what := "supplies"
	var k := 0

	func _ready() -> void:
		rotation.y = k * 2.3
		match what:
			"chest":
				var n: Node3D = load("res://assets/props/chest.glb").instantiate()
				add_child(n)
				var box := Placement._aabb(n)
				n.scale = Vector3.ONE * (1.0 / maxf(box.size.x, box.size.z))
				n.position.y = -box.position.y * n.scale.y
			"letter", "orders", "papers", "plans", "names":
				SideQuests.part(self, SideQuests.cyl(0.05, 0.05, 0.42), SideQuests.mat(Color(0.86, 0.8, 0.64), 0.9), Vector3(0, 0.07, 0), Vector3(0, 0, PI / 2))
				SideQuests.part(self, SideQuests.ball(0.05), SideQuests.mat(Color(0.6, 0.08, 0.06), 0.5), Vector3(0, 0.11, 0.03), Vector3.ZERO, Vector3(1, 0.5, 1))
			"herb":
				for i in 6:
					var a := TAU * i / 6.0
					SideQuests.part(self, SideQuests.cyl(0.0, 0.035, 0.5, 5), SideQuests.mat(Color(0.25, 0.45, 0.18), 0.9), Vector3(cos(a) * 0.08, 0.22, sin(a) * 0.08), Vector3(sin(a) * 0.4, 0, -cos(a) * 0.4))
					SideQuests.part(self, SideQuests.ball(0.06), SideQuests.mat(Color(0.75, 0.55, 0.9), 0.7), Vector3(cos(a) * 0.18, 0.46, sin(a) * 0.18))
			"jar":
				var n: Node3D = load("res://assets/props/tomb/canopic.glb").instantiate()
				add_child(n)
				var box := Placement._aabb(n)
				n.scale = Vector3.ONE * (0.75 / box.size.y)
				n.position.y = -box.position.y * n.scale.y
			"medicine":
				SideQuests.part(self, SideQuests.box(Vector3(0.7, 0.4, 0.5)), StoryWorks._wood(Color(0.5, 0.38, 0.24)), Vector3(0, 0.2, 0))
				for i in 5:
					SideQuests.part(self, SideQuests.cyl(0.04, 0.06, 0.24, 10), SideQuests.mat([Color(0.25, 0.6, 0.35), Color(0.65, 0.3, 0.2), Color(0.3, 0.4, 0.7)][i % 3], 0.15, 0.0, 0.25), Vector3(-0.24 + 0.12 * i, 0.5, 0.05 * (i % 2)))
			"firewood":
				for i in 7:
					SideQuests.part(self, SideQuests.cyl(0.07, 0.08, 0.95, 7), StoryWorks._wood(Color(0.45, 0.32, 0.2)), Vector3([-0.16, 0.0, 0.16, -0.08, 0.08, 0.0, 0.24][i], [0.08, 0.08, 0.08, 0.22, 0.22, 0.36, 0.08][i], 0), Vector3(PI / 2, 0, 0))
			"crown", "amulet", "key", "knife":
				var gold := SideQuests.mat(Color(0.85, 0.66, 0.25), 0.3, 0.9)
				SideQuests.part(self, SideQuests.cyl(0.28, 0.36, 0.34, 8), SideQuests.mat(Color(0.4, 0.38, 0.35), 0.95), Vector3(0, 0.15, 0))
				if what == "knife":
					SideQuests.part(self, SideQuests.box(Vector3(0.05, 0.02, 0.34)), SideQuests.mat(Color(0.6, 0.6, 0.62), 0.3, 0.9), Vector3(0, 0.34, 0.1))
					SideQuests.part(self, SideQuests.cyl(0.025, 0.025, 0.16, 8), StoryWorks._wood(), Vector3(0, 0.34, -0.14), Vector3(PI / 2, 0, 0))
				elif what == "key":
					SideQuests.part(self, SideQuests.cyl(0.025, 0.025, 0.4, 8), gold, Vector3(0, 0.35, 0), Vector3(PI / 2, 0, 0))
					SideQuests.part(self, SideQuests.box(Vector3(0.12, 0.03, 0.05)), gold, Vector3(0.06, 0.35, 0.17))
					SideQuests.part(self, SideQuests.cyl(0.08, 0.08, 0.03, 12), gold, Vector3(0, 0.35, -0.22))
				else:
					SideQuests.part(self, SideQuests.cyl(0.19 if what == "crown" else 0.1, 0.17 if what == "crown" else 0.1, 0.1 if what == "crown" else 0.03, 14), gold, Vector3(0, 0.38, 0))
					for i in 6 if what == "crown" else 1:
						var a := TAU * i / 6.0
						SideQuests.part(self, SideQuests.cyl(0.0, 0.035, 0.16, 5), gold, Vector3(cos(a) * 0.17, 0.5, sin(a) * 0.17))
			"thread":
				SideQuests.part(self, SideQuests.ball(0.2), SideQuests.mat(Color(0.7, 0.06, 0.06), 0.9), Vector3(0, 0.2, 0))
				SideQuests.part(self, SideQuests.cyl(0.015, 0.015, 1.1, 5), SideQuests.mat(Color(0.7, 0.06, 0.06), 0.9), Vector3(0.6, 0.02, 0.1), Vector3(0, 0.3, PI / 2))
			"iron", "oath", "vessel":
				var dark := SideQuests.mat({"iron": Color(0.25, 0.27, 0.33), "oath": Color(0.6, 0.57, 0.5), "vessel": Color(0.05, 0.05, 0.05)}[what], 0.45, 0.6 if what == "iron" else 0.0)
				if what == "vessel":
					SideQuests.part(self, SideQuests.cyl(0.1, 0.2, 0.5, 14), dark, Vector3(0, 0.25, 0))
					SideQuests.part(self, SideQuests.ball(0.09), SideQuests.mat(Color(0.4, 1.0, 0.35), 0.4, 0.0, 2.5), Vector3(0, 0.55, 0))
				else:
					SideQuests.part(self, SideQuests.ball(0.3), dark, Vector3(0, 0.2, 0), Vector3(0.4, 0.3, 0), Vector3(1.1, 0.7, 0.85))
			_:
				var sack := SideQuests.mat(Color(0.52, 0.42, 0.27), 1.0)
				SideQuests.part(self, SideQuests.ball(0.3), sack, Vector3(0, 0.22, 0), Vector3.ZERO, Vector3(1.0, 0.85, 0.85))
				SideQuests.part(self, SideQuests.cyl(0.13, 0.06, 0.16), sack, Vector3(0, 0.52, 0))
				SideQuests.part(self, SideQuests.cyl(0.075, 0.075, 0.04), SideQuests.mat(Color(0.3, 0.2, 0.1)), Vector3(0, 0.45, 0))
		var g := SideQuests.Glint.new(0.5)
		g.position.y = 0.6
		add_child(g)
