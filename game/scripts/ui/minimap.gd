class_name Minimap
extends Control
## Map around the hero (north up, the hero in the middle), drawn from the loaded zones' data (no
## extra camera): rim, roads, lakes, settlement, shrines, crossings, nearby enemies and the
## hero's arrow. Neighbouring zones continue across the border.

const SIZE_PX := 276.0         ## (as wide as the quest list under it: Hud, sized for its font)
const SPAN := 260.0          ## m across the map

var player: Player
var _view: Control           ## the map square (clips what lies outside it)
var _center := Vector2.ZERO  ## the hero's position (x, z) this frame


func _ready() -> void:
	custom_minimum_size = Vector2(SIZE_PX, SIZE_PX)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = Control.new()
	_view.size = size
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_map)
	add_child(_view)


func _process(_dt: float) -> void:
	queue_redraw()
	_view.queue_redraw()


## World (x, z) -> map pixels.
func _w(world: Vector2) -> Vector2:
	return (world - _center) * (SIZE_PX / SPAN) + Vector2(SIZE_PX, SIZE_PX) / 2


func _draw() -> void:
	if player == null or World.zones == null:
		return
	if World.dungeon:
		draw_string(get_theme_default_font(), Vector2(4, SIZE_PX + 19), Dungeon.title(World.dungeon.kind), HORIZONTAL_ALIGNMENT_LEFT, SIZE_PX, 16, Color(1, 0.75, 0.45))
		return
	var z := World.zones.zone_at(World.view_pos())
	if z == null:
		return
	draw_string(get_theme_default_font(), Vector2(4, SIZE_PX + 19), z.zone_name, HORIZONTAL_ALIGNMENT_LEFT, SIZE_PX, 16, Color(1, 0.9, 0.6))


