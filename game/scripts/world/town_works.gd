class_name TownWorks
extends Node3D
## What makes a town of a settlement (design/world.md, section 3): cobbled streets, two rings of them
## round the market and the roads' own straight through, rows of houses along them, a church and a
## town hall, the stone wall with its gatehouses (Fortress), stalls on the market, and the people on
## the streets (TownWorks walks them along; they never cross a house). Under the settlement, in its
## space.

const WALL_R := 112.0
const STREET := 6.0                ## m broad, the roads' streets
const LANE := 4.6                  ## the rings'
const RING := [51.0, 82.0]         ## m from the middle
## The rows of houses: [m from the middle to their fronts, facing in (1) or out (-1), share of places built on].
const ROWS := [[46.6, -1, 0.7], [55.2, 1, 0.9], [77.6, -1, 0.75], [86.2, 1, 0.7]]
const WALKERS := 13
const SEEN := 105.0                ## m from the hero: farther off nobody walks

var gates: Array[Dictionary] = []
var ups: Array = []                ## the ways up to the wall's walk (Fortress._way_up)
var houses: Array = []             ## as Settlement._houses
var town: Settlement
var _rects: Array[PackedVector2Array] = []
var _dirs: Array[Vector2] = []     ## the roads' ways out
var _lanes: Array[Vector2] = []    ## alleys from the market to the outer ring
var _nodes: Array[Vector3] = []    ## the streets' corners
var _next: Array = []              ## per corner the ones next to it
var _walks: Array = []             ## {v, at (corner), from, wait}
var _rng := RandomNumberGenerator.new()
var _tick := 0.0


static func rect(c: Vector2, yaw: float, w: float, d: float) -> PackedVector2Array:
	var x := Vector2(cos(yaw), -sin(yaw)) * w * 0.5
	var z := Vector2(sin(yaw), cos(yaw)) * d * 0.5
	return PackedVector2Array([c - x - z, c + x - z, c + x + z, c - x + z])


func _free(r: PackedVector2Array) -> bool:
	# (measured between their middles: from corner to corner, the far half of a road's long strip was
	# passed over, and houses stood on the street)
	for o in _rects:
		if ((r[0] + r[2]) * 0.5).distance_to((o[0] + o[2]) * 0.5) < (r[0].distance_to(r[2]) + o[0].distance_to(o[2])) * 0.5 and not Geometry2D.intersect_polygons(r, o).is_empty():
			return false
	return true


func build(st: Settlement, zone: Zone, seed: int, grime: float) -> void:
	name = "Town"
	town = st
	var terrain := st.ground
	_rng.seed = hash([seed, "town"])
	for a in Palisade.gate_angles(terrain, WALL_R):
		_dirs.append(Vector2(sin(a), cos(a)))
	# Streets nobody builds on: the roads' and three or four alleys between them.
	for d in _dirs:
		_rects.append(rect(d * 66.0, atan2(d.x, d.y), STREET + 1.6, 106.0))
	var turn := _rng.randf() * TAU
	for i in 7:
		var d := Vector2.from_angle(turn + TAU * i / 7.0)
		if _lanes.size() < 4 and _dirs.all(func(o): return absf(o.angle_to(d)) > 0.55) and absf(d.angle_to(Vector2(0, -1))) > 0.55:
			_lanes.append(d)
			_rects.append(rect(d * 50.0, atan2(d.x, d.y), LANE, 66.0))
	for sp: Array in st._houses:
		if sp[2] != null:
			_rects.append(rect(Vector2(sp[0].x, sp[0].z), float(sp[3]), float(sp[1]) + 0.8, float(sp[1]) * 0.95))
	_rects.append(rect(Vector2(0, -30), 0.0, 20.0, 15.0))
	var k := StoneKit.new(hash([seed, "walls"]))
	k.foot_dark = true
	var land := zone.type
	_great_houses(k, land)
	_rows(zone, seed, grime)
	_streets(k)
	Zone.breathe()
	# The wall.
	var s: Array = Fortress.STONE[land]
	var wall: String = (["field", "ashlar", "rubble"] as Array)[_rng.randi() % 3] if land == "grassland" else String(s[0])
	var round_ := land not in ["desert", "ancient"] and _rng.randf() < 0.6
	var o := {"wall": wall, "trim": s[1], "roof": (["slate", "tile"] as Array)[_rng.randi() % 2] if land == "grassland" else s[2], "h": 6.2, "thick": 1.9, "round": round_, "tr": 2.7, "th": 3.2,
		"spires": _rng.randf_range(0.2, 0.7) if land not in ["desert", "ancient"] else 0.0, "steps": 4, "gate_w": 7.0, "gate_roofs": land not in ["desert", "ancient"], "banner": true}
	o.pts = Fortress.round_outline(_rng, WALL_R, 15, _dirs, 15.0)
	o.gates = _dirs.map(func(d): return Fortress.gate_on(o.pts, d, 11.0))
	gates = Fortress.ring(k, o)
	ups = o.get("ups", [])
	# (on the settled ground's height; it is level out to the wall)
	position.y = terrain.height_at(0, 0)
	Zone.breathe()
	k.finish(self, TownHouse.LAND_OF[land], grime, _rng.randi() % 4)
	_market(terrain, zone, seed, grime)
	_people(terrain, zone, seed)


