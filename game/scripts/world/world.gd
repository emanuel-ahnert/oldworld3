class_name World
extends RefCounted
## Shared references between hero, enemies and HUD (one world at a time).

static var player: Player
static var zones: ZoneManager
static var view_range := 160.0
static var fog_end := 0.0     ## > 0: the world ends in thick fog at this distance (Low quality)
static var root: Node3D
static var enemies: Array[Enemy] = []     ## the monsters around the hero (a dungeon's while he is in one)
static var dungeon: Dungeon                ## the dungeon the hero is in (design/dungeons.md), or null
static var smokes: Array[Dictionary] = []    ## {pos: Vector3, radius: float, until: float, node}
static var _live: Array = []         ## the combat texts still on screen, oldest first (_spread_texts)


## Floating combat text above a position (damage numbers, "Miss", XP). With `follow` it rises
## relative to that character, so it stays with them when they (or the camera) move instead of
## being left behind in the world.
## Floating combat text. sticky (crits, like WoW): it pops in large, shrinks back and stays put
## for a moment before it rises and fades.
## Fills a MultiMesh (TRANSFORM_3D, instance_count already set) in one go: its transforms
## (and colours, custom data if it uses them) as one buffer. Set one instance at a time, each was
## a call into the RenderingServer, and from the zone-building thread each was queued and run on
## the main thread: thousands of them per zone, frames of 100+ ms while a zone was built.
static func mm_fill(mm: MultiMesh, xf: Array, colors: Array = [], custom: Array = []) -> void:
	var stride := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	var buf := PackedFloat32Array()
	buf.resize(xf.size() * stride)
	var j := 0
	for k in xf.size():
		var t: Transform3D = xf[k]
		var b := t.basis
		buf[j] = b.x.x; buf[j + 1] = b.y.x; buf[j + 2] = b.z.x; buf[j + 3] = t.origin.x
		buf[j + 4] = b.x.y; buf[j + 5] = b.y.y; buf[j + 6] = b.z.y; buf[j + 7] = t.origin.y
		buf[j + 8] = b.x.z; buf[j + 9] = b.y.z; buf[j + 10] = b.z.z; buf[j + 11] = t.origin.z
		j += 12
		if mm.use_colors:
			var c: Color = colors[k]
			buf[j] = c.r; buf[j + 1] = c.g; buf[j + 2] = c.b; buf[j + 3] = c.a
			j += 4
		if mm.use_custom_data:
			var d: Color = custom[k]
			buf[j] = d.r; buf[j + 1] = d.g; buf[j + 2] = d.b; buf[j + 3] = d.a
			j += 4
	mm.buffer = buf


## The diagnostics flags (--hitch-log, --zone-timing) on the command line, after the bare `--`
## or not: without it Godot keeps them for itself (OS.get_cmdline_args) and the game never saw them.
static func diag_flag(flag: String) -> bool:
	return OS.get_cmdline_user_args().has(flag) or OS.get_cmdline_args().has(flag)


## Where combat text over a unit starts: just over an enemy's name plate (Enemy.text_point),
## else 2 m up (the hero).
static func text_point(n: Node3D) -> Vector3:
	if n.has_method("text_point"):
		return n.text_point()
	return n.global_position + Vector3(0, 2.0, 0)


static func float_text(pos: Vector3, text: String, color: Color, size := 48, follow: Node3D = null, sticky := false) -> void:
	if root == null:
		return
	if follow and not sticky and _is_status(text):
		_status_text(pos, text, color, size, follow)
		return
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.font_size = size
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true                 # the same size near or far (far ranged hits stay readable)
	l.pixel_size = 0.0012               # (= the old 0.0072 at the default 6 m camera distance)
	l.render_priority = 3               # (over light lying on the ground: Consecration; under the plates' names)
	l.outline_render_priority = 2
	root.add_child(l)
	var start := pos
	var hold := 0.7 if sticky else 0.0
	# (the hero's own in a lane to his left: his target stands ahead of him, behind it on the screen)
	l.offset.x = randf_range(-0.12, 0.12) * size - (size * 2.2 if follow == player and player != null else 0.0)
	_add_text(l, follow)
	var offset := start - follow.global_position if follow else Vector3.ZERO
	l.global_position = start
	var tw := l.create_tween()
	l.set_meta("tween", tw)
	tw.set_parallel(true)
	if sticky:
		l.render_priority = 6                       # over the other numbers
		l.outline_render_priority = 5
		l.scale = Vector3.ONE * 1.9
		tw.tween_property(l, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# The unit by a weak reference: a freed one captured as itself made Godot log "Lambda capture
	# was freed" every frame of the flight (a monster gone while its numbers rose: 1200 a session).
	var wf: WeakRef = weakref(follow) if follow else null
	tw.tween_method(func(k: float) -> void:
		var base := start
		var f: Node3D = wf.get_ref() if wf else null
		if f and f.is_inside_tree():
			base = f.global_position + offset
		l.global_position = base + Vector3(0, _rise(k * (1.1 + hold), hold), 0), 0.0, 1.0, 1.1 + hold)
	tw.tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.4 + hold)
	tw.chain().tween_callback(l.queue_free)