func _draw_map() -> void:
	if player == null or World.zones == null:
		return
	# Round the hero, or his Eye of Kilrog while he looks through it.
	var at := World.view_pos()
	_center = Vector2(at.x, at.z)
	var v := _view
	var k := SIZE_PX / SPAN
	v.draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE_PX, SIZE_PX)), Color(0.1, 0.1, 0.1, 0.8))
	if World.dungeon:
		_draw_dungeon(v)
		return
	var zones: Array = World.zones.zones.values()
	var need := _needed()
	for z: Zone in zones:
		if z.terrain == null:
			continue
		var o := Vector2(z.position.x, z.position.z)
		if o.distance_to(_center) > Terrain.SIZE + SPAN:
			continue
		var ground := Color(0.33, 0.45, 0.25, 0.85)
		match z.type:
			"north":
				ground = Color(0.8, 0.85, 0.9, 0.85)
			"desert", "ancient":
				ground = Color(0.8, 0.68, 0.45, 0.85)
			"mediterranean":
				ground = Color(0.5, 0.52, 0.32, 0.85)
			"unholy":
				ground = Color(0.28, 0.3, 0.24, 0.85)
			"undead":
				ground = Color(0.4, 0.4, 0.26, 0.85)
			"ocean":
				ground = Color(0.2, 0.4, 0.66, 0.95)
		# The whole zone (it was a 400 m square from the first, smaller zones: the rest of a
		# 1024 m zone showed as dark patches).
		v.draw_rect(Rect2(_w(o - Vector2(Terrain.HALF, Terrain.HALF)), Vector2(Terrain.SIZE, Terrain.SIZE) * k), ground)
		# The mountains, faint (the paths, rivers and dots stay what stands out).
		var mt := z.terrain.minimap_texture()
		if mt:
			v.draw_texture_rect(mt, Rect2(_w(o - Vector2(Terrain.HALF, Terrain.HALF)), Vector2(Terrain.SIZE, Terrain.SIZE) * k), false)
	for z: Zone in zones:
		if z.terrain == null:
			continue
		var o := Vector2(z.position.x, z.position.z)
		if o.distance_to(_center) > Terrain.SIZE + SPAN:
			continue
		var t := z.terrain
		for rg in t.ridges:
			var rp := PackedVector2Array()
			for q in rg.pts:
				rp.append(_w(o + q))
			v.draw_polyline(rp, Color(0.36, 0.33, 0.3, 0.9), maxf(3.0, float(rg.width) * 1.1 * k))
		if not t.volcano.is_empty():
			v.draw_circle(_w(o + t.volcano.center), float(t.volcano.radius) * 0.8 * k, Color(0.3, 0.26, 0.24, 0.95))
			v.draw_circle(_w(o + t.volcano.center), maxf(3.0, float(t.volcano.crater) * k), Color(1.0, 0.45, 0.1))
		for rv in t.rivers:
			var wp := PackedVector2Array()
			for q in rv.pts:
				wp.append(_w(o + q))
			v.draw_polyline(wp, Color(0.75, 0.85, 0.95) if t.frozen else Color(0.25, 0.45, 0.7), maxf(2.0, float(rv.width) * 2.0 * k))
		for side in 4:
			var bd := t.borders[side]
			if bd == null or bd.kind != ZoneBorder.Kind.RIVER:
				continue
			var bp := PackedVector2Array()
			for a in range(0, Terrain.N, 6):
				var s := -Terrain.HALF + a * Terrain.STEP
				var p := t.border_point(side, s, bd.cen[a])
				if bd.wid[a] > 0.0 and (t.sea_distance(p.x, p.y) > 0.0):
					bp.append(_w(o + p))
			if bp.size() > 1:
				v.draw_polyline(bp, Color(0.22, 0.42, 0.68), maxf(3.0, 26.0 * k))
		for l in t.corner_lakes:
			v.draw_circle(_w(o + l.center), float(l.radius) * k, Color(0.22, 0.42, 0.68))
		for l in t.lakes:
			v.draw_circle(_w(o + l.center), float(l.radius) * k, Color(0.75, 0.85, 0.95) if t.frozen else Color(0.25, 0.45, 0.7))
		for road in t.roads:
			var pts := PackedVector2Array()
			for q in road:
				pts.append(_w(o + q))
			v.draw_polyline(pts, Color(0.42, 0.43, 0.46) if z.type == "north" else Color(0.55, 0.42, 0.3), 2.0)
		for c in t.crossings:
			v.draw_circle(_w(o + c), 4.0, Color(1, 0.9, 0.5))
		if t.ocean:
			continue                           # (the sea: no town)
		for s: Dictionary in t.sites:
			_site(v, o, s, k)
		for st: Settlement in z.settlements:
			var so := o + Vector2(st.position.x, st.position.z)
			v.draw_rect(Rect2(_w(so + Vector2(-12, -38)), Vector2(14, 14) * k), Color(0.95, 0.85, 0.6))     # inn
			_name_at(v, _w(so + Vector2(0, -st.radius - 5.0)), st.town_name, Color(1, 0.92, 0.7))
		for ch in z.chests:
			if not ch.is_inside_tree():
				continue                      # a zone still being attached (ZoneManager)
			var cw := Vector2(ch.global_position.x, ch.global_position.z)
			if not ch.opened and cw.distance_to(_center) < 40.0:
				v.draw_rect(Rect2(_w(cw) - Vector2(3, 3), Vector2(6, 6)), Color(1, 0.8, 0.2))
		for c in z.graveyards:
			var gm := _w(o + Vector2(c.x, c.z))
			v.draw_line(gm + Vector2(0, -5), gm + Vector2(0, 5), Color(0.75, 0.75, 0.72), 2.0)
			v.draw_line(gm + Vector2(-3.5, -1.5), gm + Vector2(3.5, -1.5), Color(0.75, 0.75, 0.72), 2.0)
		for c in z.landmarks:
			var m := _w(o + Vector2(c.x, c.z))
			v.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -6), m + Vector2(6, 4), m + Vector2(-6, 4)]), Color(0.9, 0.78, 0.5))
		for s in Settlement.shrine_spots(t):
			v.draw_circle(_w(o + Vector2(s.x, s.z)), 3.0, Color(0.5, 0.75, 1.0))
		for e in z.enemies:
			if not e.is_inside_tree() or e.stats.dead or not e.visible:
				continue
			var ew := Vector2(e.global_position.x, e.global_position.z)
			if _wanted(e, need):
				if ew.distance_to(_center) < QUEST_SEEN or e.champion != "":
					_quest_dot(v, _w(ew), e, need)
			elif e.data.get("worm", false):
				# The sandworm, out of the sand: a ring of jaws.
				v.draw_circle(_w(ew), 7.0, Color(0, 0, 0))
				v.draw_circle(_w(ew), 5.5, Color(0.85, 0.5, 0.15))
				v.draw_circle(_w(ew), 2.8, Color(0.15, 0.03, 0.02))
			elif e.data.get("dragon", false):
				# A dragon: a big dark-red mark with a black heart, to be gone round.
				v.draw_circle(_w(ew), 7.0, Color(0, 0, 0))
				v.draw_circle(_w(ew), 5.5, Color(0.75, 0.05, 0.12))
				v.draw_circle(_w(ew), 2.0, Color(0, 0, 0))
			elif e.champion != "":
				v.draw_circle(_w(ew), 5.0, Color(0, 0, 0))
				v.draw_circle(_w(ew), 3.5, Color(1, 0.55, 0.1))
			elif ew.distance_to(_center) < 120.0:
				_mob_dot(v, _w(ew), e)
	# Dungeon entrances near by; on a lair quest the way to it (an arrow at the rim when it is
	# off the map).
	var lairs := {}                         # a quest's dungeon (world x, z) -> its colour
	for q in player.quests.active:
		if q.has("lair") and int(q.have) < int(q.need):
			var qz: Zone = null
			for z: Zone in zones:
				if Quests.key_of(z.cell) == q.zone:
					qz = z
			if qz and int(q.lair) < qz.dungeons.size():
				var dp: Vector3 = qz.dungeons[int(q.lair)].pos
				lairs[Vector2(qz.position.x + dp.x, qz.position.z + dp.z)] = player.quests.color_of(q)
	for z: Zone in zones:
		for dg in z.dungeons:
			var dw := Vector2(z.position.x + dg.pos.x, z.position.z + dg.pos.z)
			if dw.distance_to(_center) < 150.0 or lairs.has(dw):
				_cave_mark(v, _w(dw), lairs.get(dw))
	_rim_taken.clear()
	# The way to this zone's town (its plaza), in the inn's colour, under the quests' arrows.
	var here := World.zones.zone_at(World.view_pos())
	if here and not here.terrain.ocean:
		var hub := here.terrain.hub()
		_rim_arrow(v, Vector2(here.position.x + hub.x, here.position.z + hub.y), Color(0.95, 0.85, 0.6))
	# The quests' arrows, each in its quest's own colour (Quests.color_of), as its name in the
	# tracker.
	for to: Vector2 in lairs:
		_rim_arrow(v, to, lairs[to])
	# A champion a quest wants: an arrow the same way.
	if not need.champions.is_empty():
		for z: Zone in zones:
			for e in z.enemies:
				if e.champion != "" and need.champions.has(Quests.champion_key(e)) and e.is_inside_tree() and not e.stats.dead:
					_rim_arrow(v, Vector2(e.global_position.x, e.global_position.z), player.quests.color_of(need.champions[Quests.champion_key(e)]))
	# The side quests' places (SideQuests: "goal"): a diamond there, an arrow at the rim
	# while it is off the map.
	for q in player.quests.active:
		if q.has("goal") and Quests.has_way(q):
			var qc := player.quests.color_of(q)
			var gw := Vector2(float(q.goal[0]), float(q.goal[1]))
			var marks: Array[Vector2] = [gw]
			if q.get("do", "") == "fetch" and int(q.have) < int(q.need):
				for z: Zone in zones:                      # (things to gather: each where it lies)
					if z.tale and Quests.key_of(z.cell) == String(q.zone) and not z.tale.pieces().is_empty():
						marks = z.tale.pieces()
			for mk in marks:
				var gm := _w(mk)
				var dia := PackedVector2Array([gm + Vector2(0, -6), gm + Vector2(5, 0), gm + Vector2(0, 6), gm + Vector2(-5, 0)])
				v.draw_colored_polygon(dia, qc)
				v.draw_polyline(dia + PackedVector2Array([dia[0]]), Color(0, 0, 0, 0.8), 1.5)
			_rim_arrow(v, gw, qc)
	# The hero in the middle: an arrow in the facing direction (-Z forward).
	var p := Vector2(SIZE_PX, SIZE_PX) / 2
	var yaw := player._steered().rotation.y
	var f := Vector2(-sin(yaw), -cos(yaw))
	var r := Vector2(-f.y, f.x)
	v.draw_colored_polygon(PackedVector2Array([p + f * 8.0, p - f * 5.0 + r * 5.0, p - f * 5.0 - r * 5.0]), Color(1, 1, 1))
	v.draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE_PX, SIZE_PX)), Color(0.55, 0.45, 0.3), false, 2.0)