# --- the houses -----------------------------------------------------------------------------

func _rows(zone: Zone, seed: int, grime: float) -> void:
	var all: Array = zone.info.houses
	var order := all.duplicate()
	var last := ""
	for ri in ROWS.size():
		var row: Array = ROWS[ri]
		var a := _rng.randf() * TAU
		var until := a + TAU
		while a < until:
			if order.is_empty():
				order = all.duplicate()
			var pick := _rng.randi() % order.size()
			var h: String = order[pick]
			if h == last and order.size() > 1:
				pick = (pick + 1) % order.size()
				h = order[pick]
			var w := TownHouse.size_of(h)
			var front := TownHouse.front_of(h)
			var r: float = float(row[0]) + float(row[1]) * (front + _rng.randf_range(0.0, 0.9))
			var step := (w + 0.6) / r
			if _rng.randf() > float(row[2]) or TownHouse.is_chapel(h):
				a += step * _rng.randf_range(0.25, 0.7)
				order.remove_at(pick)
				continue
			var mid := a + step * 0.5
			var c := Vector2(sin(mid), cos(mid)) * r
			var yaw := mid + (PI if int(row[1]) == 1 else 0.0)
			var box := rect(c, yaw, w + 0.3, front * 2.0 + 0.4)
			if not _free(box):
				a += 1.5 / r
				continue
			_rects.append(box)
			order.remove_at(pick)
			last = h
			var p := Vector3(c.x, 0, c.y)
			var n := ZoneWorks.place(town, grime, h, town.ground, p, w, yaw)
			houses.append([p, w, n, yaw, h])
			a += step


## The church and the town hall, on the inner ring's street.
func _great_houses(k: StoneKit, land: String) -> void:
	var s: Array = Fortress.STONE[land]
	var flat := land in ["desert", "ancient"]
	var wall := String(s[0])
	var trim: String = s[1] if s[1] != "timber" else wall
	for what: String in ["church", "hall"]:
		var size := Vector2(25.0, 12.0) if what == "church" else Vector2(17.0, 11.0)
		for tries in 60:
			var a := _rng.randf() * TAU
			var c := Vector2(sin(a), cos(a)) * (RING[0] + LANE * 0.5 + 1.8 + size.y * 0.5 + (1.2 if what == "church" else 0.0))
			var box := rect(c, a + PI, size.x + 4.0, size.y + 1.5)
			if not _free(box):
				continue
			_rects.append(box)
			k.at = Transform3D(Basis(Vector3.UP, a + PI), Vector3(c.x, 0, c.y))
			if what == "church":
				_church(k, wall, trim, String(s[2]), size, flat)
			else:
				_hall(k, wall, trim, String(s[2]), size, flat)
			k.at = Transform3D.IDENTITY
			break