## Every walking body's safe_margin (m). The engine's 1 mm is as fine as a coordinate gets 9 km from the
## origin: rounded into what it touched, a body was refused every move, away from it too (pressed
## against boulders in 175 of 720 tries; from 6 mm on never; main.gd --rock-test).
const BODY_MARGIN := 0.01

## Many small hits of one kind on a unit in one number, "54 (3)": the damage added up and how
## many hits (Retribution Aura's: every blow given and taken had a number of its own). It stays
## over the unit GROUP_WAIT s after the last hit, then rises and fades; after GROUP_LONG s in all a
## new one begins.
const GROUP_WAIT := 2.5
const GROUP_LONG := 6.0
static var _groups := {}             ## [unit's instance id, kind] -> its label


static func group_text(pos: Vector3, amount: int, kind: String, color: Color, size: int, follow: Node3D) -> void:
	if root == null:
		return
	var key := [follow.get_instance_id(), kind]
	var now := Combatant.now()
	var l: Label3D = null
	var had: Variant = _groups.get(key)
	if is_instance_valid(had) and not had.is_queued_for_deletion() and now < float(had.get_meta("until")):
		l = had
		(l.get_meta("tween") as Tween).kill()
		l.modulate.a = 1.0
	else:
		for k in _groups.keys():
			if not is_instance_valid(_groups[k]):
				_groups.erase(k)
		l = Label3D.new()
		l.font_size = size
		l.outline_size = 10
		l.outline_modulate = Color(0, 0, 0, 0.8)
		l.modulate = color
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = true
		l.pixel_size = 0.0012
		l.render_priority = 3
		l.outline_render_priority = 2
		root.add_child(l)
		l.offset.x = size * 1.5                       # (beside the blows' own numbers)
		l.set_meta("off", pos - follow.global_position)
		l.set_meta("sum", 0)
		l.set_meta("hits", 0)
		l.set_meta("since", now)
		l.global_position = pos
		_groups[key] = l
		_add_text(l, null)
	l.set_meta("sum", int(l.get_meta("sum")) + amount)
	l.set_meta("hits", int(l.get_meta("hits")) + 1)
	l.text = str(l.get_meta("sum")) if int(l.get_meta("hits")) == 1 else "%d (%d)" % [l.get_meta("sum"), l.get_meta("hits")]
	var wait := clampf(GROUP_LONG - (now - float(l.get_meta("since"))), 0.6, GROUP_WAIT)
	l.set_meta("until", now + wait)
	var wf: WeakRef = weakref(follow)                 # (weak: see float_text)
	var off: Vector3 = l.get_meta("off")
	var life := wait + 1.1
	l.scale = Vector3.ONE * 1.25                      # (a small jump at every hit)
	var tw := l.create_tween()
	l.set_meta("tween", tw)
	tw.set_parallel(true)
	tw.tween_property(l, "scale", Vector3.ONE, 0.12)
	tw.tween_method(func(k: float) -> void:
		var f: Node3D = wf.get_ref()
		var at := f.global_position + off if f and f.is_inside_tree() else pos
		l.global_position = at + Vector3(0, _rise(k * life, wait), 0), 0.0, 1.0, life)
	tw.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(wait + 0.4)
	tw.chain().tween_callback(l.queue_free)


## Words (Dodge, Immune, +25 XP, Mesmerized...) rather than numbers: they stack (_status_text).
static func _is_status(text: String) -> bool:
	for c in text:
		if (c >= "a" and c <= "z") or (c >= "A" and c <= "Z"):
			return true
	return false


## A unit's status words in a stack of their own, a little over where its numbers start:
## each new one appears at the bottom and pushes the others up (_spread_texts); no more than
## STATUS_MAX at once (the oldest fades out at once). They don't rise by themselves.
const STATUS_MAX := 3
const STATUS_LIFE := 1.8
static var _stacks := {}             ## a unit's instance id -> its status labels, oldest first