## A common mob: red while it chases, orange when idle but hostile, yellow when neutral (only
## defends itself, like its yellow nameplate). An opaque black rim keeps the yellow readable on
## the desert's sand and the North's snow.
func _mob_dot(v: Control, m: Vector2, e: Enemy) -> void:
	var c := Color(0.95, 0.42, 0.05)
	if e.controller != null:
		c = Color(0.3, 0.9, 0.35)               # on the hero's side (a pet, Mind Control)
	elif e.state == Enemy.State.CHASE:
		c = Color(1, 0.2, 0.18)
	elif e.data.behavior == "defensive":
		c = Color(1, 0.93, 0.1)
	v.draw_circle(m, 3.2, Color(0, 0, 0, 0.95))
	v.draw_circle(m, 2.1, c)


## A settlement's outline: a village's palisade, a town's and a castle's walls (a villain's in red).
func _site(v: Control, o: Vector2, s: Dictionary, k: float) -> void:
	var at: Vector2 = o + s.pos
	var col := Color(0.62, 0.45, 0.28) if s.kind == "village" else Color(0.72, 0.72, 0.74)
	if not s.friendly:
		col = Color(0.8, 0.32, 0.25)
	if s.kind == "castle" and s.has("plan"):
		var pts := PackedVector2Array()
		for q: Vector2 in s.plan.pts:
			pts.append(_w(at + q))
		if pts.size() > 2:
			v.draw_colored_polygon(pts, Color(col, 0.22))
			pts.append(pts[0])
			v.draw_polyline(pts, col, 3.0)
		return
	var r := float(s.r)
	v.draw_circle(_w(at), r * k, Color(0.45, 0.38, 0.28, 0.25 if s.kind == "village" else 0.45))
	v.draw_arc(_w(at), r * k, 0.0, TAU, 40, col, 2.0 if s.kind == "village" else 3.5)