func _church(k: StoneKit, wall: String, trim: String, roof: String, s: Vector2, flat: bool) -> void:
	k.box(trim, Vector3(0, -1.5, 0), Vector3(s.x + 0.6, 1.9, s.y + 0.6))
	k.hall(wall, roof, s.x - 5.0, s.y, 7.2, 7.0 if not flat else 1.6, 0.5)
	for i in 5:
		var x := -s.x * 0.5 + 4.6 + (s.x - 7.4) * i / 4.0
		for z: float in [1.0, -1.0]:
			k.box(trim, Vector3(x, 0, z * (s.y * 0.5 + 0.4)), Vector3(0.8, 5.6, 1.0))
			if i < 4:
				k.window(Vector3(x + (s.x - 7.4) / 8.0, 2.3, z * s.y * 0.5), Vector3(0, 0, z), 1.15, 3.6, trim)
	# The tower at the one end, the door at its foot.
	var tx := -s.x * 0.5 + 0.8
	var o := {"wall": wall, "trim": trim, "roof": roof, "h": 8.0, "thick": 1.0, "th": 1.0}
	Fortress.tower(k, o, Vector3(tx, 0, 0), 3.4, 17.0, false, not flat, 0.0)
	k.door(Vector3(tx, 0.4, 3.45), Vector3(0, 0, 1), 1.9, 3.1, trim)
	for a: float in [0.0, PI * 0.5, -PI * 0.5, PI]:
		var d := Vector3(sin(a), 0, cos(a))
		k.window(Vector3(tx, 13.0, 0) + d * 3.4, d, 1.3, 2.4, trim, false, "dark")


func _hall(k: StoneKit, wall: String, trim: String, roof: String, s: Vector2, flat: bool) -> void:
	# An arcade below, the hall on it under a steep roof, a small clock turret.
	var z := s.y * 0.5
	k.box(trim, Vector3(0, -1.5, 0), Vector3(s.x + 0.5, 1.8, s.y + 0.5))
	k.box(wall, Vector3(0, 0, -1.4), Vector3(s.x, 3.7, s.y - 2.8))
	var was := k.at
	for i in 4:
		k.at = was * Transform3D(Basis(), Vector3(-s.x * 0.5 + s.x * (i + 0.5) / 4.0, 0, z))
		k.arch(trim, s.x / 4.0, 3.7, 0.7, 2.9, 3.0)
	k.at = was * Transform3D(Basis(), Vector3(0, 3.7, 0))
	k.hall("wall", roof, s.x + 0.5, s.y + 0.5, 3.7, 5.4 if not flat else 1.2, 0.6)
	for i in 6:
		var x := -s.x * 0.5 + s.x * (i + 0.5) / 6.0
		for zz: float in [1.0, -1.0]:
			k.window(Vector3(x, 1.0, zz * (z + 0.25)), Vector3(0, 0, zz), 1.0, 1.7, "timber")
		k.hard = false
		k.box("timber", Vector3(x + s.x / 12.0, 0, z + 0.28), Vector3(0.2, 3.7, 0.12), 0.0, 0.8)
		k.hard = true
	k.box("timber", Vector3(0, 0, z + 0.28), Vector3(s.x + 0.5, 0.25, 0.16), 0.0, 0.8, true)
	k.box("timber", Vector3(0, 3.4, z + 0.28), Vector3(s.x + 0.5, 0.25, 0.16), 0.0, 0.8, true)
	if not flat:
		k.box("board", Vector3(0, 8.4, 0), Vector3(2.0, 2.4, 2.0), 0.0, 0.8)
		k.window(Vector3(0, 9.3, 1.0), Vector3(0, 0, 1), 0.9, 0.9, "timber")
		k.spire(roof, Vector3(0, 10.8, 0), 1.35, 3.6, 4)
	k.at = was * Transform3D(Basis(), Vector3.ZERO)
	k.door(Vector3(0, 0.3, z - 2.78), Vector3(0, 0, 1), 1.8, 2.7, trim)
	k.at = was


# --- the streets ----------------------------------------------------------------------------