static func _status_text(pos: Vector3, text: String, color: Color, size: int, follow: Node3D) -> void:
	var key := follow.get_instance_id()
	var stack: Array = (_stacks.get(key, []) as Array).filter(func(x): return is_instance_valid(x) and x.is_inside_tree() and not x.get_meta("going", false))
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.font_size = size
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0012
	l.render_priority = 6
	l.outline_render_priority = 5
	root.add_child(l)
	var base := pos + Vector3(0, 0.2, 0)
	var off := base - follow.global_position
	l.global_position = base
	stack.append(l)
	while stack.size() > STATUS_MAX:
		var old: Label3D = stack.pop_front()
		old.set_meta("going", true)
		var ft := old.create_tween()
		ft.tween_property(old, "modulate:a", 0.0, 0.15)
		ft.tween_callback(old.queue_free)
	_stacks[key] = stack
	_add_text(l, null)
	l.scale = Vector3.ONE * 1.3
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var wf: WeakRef = weakref(follow)          # (weak: see float_text)
	tw.tween_method(func(_k: float) -> void:
		var f: Node3D = wf.get_ref()
		if f and f.is_inside_tree():
			l.global_position = f.global_position + off, 0.0, 1.0, STATUS_LIFE)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(STATUS_LIFE - 0.5)
	tw.chain().tween_callback(l.queue_free)


## How high (m) a combat text has risen `age` s after it appeared (a crit holds `hold` s first).
static func _rise(age: float, hold: float) -> float:
	return 1.4 * clampf((age - hold) / 1.1, 0.0, 1.0)


## Combat texts never lie on each other for long: a new one keeps its place, and whatever it
## touches is pushed up, quickly, and what that touches in turn, other units' texts too (the
## screen counts, not the unit). Many blows at once push the older numbers up all the faster.
const PUSH_RATE := 32.0              ## 1/s: how fast a text catches up with where it is pushed to
const NUMBERS_MAX := 7               ## numbers over one unit at once: past it the oldest fades out at once


static func _add_text(l: Label3D, unit: Node3D) -> void:
	_live = _live.filter(func(x): return is_instance_valid(x) and x.is_inside_tree())
	l.set_meta("want", 0.0)          # label px pushed up (its offset.y follows)
	if unit:
		var id := unit.get_instance_id()
		l.set_meta("unit", id)
		var mine := _live.filter(func(x): return x.get_meta("unit", 0) == id and not x.get_meta("going", false))
		if mine.size() >= NUMBERS_MAX:
			var old: Label3D = mine[0]
			old.set_meta("going", true)
			(old.get_meta("tween") as Tween).kill()
			var ft := old.create_tween()
			ft.tween_property(old, "modulate:a", 0.0, 0.15)
			ft.tween_callback(old.queue_free)
	_live.append(l)
	var tree := root.get_tree()
	if tree and not tree.process_frame.is_connected(_spread_texts):
		tree.process_frame.connect(_spread_texts)


static func _spread_texts() -> void:
	if _live.is_empty() or not is_instance_valid(root) or not root.is_inside_tree():
		return
	var cam := root.get_viewport().get_camera_3d()
	if cam == null:
		return
	var k := 0.0012 * root.get_viewport().get_visible_rect().size.y / (2.0 * tan(deg_to_rad(cam.fov) * 0.5))      # screen px per label px
	# From the bottom of the screen up, at a height the newest first: [row, age, label, centre, half size].
	var order: Array = []
	for i in _live.size():
		var l: Variant = _live[i]
		if not is_instance_valid(l) or not l.is_inside_tree() or l.is_queued_for_deletion() or l.get_meta("going", false) \
				or l.modulate.a < 0.1 or cam.is_position_behind(l.global_position):
			continue
		var c := cam.unproject_position(l.global_position) + Vector2(l.offset.x, -float(l.get_meta("want", 0.0))) * k
		order.append([-floori(c.y / 10.0), _live.size() - i, l, c, Vector2(l.text.length() * l.font_size * 0.3 + 6.0, l.font_size * 0.44) * k])
	order.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var push := 1.0 - exp(-PUSH_RATE * root.get_process_delta_time())
	for i in order.size():
		var o: Array = order[i]
		var c: Vector2 = o[3]
		var half: Vector2 = o[4]
		var again := true
		while again:                     # (up over one, it may touch the next; only ever up, so it ends)
			again = false
			for j in i:
				var pc: Vector2 = order[j][3]
				var ph: Vector2 = order[j][4]
				if absf(c.x - pc.x) < half.x + ph.x and absf(c.y - pc.y) < half.y + ph.y - 0.01:
					c.y = pc.y - half.y - ph.y
					again = true
		var l: Label3D = o[2]
		var want := float(l.get_meta("want", 0.0)) + ((o[3] as Vector2).y - c.y) / k
		o[3] = c
		l.set_meta("want", want)
		l.offset.y = lerpf(l.offset.y, want, push)