func _name_at(v: Control, at: Vector2, text: String, c: Color) -> void:
	var fnt := get_theme_default_font()
	var w := fnt.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	v.draw_string_outline(fnt, at - Vector2(w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.8))
	v.draw_string(fnt, at - Vector2(w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)


var _rim_taken: Array[Vector2] = []    ## where this drawing's arrows are


## The way to something off the map (world x, z): an arrow at the rim pointing at it (nothing
## while it is on the map: its own mark shows it). Where another one points the same way it
## stands behind it, further in, so that both are seen.
func _rim_arrow(v: Control, world: Vector2, c: Color) -> void:
	var rel := _w(world) - Vector2(SIZE_PX, SIZE_PX) / 2
	var edge := SIZE_PX / 2 - 12.0
	if maxf(absf(rel.x), absf(rel.y)) <= edge:
		return
	var dir := rel.normalized()
	var at := Vector2(SIZE_PX, SIZE_PX) / 2 + rel * (edge / maxf(absf(rel.x), absf(rel.y)))
	for k in 6:
		if not _rim_taken.any(func(o): return o.distance_to(at) < 12.0):
			break
		at -= dir * 13.0
	_rim_taken.append(at)
	var side := Vector2(-dir.y, dir.x)
	var tri := PackedVector2Array([at + dir * 9.0, at - dir * 6.0 + side * 7.0, at - dir * 6.0 - side * 7.0])
	v.draw_colored_polygon(tri, c)
	v.draw_polyline(tri + PackedVector2Array([tri[0]]), Color(0, 0, 0, 0.8), 1.5)


## A dungeon entrance: a dark arch on a stone mound (`quest`: rimmed in the quest's colour, null for none).
func _cave_mark(v: Control, m: Vector2, quest: Variant) -> void:
	v.draw_circle(m, 7.5 if quest != null else 6.0, quest if quest != null else Color(0.55, 0.5, 0.45))
	v.draw_circle(m, 5.0 if quest != null else 4.2, Color(0.35, 0.3, 0.26))
	v.draw_colored_polygon(PackedVector2Array([m + Vector2(-2.5, 3), m + Vector2(-2.5, -0.5), m + Vector2(0, -3), m + Vector2(2.5, -0.5), m + Vector2(2.5, 3)]), Color(0.03, 0.03, 0.03))


## A rectangle from a to b down its middle, `half` wide either side (dungeon-local metres; `w`
## maps them onto the map).
func _box(v: Control, w: Callable, a: Vector2, b: Vector2, half: float, col: Color) -> void:
	var n := (b - a).normalized().orthogonal() * half
	v.draw_colored_polygon(PackedVector2Array([w.call(a + n), w.call(b + n), w.call(b - n), w.call(a - n)]), col)


## Inside a dungeon: its tunnels and caves (north up, the hero in the middle), the daylight at
## the start, unopened chests, monsters and bosses.
func _draw_dungeon(v: Control) -> void:
	var dg := World.dungeon
	var o := Vector2(dg.global_position.x, dg.global_position.z)
	var k := SIZE_PX / SPAN * 2.0                 # twice as close as outside (the lair is small)
	var w := func(q: Vector2) -> Vector2: return (o + q - _center) * k + Vector2(SIZE_PX, SIZE_PX) / 2
	var rock := Color(0.42, 0.33, 0.24)
	# The Labyrinth: only where the hero has been (a way half drawn into what he hasn't seen).
	var fog: bool = dg.plan.get("maze", false)
	for t in dg.plan.tunnels:
		var tp: Array = t.pts
		var tr: float = float(t.r[0]) if t.has("r") else Dungeon.TUNNEL_R
		if fog and int(t.nodes[0]) >= 0:
			var sa := dg.seen.has(int(t.nodes[0]))
			var sb := dg.seen.has(int(t.nodes[1]))
			if not sa and not sb:
				continue
			if not (sa and sb):
				var a: Vector2 = tp[0] if sa else tp[1]
				tp = [a, a.lerp(tp[1] if sa else tp[0], 0.5)]
		if t.get("box", false):
			# The Necropolis's galleries: square, each leg past its corners by its half-width.
			for i in tp.size() - 1:
				var u: Vector2 = ((tp[i + 1] as Vector2) - tp[i]).normalized()
				var br := minf(float(t.r[i]), float(t.r[i + 1]))
				_box(v, w, (tp[i] as Vector2) - u * br, (tp[i + 1] as Vector2) + u * br, br, rock)
			continue
		var pts := PackedVector2Array()
		for q: Vector2 in tp:
			pts.append(w.call(q))
		v.draw_polyline(pts, rock, tr * 2.0 * k)
		for q in pts:
			v.draw_circle(q, tr * k, rock)
	for c in dg.plan.caves:
		if fog and not dg.seen.has(int(c.node)):
			continue
		if c.has("half"):
			var along: Vector2 = (c.dir as Vector2) * float(c.half.y)
			_box(v, w, (c.c as Vector2) - along, (c.c as Vector2) + along, float(c.half.x), rock)
			continue
		v.draw_circle(w.call(c.c), float(c.r) * k, rock)
	if dg.thread and dg.thread.points.size() > 1:
		var tl := PackedVector2Array()
		for q: Vector3 in dg.thread.points:
			tl.append(w.call(Vector2(q.x, q.z)))
		v.draw_polyline(tl, Color(0.85, 0.1, 0.08), 1.5)
	v.draw_circle(w.call(Vector2(0, 2.0)), 5.0, Color(0.8, 0.88, 1.0))
	for ch in dg.chests:
		if fog and not dg.seen.has(_nearest_node(dg, Vector2(ch.position.x, ch.position.z))):
			continue
		if not ch.opened:
			var cm: Vector2 = w.call(Vector2(ch.position.x, ch.position.z))
			v.draw_rect(Rect2(cm - Vector2(3.5, 3.5), Vector2(7, 7)), Color(1, 0.8, 0.2))
	var need := _needed()
	for e in dg.enemies:
		if not is_instance_valid(e) or e.stats.dead:
			continue
		if fog and e.state != Enemy.State.CHASE and not dg.seen.has(_nearest_node(dg, Vector2(e.position.x, e.position.z))):
			continue
		var em: Vector2 = w.call(Vector2(e.position.x, e.position.z))
		if _wanted(e, need):
			_quest_dot(v, em, e, need)
		elif e.rank == "boss":
			v.draw_circle(em, 5.5, Color(0, 0, 0))
			v.draw_circle(em, 4.0, Color(0.85, 0.25, 0.6))
		else:
			_mob_dot(v, em, e)
	var p := Vector2(SIZE_PX, SIZE_PX) / 2
	var yaw := player._steered().rotation.y
	var f := Vector2(-sin(yaw), -cos(yaw))
	var r := Vector2(-f.y, f.x)
	v.draw_colored_polygon(PackedVector2Array([p + f * 8.0, p - f * 5.0 + r * 5.0, p - f * 5.0 - r * 5.0]), Color(1, 1, 1))
	v.draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE_PX, SIZE_PX)), Color(0.55, 0.45, 0.3), false, 2.0)