func _streets(k: StoneKit) -> void:
	k.hard = false
	# The market's round, the two rings, the roads through them and the alleys; each a little over
	# the other, so none flickers.
	var n := 40
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		for e: Array in [[0.0, 20.5, 0.030], [RING[0] - LANE * 0.5, RING[0] + LANE * 0.5, 0.036], [RING[1] - LANE * 0.5, RING[1] + LANE * 0.5, 0.036]]:
			var da := Vector2(sin(a), cos(a))
			var db := Vector2(sin(b), cos(b))
			var poly := PackedVector2Array([da * e[1], db * e[1]]) if e[0] == 0.0 else PackedVector2Array([da * e[0], da * e[1], db * e[1], db * e[0]])
			if e[0] == 0.0:
				poly.append(Vector2.ZERO)
			Castle.floor_(k, poly, e[2])
	for d in _dirs:
		for q in 12:
			Castle.floor_(k, rect(d * (18.0 + 8.3 * (q + 0.5)), atan2(d.x, d.y), STREET, 8.3), 0.042)
	for d in _lanes:
		for q in 8:
			Castle.floor_(k, rect(d * (18.0 + 8.0 * (q + 0.5)), atan2(d.x, d.y), 3.2, 8.0), 0.042)
	k.hard = true
	# The corners for the people to walk by.
	var ways: Array[Vector2] = _dirs + _lanes
	ways.sort_custom(func(x, y): return atan2(x.x, x.y) < atan2(y.x, y.y))
	var add := func(p: Vector2) -> int:
		_nodes.append(Vector3(p.x, 0, p.y))
		_next.append([])
		return _nodes.size() - 1
	var join := func(x: int, y: int) -> void:
		_next[x].append(y)
		_next[y].append(x)
	var rings := [[], []]
	for w in ways.size():
		var a := atan2(ways[w].x, ways[w].y)
		var b := atan2(ways[(w + 1) % ways.size()].x, ways[(w + 1) % ways.size()].y)
		if b <= a:
			b += TAU
		var steps := maxi(1, ceili((b - a) / 0.26))
		for ri in 2:
			for q in steps:
				var t := a + (b - a) * q / steps
				var id: int = add.call(Vector2(sin(t), cos(t)) * RING[ri])
				if q == 0:
					(rings[ri] as Array).append(id)
				elif true:
					join.call(id - 1, id)
			# (closed up below)
	# Each ring's pieces joined end to end, and the ways between them.
	for ri in 2:
		var ids: Array = rings[ri]
		for w in ids.size():
			var following: int = ids[(w + 1) % ids.size()]
			# the last corner of this piece: the one before the next ring's or piece's first
			var end: int = ids[w]
			while _next[end].any(func(x): return x == end + 1):
				end += 1
			join.call(end, following)
	for w in ways.size():
		join.call(rings[0][w], rings[1][w])
		var m: int = add.call(ways[w] * 17.5)
		join.call(m, rings[0][w])
		if ways[w] in _dirs:
			var g: int = add.call(ways[w] * 101.0)
			join.call(g, rings[1][w])


# --- the market and the people ---------------------------------------------------------------

const HAWKS := ["Apples! Sweet as sin and twice as cheap!", "Fresh bread! Still warm!", "Eels! Live eels! Mostly live eels!", "Best pots in the land! This one hardly leaks!",
	"Onions, turnips, and a very fine cabbage!", "Candles! Don't sit in the dark!", "Cheese! Strong enough to fight beside you!", "Ribbons, needles, good wool!"]
const BEGS := ["A copper, kind soul? Just the one.", "I was a soldier once. Look at me now.", "Spare a crust for an old fool?", "Bless you, traveller. Bless your boots, too. Nice boots."]
const PASS := ["Mind your step, the cobbles are slick.", "Did you see the prices on the market? Robbery.", "Lovely day for it.", "Out of the way, I'm late!", "They say the wall has never been taken.",
	"You're not from here, are you?", "My cousin lives by the south gate. Terrible draughts."]


func _market(terrain: Terrain, zone: Zone, seed: int, grime: float) -> void:
	var placed := 0
	var t0 := _rng.randf() * TAU
	for i in 40:
		if placed >= 5:
			break
		var a := t0 + TAU * i / 40.0
		var p := Vector3(sin(a), 0, cos(a)) * 19.5
		if Terrain.TOWN_KEEP.any(func(q): return Vector2(q[0] - p.x, q[1] - p.z).length() < float(q[2]) + 3.4) \
				or (_dirs + _lanes).any(func(d): return Vector2(p.x, p.z).distance_to(d * 19.5) < 5.4) or _rects.any(func(r): return Geometry2D.is_point_in_polygon(Vector2(p.x, p.z) * 1.1, r)) \
				or _stalls.any(func(q): return q.distance_to(p) < 6.5):
			continue
		_stalls.append(p)
		placed += 1
		Zone.breathe()
		ZoneWorks.place(town, grime, "res://assets/props/stall.glb", terrain, p, 3.6, a + PI)
		var v := _person(terrain, zone, p * 1.0 + Vector3(-p.z, 0, p.x).normalized() * 2.4 - p.normalized() * 0.6, seed + 500 + i)
		v.face = atan2(p.x, p.z)
		v.set_meta("says", HAWKS)
		town.add_child(v)


var _stalls: Array[Vector3] = []
var _talkers: Array[Villager] = []