## How far the world is drawn: vegetation and rocks to `view`, everything to `far`. Below 500 m
## the end is hidden by fog that thickens from a quarter of the way to full at the end (DayNight).
static func set_view(view: float, far: float) -> void:
	view_range = view
	RenderingServer.global_shader_parameter_set("trees_end", view)
	fog_end = far * 0.92 if far < 500.0 else 0.0
	if player and player.camera:
		player.camera.far = far
	if zones:
		for z: Zone in zones.zones.values():
			if z.scatter:
				z.scatter.set_view(minf(view, float(z.info.get("view_range", 1000.0))))


## The ground's slope under a body `r` m across (from the heights round it, so a bump under one
## spot doesn't tip it): for bodies lying or sitting on a hill.
static func ground_normal(x: float, z: float, r := 0.6) -> Vector3:
	var dx := height_at(x + r, z) - height_at(x - r, z)
	var dz := height_at(x, z + r) - height_at(x, z - r)
	return Vector3(-dx, 2.0 * r, -dz).normalized()


## Lays something standing upright on the ground (a chest, a crate, a dying man) along its slope:
## `r` m round its middle, `centre` (its own frame; a man's origin is at his feet). Once.
static func lay(n: Node3D, r: float, centre := Vector3.ZERO) -> void:
	var b := n.global_basis
	var p := n.global_position
	var c := p + b * centre
	var ring := 0.0
	for d: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		ring += height_at(c.x + d.x, c.z + d.y) * 0.25
	var tilted := Basis(Quaternion(Vector3.UP, ground_normal(c.x, c.z, r))) * b
	c.y = p.y + ring - height_at(p.x, p.z)
	n.global_transform = Transform3D(tilted, c - tilted * centre)


## Euler x and z (YXZ order, after the yaw `yaw`) that tilt a node's up onto `n` (world), at
## most `limit` radians.
static func tilt_to(n: Vector3, yaw: float, limit := 0.6) -> Vector2:
	var l := Basis(Vector3.UP, -yaw) * n
	var tilt := acos(clampf(l.y, -1.0, 1.0))
	if tilt > limit:
		var h := Vector2(l.x, l.z).normalized() * sin(limit)
		l = Vector3(h.x, cos(limit), h.y)
	return Vector2(atan2(l.z, l.y), -asin(clampf(l.x, -1.0, 1.0)))


## Terrain height at a world position (whichever zone it is in).
## Where the world is seen from: the warlock's Eye of Kilrog while it is out (Player.eye),
## else the hero. What streams in and shows by distance goes by it (the grass and clutter, the
## zones, the enemies' models); what the hero does (fights, quests, talk) by him.
static func view_pos() -> Vector3:
	if player == null:
		return Vector3.ZERO
	return player.eye.global_position if player.eye else player.global_position


static func height_at(x: float, z: float) -> float:
	if dungeon:
		# The dungeon's floor where it is: bumpy and curving up toward the walls (taken as flat,
		# monsters by a wall were snapped down into it and stuck).
		return dungeon.floor_at(x, z)
	return zones.height_at(x, z) if zones else 0.0


## Smoke Screen (rogue): no ranged attack or spell passes the cloud's edge. One standing in a
## cloud can't be aimed at from outside it, and can't aim out of it either; inside the same
## cloud (or both outside) nothing changes. (It was: half the ranged attacks through a cloud from
## farther than 8 m missed.)
static func smoke_blocks(from: Vector3, to: Vector3) -> bool:
	var t := Combatant.now()
	for s in smokes:
		if t >= float(s.until):
			continue
		var c: Vector3 = s.pos
		var r := float(s.radius)
		var a_in := Vector2(from.x - c.x, from.z - c.z).length() < r
		var b_in := Vector2(to.x - c.x, to.z - c.z).length() < r
		if a_in != b_in:
			return true
	return false


static func add_smoke(pos: Vector3, radius: float, duration: float) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 1.2
	mi.mesh = sm
	var mat := ShaderMaterial.new()          # soft, swirling (shaders/smoke.gdshader)
	mat.shader = load("res://shaders/smoke.gdshader")
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.global_position = pos
	smokes.append({"pos": pos, "radius": radius, "until": Combatant.now() + duration, "node": mi})
	var tw := mi.create_tween()
	tw.tween_interval(duration - 1.0)
	tw.tween_method(func(a: float): mat.set_shader_parameter("alpha", a), 0.5, 0.0, 1.0)
	tw.tween_callback(mi.queue_free)