## The Labyrinth's plan node nearest a dungeon-local point (the map's fog).
static func _nearest_node(dg: Dungeon, q: Vector2) -> int:
	var best := -1
	var bd := 1e9
	for i in dg.plan.nodes.size():
		var d := q.distance_squared_to(dg.plan.nodes[i])
		if d < bd:
			bd = d
			best = i
	return best


## Quest targets (enemies a quest still needs) are seen from further off on the map, in their
## quest's colour (Quests.color_of).
const QUEST_SEEN := 180.0


## What the active quests still need: {kinds, champions, tags, lair}: kinds, champions and
## tags -> their quest, lair (its bosses count) a quest too, null for none.
func _needed() -> Dictionary:
	var kinds := {}
	var champs := {}
	var lair: Variant = null
	var tags := {}
	for q in player.quests.active:
		if int(q.have) >= int(q.need):
			continue
		if q.get("do", "") == "fetch":
			continue                              # (its guards don't count: only the things are marked)
		if q.get("king", false):
			lair = q                              # (the story's: a dungeon's king)
		elif q.has("tag"):
			tags[String(q.tag)] = q               # (a side quest's own enemies: Enemy.quest_tag)
		elif q.has("champion"):
			champs["%s|%s" % [q.zone, q.champion]] = q          # (Quests.champion_key)
		elif q.has("lair"):
			lair = q
		else:
			if not kinds.has(String(q.kind)):
				kinds[String(q.kind)] = q
	return {"kinds": kinds, "champions": champs, "lair": lair, "tags": tags}


