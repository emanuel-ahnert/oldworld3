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
static var _live: Array = []         ## float_text's labels still on screen (for _free_spot)
const STACK_TIME := 1.2              ## s: a text this young still claims its spot (its whole life)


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
	var start := pos + Vector3(randf_range(-0.1, 0.1), 0, randf_range(-0.1, 0.1))
	var hold := 0.7 if sticky else 0.0
	l.offset = _free_spot(start, text, size, follow == player and player != null, hold)
	l.set_meta("hold", hold)
	_live.append(l)
	var offset := start - follow.global_position if follow else Vector3.ZERO
	l.global_position = start
	l.set_meta("born", Time.get_ticks_msec() / 1000.0)
	var tw := l.create_tween()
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


## Words (Dodge, Immune, +25 XP, Mesmerized...) rather than numbers: they stack (_status_text).
static func _is_status(text: String) -> bool:
	for c in text:
		if (c >= "a" and c <= "z") or (c >= "A" and c <= "Z"):
			return true
	return false


## A unit's status words in a stack of their own, a little over where its numbers start:
## each new one appears at the bottom and pushes the others up a line; no more than STATUS_MAX
## at once (the oldest fades out at once). They don't rise; the numbers keep clear of them
## (_free_spot: "hold" 99, never rising).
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
	l.set_meta("born", Time.get_ticks_msec() / 1000.0)
	l.set_meta("hold", 99.0)
	l.set_meta("ty", 0.0)
	# The others up a line (to where they're headed, if already moving).
	var line := size * 1.15
	for o: Label3D in stack:
		var ty := float(o.get_meta("ty", 0.0)) + line
		o.set_meta("ty", ty)
		o.create_tween().tween_property(o, "offset:y", ty, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	stack.append(l)
	while stack.size() > STATUS_MAX:
		var old: Label3D = stack.pop_front()
		old.set_meta("going", true)
		var ft := old.create_tween()
		ft.tween_property(old, "modulate:a", 0.0, 0.15)
		ft.tween_callback(old.queue_free)
	_stacks[key] = stack
	_live.append(l)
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


## Where a new combat text goes (its Label3D offset, label pixels, y up): the first spot on
## the screen not taken by the texts of the last STACK_TIME s, going up and to alternate sides,
## further out each time. Checked over the whole flight, not just now: the texts rise, a crit
## only after holding still (they used to rise into each other), so each is checked where it
## will be at a few moments ahead against where the new one will be then. Hits on different
## units overlapped as much as on one (the camera behind the hero, his target ahead): the
## hero's own get a lane to his left.
const FLOAT_LOOK := [0.0, 0.3, 0.6, 0.9, 1.2]     ## s ahead the spots are compared


static func _free_spot(at: Vector3, text: String, size: int, own: bool, hold := 0.0) -> Vector2:
	var cam := root.get_viewport().get_camera_3d() if root.is_inside_tree() else null
	_live = _live.filter(func(x): return is_instance_valid(x) and x.is_inside_tree())
	var lane := Vector2(-size * 2.2, 0.0) if own else Vector2.ZERO
	if cam == null or cam.is_position_behind(at):
		return lane
	var vh := root.get_viewport().get_visible_rect().size.y
	var k := 0.0012 * vh / (2.0 * tan(deg_to_rad(cam.fov) * 0.5))      # screen px per label px
	var now := Time.get_ticks_msec() / 1000.0
	var up := Vector3.UP
	# The others, at each look-ahead moment: [[centre, half size] per moment].
	var taken: Array = []
	for o: Label3D in _live:
		var age := now - float(o.get_meta("born", 0.0))
		if age > STACK_TIME + 0.7 or cam.is_position_behind(o.global_position):
			continue
		var oh := float(o.get_meta("hold", 0.0))
		var ground := o.global_position - up * _rise(age, oh)
		var ohalf := Vector2(o.text.length() * o.font_size * 0.36 + 12.0, o.font_size * 0.55) * k
		var at_t: Array = []
		for dt: float in FLOAT_LOOK:
			if age + dt > 1.1 + oh + 0.2:
				at_t.append(null)                  # (gone by then: faded out)
				continue
			var c := cam.unproject_position(ground + up * _rise(age + dt, oh)) + Vector2(o.offset.x, -o.offset.y) * k
			at_t.append([c, ohalf * (o.scale.x if dt == 0.0 else 1.0)])
		taken.append(at_t)
	var half := Vector2(text.length() * size * 0.36 + 12.0, size * 0.55) * k
	var mine: Array = []
	for dt: float in FLOAT_LOOK:
		mine.append(cam.unproject_position(at + up * _rise(dt, hold)))
	var pick := lane
	for j in 25:
		# 0, then up a row each pair, left and right of the middle; past the first rows further out.
		var row := ceili(j / 2.0)
		var side := 0.0 if j == 0 else (1.0 if j % 2 == 1 else -1.0)
		var wide := 0.8 if row <= 4 else 1.7
		var off := lane + Vector2(side * size * wide, (row if row <= 4 else row - 4) * size * 1.0)
		var free := true
		for i in FLOAT_LOOK.size():
			var c: Vector2 = mine[i] + Vector2(off.x, -off.y) * k
			for t: Array in taken:
				if t[i] == null:
					continue
				var d: Vector2 = (c - t[i][0]).abs()
				if d.x < half.x + (t[i][1] as Vector2).x and d.y < half.y + (t[i][1] as Vector2).y:
					free = false
					break
			if not free:
				break
		if free:
			pick = off
			break
	return pick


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