func _person(terrain: Terrain, zone: Zone, at: Vector3, seed: int, look := {}) -> Villager:
	var v := Villager.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	v.look = look if not look.is_empty() else Villager.townsfolk_look(rng)
	v.setup("villager", at, terrain, false, seed)
	v.robed = zone.type in Villager.ROBED_LANDS
	_talkers.append(v)
	return v


func _people(terrain: Terrain, zone: Zone, seed: int) -> void:
	for i in WALKERS:
		Zone.breathe()
		var at := _rng.randi() % _nodes.size()
		var v := _person(terrain, zone, _nodes[at], seed + 600 + i)
		v.set_meta("says", PASS)
		v.wander = true
		_walk(v, at, _rng.randf_range(1.05, 1.5))
	# Two patrols of two, one behind the other.
	for i in 2:
		var at := _rng.randi() % _nodes.size()
		for q in 2:
			Zone.breathe()
			var v := _person(terrain, zone, _nodes[at] + Vector3(q * 1.3, 0, 0), seed + 640 + i * 2 + q, Settlement.GUARD_LOOKS.get(zone.type, Settlement.GUARD_LOOKS.grassland))
			v.wander = true
			_walk(v, at, 1.35)
			_walks[-1]["lead"] = _walks[-2].v if q == 1 else null
	# The beggars, where people come by.
	for i in 2:
		var d: Vector2 = _dirs[i % _dirs.size()] if not _dirs.is_empty() else Vector2(0, 1)
		var side := d.orthogonal() * (STREET * 0.5 + 0.5) * (1.0 if i == 0 else -1.0)
		var p := d * (100.0 if i == 0 else 40.0) + side
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed, "beggar", i])
		var v := _person(terrain, zone, Vector3(p.x, 0, p.y), seed + 660 + i, {"mh": "male", "dress": {"shirt": Color(0.34, 0.3, 0.25), "trousers": Color(0.27, 0.24, 0.2),
			"gear/cloth_cap": Color(0.25, 0.22, 0.18), "beard_full": Color(0.5, 0.47, 0.42)}})
		v.face = atan2(side.x, side.y)
		v.set_meta("says", BEGS)
		town.add_child(v)


func _walk(v: Villager, at: int, speed: float) -> void:
	v.stay_speed = speed
	v.stay = _nodes[at]
	town.add_child(v)
	_walks.append({"v": v, "at": at, "from": -1, "wait": _rng.randf() * 6.0, "lead": null})


var _say_at := 0.0

func _process(dt: float) -> void:
	_tick -= dt
	if _tick > 0.0:
		return
	_tick = 0.25
	var p := World.player
	if p == null or p.global_position.distance_to(global_position) > WALL_R + SEEN:
		return
	for w: Dictionary in _walks:
		var v: Villager = w.v
		if not is_instance_valid(v):
			continue
		if w.lead != null:
			# (the second of a patrol: a step behind the first)
			var l: Villager = w.lead
			var back := l.global_basis.z
			var q := l.position + Vector3(back.x, 0, back.z) * 1.7 + Vector3(back.z, 0, -back.x) * 0.5
			v.stay = q
			v.stay_face = l.rotation.y
			continue
		if Vector2(v.position.x - v.stay.x, v.position.z - v.stay.z).length() > 0.6:
			continue
		w.wait = float(w.wait) - 0.25
		if float(w.wait) > 0.0:
			continue
		# On to the next corner, back only at an end.
		var on: Array = (_next[w.at] as Array).filter(func(x): return x != w.from)
		if on.is_empty():
			on = _next[w.at]
		var to: int = on[_rng.randi() % on.size()]
		w.from = w.at
		w.at = to
		w.wait = 0.0 if _rng.randf() < 0.85 else _rng.randf_range(2.0, 8.0)
		var along := (_nodes[to] - _nodes[w.from]).normalized()
		v.stay = _nodes[to] + Vector3(-along.z, 0, along.x) * _rng.randf_range(0.5, 1.5)          # (keeping right)
		v.stay_face = atan2(-along.x, -along.z)
	# Now and then one of those near the hero has something to say.
	if Combatant.now() > _say_at and not p.stats.in_combat():
		for v in _talkers:
			if v.has_meta("says") and v.global_position.distance_to(p.global_position) < 5.0:
				_say_at = Combatant.now() + _rng.randf_range(9.0, 18.0)
				v.say((v.get_meta("says") as Array).pick_random())
				return