func _wanted(e: Enemy, need: Dictionary) -> bool:
	if e.data.get("dragon", false):
		return false                     # (no quest on a dragon: its own mark)
	if e.quest_tag != "":
		return need.tags.has(e.quest_tag)
	if e.rank == "boss":
		return need.lair != null
	if e.champion != "":
		return need.champions.has(Quests.champion_key(e))
	return need.kinds.has(e.kind)


## A quest target: in its quest's colour with a dark rim, bigger for champions and bosses; red inside while it
## fights the hero.
func _quest_dot(v: Control, m: Vector2, e: Enemy, need: Dictionary) -> void:
	var q: Variant = null
	if e.quest_tag != "":
		q = need.tags.get(e.quest_tag)
	elif e.rank == "boss":
		q = need.lair
	elif e.champion != "":
		q = need.champions.get(Quests.champion_key(e))
	else:
		q = need.kinds.get(e.kind)
	var c := player.quests.color_of(q) if q != null else Quests.CHAMPION_COLOR
	var big := e.champion != "" or e.rank == "boss"
	v.draw_circle(m, 5.5 if big else 3.6, Color(0, 0, 0, 0.8))
	v.draw_circle(m, 4.2 if big else 2.6, c)
	if e.state == Enemy.State.CHASE:
		v.draw_circle(m, 2.2 if big else 1.3, Color(1, 0.25, 0.2))
