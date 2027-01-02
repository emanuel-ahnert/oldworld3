class_name Sandworm
extends Enemy
## The sandworm (design/world.md): one to a desert zone, a boss that lives under the open sand. It is
## not standing anywhere: now and then it shows itself far off (a ridge of sand running by, a leap out
## of the dunes), and at times it hunts the hero. Then the ridge comes for him, the sand under him runs in
## (a circle, WARN s) and it bursts out there, jaws open. It stands out of the sand for UP s, biting,
## falling on him along a marked line and spewing sand, dives and comes again. It goes only where the
## sand is deep (deep_sand): on a road, by the water, on rock or in a town he is safe, and it gives up.
## Never where it isn't wanted: it hunts at most every HUNT_EVERY s, no hero well below its level, but
## for its hunting ground (WormBones), where it comes to whoever walks in.
## An Enemy like the rest (target, health, loot), with a life of its own: _physics_process is all here.

enum Phase { AWAY, SHOW, STALK, WARN, UP, DIVE }

const WARN := 2.0                    ## s the sand runs in before it bursts out
const STRIKE_R := 3.7                ## m round the middle where it catches him
const UP := 10.0                     ## s it stands out of the sand after a strike
const UP_SHORT := 1.3                ## ... between the strikes of its rage
const RAGE := 0.35                   ## of its health: below it strikes three times in a row
const RUN := 10.5                    ## m/s under the sand
const PATIENCE := 14.0               ## s it waits for him to come back onto the sand
const HUNT_EVERY := Vector2(600.0, 840.0)
const FIRST_HUNT := Vector2(150.0, 330.0)
const SHOW_EVERY := Vector2(170.0, 340.0)
const BELOW := 4                     ## levels a hero may be under it and still be hunted
const GROUND_R := 30.0               ## m round its hunting ground's middle where it always comes
const BITE_REACH := 8.2              ## m from its hole
const SLAM_LEN := 12.5
const SLAM_HALF := 1.9
const SPRAY_LEN := 17.0
const SPRAY_HALF := 0.4              ## rad
const PASSAGE := 130.0               ## m from where a road leaves the zone it never comes
const ROOM := 20.0                   ## m of open sand it needs on every side
const DEEP := 14.0                   ## m under the ground it is kept while it is out of sight
const SAND_DUST := Color(0.5, 0.37, 0.22)
const BACK := 1200.0                 ## s until another has moved in where one was slain

var zone: Zone
var ground := Vector3.INF            ## its hunting ground (world)
var phase := Phase.AWAY
var body: WormBody
var ridge: SandRidge
var _at := Vector3.ZERO              ## the ridge's front, or the hole
var _dir := Vector3.FORWARD          ## the ridge's way; standing, the way it faces
var _since := 0.0                    ## when the phase began
var _next_hunt := -1.0
var _next_show := -1.0
var _off_since := -1.0               ## since when he has been off the sand
var _enc := false                    ## the fight is on (it has struck)
var _enc_target := false
var _strikes := 0                    ## strikes still to come before it stays up
var _think := 0.0
var _rumble := 0.0
var _mark: MeshInstance3D
var _show_way := PackedVector3Array()
var _show_to := Vector3.ZERO
var _show_leap := false
var _lie := PackedVector3Array()
var _path_s := 0.0
var _path_v := 0.0
var _path_ground := 0.0               ## m along the way where the head enters the sand again
var _grit: GPUParticles3D
var _hurt := 0.0
# standing: where the head is held (m ahead of the hole, over the ground, its pitch down, the arch, jaws)
var _pose := [0.0, -4.0, -1.5, 2.0, 0.0]
var _want := [0.0, -4.0, -1.5, 2.0, 0.0]
var _rate := 5.0
var _act := ""                       ## the attack going on
var _act_at := 0.0
var _act_step := 0
var _act_next := 0.0
var _last_act := ""
var _aim := Vector3.ZERO
var _up_until := 0.0
static var log := OS.get_cmdline_user_args().has("--worm-log")


func setup_worm(z: Zone, level: int, worm_name: String, bones: Vector3) -> void:
	zone = z
	ground = bones
	setup("sandworm", level, bones, worm_name, "", "boss")
	quest_tag = "worm@" + Quests.key_of(z.cell)


## Whether the sand is deep here (world x, z): in its zone, off the roads, the shores, the rock and the
## slopes, away from the town and everything built.
func deep_sand(x: float, z: float) -> bool:
	var l := zone.to_local2(Vector3(x, 0, z))
	var tr := zone.terrain
	if maxf(absf(l.x), absf(l.y)) > Terrain.HALF - 24.0 or zone.terrain.town_d(l.x, l.y) < 66.0:
		return false
	if tr.normal_at(l.x, l.y).y < 0.84 or tr.mountain(l.x, l.y) > 3.0 or tr.road_distance(l.x, l.y) < Terrain.ROAD_WIDTH * 0.5 + 1.0 \
			or tr.lake_distance(l.x, l.y) < 5.0:
		return false
	# (room for something that long: not into the passages between the zones nor any gully, where it was
	# stuck between the walls and could hardly turn)
	for c in tr.crossings:
		if c.distance_to(l) < PASSAGE:
			return false
	for k in 8:
		var q := l + Vector2.from_angle(TAU * k / 8.0) * ROOM
		if tr.mountain(q.x, q.y) > 6.0:
			return false
	for lm in zone.landmarks:
		if Vector2(l.x - lm.x, l.y - lm.z).length() < 48.0:
			return false
	for f: Dictionary in zone.farms + zone.ruins + zone.dungeons:
		if Vector2(l.x - f.pos.x, l.y - f.pos.z).length() < 26.0:
			return false
	return not zone.spawner.groups.any(func(g): return g.get("camp", false) and Vector2(l.x - g.pos.x, l.y - g.pos.z).length() < 11.0)


func _ready() -> void:
	super()
	collision_layer = 0


func prepare() -> void:
	super()
	body = _visual
	body.top_level = true
	visible = false
	collision_layer = 0
	for gi in body.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).visibility_range_end = 0.0           # (a leap is seen from afar)
	# Tall enough to be clicked anywhere on what stands out of the sand.
	for c in get_children():
		if c is CollisionShape3D:
			(c.shape as CapsuleShape3D).height = 7.0
			c.position.y = 3.0
	nameplate.position.y = 3.4
	_plate_y0 = nameplate.position.y
	ridge = SandRidge.make(zone.terrain)
	zone.add_child(ridge)
	_grit = SpellFx.particles(90, 1.3, 0.5, Color(0.8, 0.65, 0.45, 0.8), Color(0.75, 0.6, 0.4), false, 25.0, Vector2(0.2, 1.2), Vector3(0, -9.0, 0), 1.3)
	_grit.emitting = false
	add_child(_grit)
	_grit.top_level = true


func _process(_dt: float) -> void:
	pass


func _physics_process(dt: float) -> void:
	var p := World.player
	if p == null or zone == null or World.zones == null:
		return
	var t := Combatant.now()
	if state == State.DEAD:
		_dead_process(t)
		return
	if World.dungeon != null or not zone.contains(p.global_position):
		if phase != Phase.AWAY:
			_leave()
		_think = t + 1.0
		return
	if not _prepared:
		prepare()
	match phase:
		Phase.AWAY: _away(t, p)
		Phase.SHOW: _show(dt, t)
		Phase.STALK: _stalk(dt, t, p)
		Phase.WARN: _warning(t, p)
		Phase.UP: _up(dt, t, p)
		Phase.DIVE: _dive(dt)
	if state == State.DEAD:
		return
	if _hurt > 0.0:
		_hurt = maxf(0.0, _hurt - dt * 4.0)
		body.hurt(_hurt)
	if _enc:
		stats.mark_combat()
		p.stats.mark_combat()
		if p.stats.dead or Vector2(p.global_position.x - _at.x, p.global_position.z - _at.z).length() > 75.0:
			_lose(t)
	_update_plate(dt, t, visible and (_enc or p.target == self))


# --- away, and what is seen of it --------------------------------------------------------

func _away(t: float, p: Player) -> void:
	if t < _think:
		return
	_think = t + 0.4
	if _next_hunt < 0.0:
		_next_hunt = t + randf_range(FIRST_HUNT.x, FIRST_HUNT.y)
		_next_show = t + randf_range(25.0, 70.0)
		if log:
			survey()
		if OS.get_cmdline_user_args().has("--worm-now"):
			_next_hunt = t + 2.0                       # test
		if OS.get_cmdline_user_args().has("--worm-show"):
			_next_show = t + 2.0                       # test
	var at := p.global_position
	if p.stats.dead or p.camp != null:
		return
	if t >= _next_show and not p.stats.in_combat():
		_next_show = t + (randf_range(SHOW_EVERY.x, SHOW_EVERY.y) if _begin_show(t, p) else 6.0)
		if phase != Phase.AWAY:
			return
	if not deep_sand(at.x, at.z):
		return
	var near := ground != Vector3.INF and Vector2(at.x - ground.x, at.z - ground.z).length() < GROUND_R
	if near and t >= _off_since:
		_hunt(t, p)
	elif t >= _next_hunt and not p.stats.in_combat() and (p.stats.level >= stats.level - BELOW or OS.get_cmdline_user_args().has("--worm-now")):
		_hunt(t, p)


## Something to see: a leap out of the sand far off, or its ridge running by at a distance.
func _begin_show(t: float, p: Player) -> bool:
	var cam := p.get_viewport().get_camera_3d()
	if cam == null:
		return false
	var look := -cam.global_basis.z
	var yaw := atan2(look.x, look.z)
	_show_leap = randf() < 0.6 or OS.get_cmdline_user_args().has("--worm-show")
	var far := minf(105.0, World.view_range * 0.62) * randf_range(0.8, 1.0) if _show_leap else randf_range(34.0, 55.0)
	for tries in 40:
		var a := yaw + randf_range(-0.5, 0.5)
		var mid := p.global_position + Vector3(sin(a), 0, cos(a)) * far * (1.0 - 0.35 * tries / 40.0 if _show_leap else 1.0)
		var across := Vector3(cos(a), 0, -sin(a)) * (1.0 if randf() < 0.5 else -1.0)
		var half := 11.0 if _show_leap else 45.0
		var ok := true
		for k in ([-1.0, 1.0] if _show_leap else [-1.0, -0.6, -0.2, 0.2, 0.6, 1.0]):
			var q: Vector3 = mid + across * half * float(k)
			ok = ok and deep_sand(q.x, q.z)
		if not ok:
			continue
		var from := mid - across * half
		var to := mid + across * half
		_at = from
		_dir = across
		_show_to = to
		_since = t
		phase = Phase.SHOW
		if _show_leap:
			from.y = World.height_at(from.x, from.z)
			to.y = World.height_at(to.x, to.z)
			_leap(from, to)
			_burst(from, 0.8)
			Audio.sfx("worm_roar", -13.0)
		if log:
			print("WORM shows itself (%s) %.0f m off" % ["leap" if _show_leap else "ridge", far])
		return true
	if log:
		print("WORM finds no place to show itself (%s, %.0f m)" % ["leap" if _show_leap else "ridge", far])
	return false


func _leap(from: Vector3, to: Vector3) -> void:
	_lie = PackedVector3Array([Vector3(0, -7, 0)])
	for i in 25:
		var a := PI * i / 24.0
		_lie.append((to - from) * (1.0 - cos(a)) * 0.5 + Vector3(0, sin(a) * 9.5 - 1.5, 0))
	_lie.append(to - from + Vector3(0, -45, 0))
	_path_s = 4.0
	_path_v = 15.0
	_path_ground = -1.0
	_out(from)
	body.pose(_lie, _path_s, -_dir)


func _show(dt: float, t: float) -> void:
	if _show_leap:
		_path_s += _path_v * dt
		body.open(0.45 * sin(clampf((_path_s - 6.0) / 24.0, 0.0, 1.0) * PI))
		body.pose(_lie, _path_s, -_dir)
		var total := 29.0
		if _path_ground < 0.0 and _path_s > total:
			_path_ground = _path_s
			_burst(_show_to, 0.6)
		if _path_s > total + WormBody.LENGTH + 5.0:
			_leave()
		return
	var left := _show_to - _at
	left.y = 0.0
	if left.length() < 2.0 or t - _since > 14.0:
		_leave()
		return
	_run(_dir.rotated(Vector3.UP, 0.25 * sin(t * 0.9)), 9.0, dt, t, World.player)


## Out of the sand at `hole`: there to be seen and struck.
func _out(hole: Vector3) -> void:
	_at = hole
	global_position = hole
	body.global_transform = Transform3D(Basis.IDENTITY, hole)
	visible = true
	reset_physics_interpolation()


## Under the sand, out of sight and reach.
func _under() -> void:
	visible = false
	collision_layer = 0
	_grit.emitting = false
	global_position = Vector3(_at.x, World.height_at(_at.x, _at.z) - DEEP, _at.z)
	var p := World.player
	if p and p.target == self:
		_enc_target = _enc
		p.set_target(null)


## Gone (the hero away, or nothing more to show).
func _leave() -> void:
	phase = Phase.AWAY
	if ridge:
		ridge.stop()
	_clear_mark()
	if _prepared:
		_under()
	if _enc:
		stats.hp = stats.max_hp
		stats.dots.clear()
		stats.buffs.clear()
		_clear_guard_hit()
	_enc = false
	_enc_target = false
	if state != State.DEAD:
		state = State.IDLE
	_act = ""


## It gives him up: whole again, and not back for a while.
func _lose(t: float) -> void:
	if log:
		print("WORM gives up")
	var p := World.player
	if _enc and p and not p.stats.dead:
		p.message.emit("The sand lies still again.")
	_next_hunt = t + randf_range(HUNT_EVERY.x, HUNT_EVERY.y)
	_off_since = t + 45.0                    # (its hunting ground quiet that long)
	if phase == Phase.UP:
		_begin_dive()                        # (down before it goes: _dive ends in _leave)
		_enc = false
		state = State.IDLE
		stats.hp = stats.max_hp
		stats.dots.clear()
		return
	if phase == Phase.DIVE:
		_enc = false
		return
	_leave()


# --- the hunt ----------------------------------------------------------------------------

func _hunt(t: float, p: Player) -> void:
	var fwd := -p.global_basis.z
	for tries in 40:
		var a := atan2(fwd.x, fwd.z) + randf_range(-1.2, 1.2) * (1.0 + tries / 15.0)
		var q := p.global_position + Vector3(sin(a), 0, cos(a)) * randf_range(34.0, 50.0)
		if not deep_sand(q.x, q.z):
			continue
		_next_hunt = t + randf_range(HUNT_EVERY.x, HUNT_EVERY.y)
		_at = q
		_dir = (p.global_position - q).normalized()
		_begin_stalk(t)
		_strikes = _strikes_in_a_row()
		p.say("The sand... something is moving under it!", 3.5)
		if log:
			print("WORM hunts, %.0f m off" % q.distance_to(p.global_position))
		return


func _strikes_in_a_row() -> int:
	return 3 if stats.hp < stats.max_hp * RAGE else 1


func _begin_stalk(t: float) -> void:
	phase = Phase.STALK
	_since = t
	_off_since = -1.0
	_rumble = 0.0


func _stalk(dt: float, t: float, p: Player) -> void:
	var to := p.global_position - _at
	to.y = 0.0
	var on_sand := deep_sand(p.global_position.x, p.global_position.z)
	if on_sand:
		_off_since = -1.0
	elif _off_since < 0.0:
		_off_since = t
	elif t - _off_since > PATIENCE:
		_lose(t)
		return
	var want := to.normalized()
	if on_sand and to.length() < 3.0:
		_begin_warning(t, p)
		return
	if not on_sand and to.length() < 15.0:
		want = Vector3(-want.z, 0, want.x)            # (round him, at the edge of the sand)
	_run(want, RUN * (1.25 if _enc else 1.0), dt, t, p)
	if t - _since > 30.0:
		_lose(t)


## The ridge on toward `want`, turning no faster than a thing that long can, and only through deep sand.
func _run(want: Vector3, speed: float, dt: float, t: float, p: Player) -> void:
	var turn := signf(_dir.cross(want).y) * minf(_dir.angle_to(want), 2.6 * dt)
	var go := _dir.rotated(Vector3.UP, turn).normalized()
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4]:
		var d := go.rotated(Vector3.UP, a)
		var q := _at + d * 2.5
		if deep_sand(q.x, q.z):
			_dir = d
			_at += d * speed * dt
			break
	_at.y = World.height_at(_at.x, _at.z)
	ridge.advance(_at)
	var d := Vector2(p.global_position.x - _at.x, p.global_position.z - _at.z).length()
	_tremble(t, d)
	if t >= _think:
		_think = t + 0.5
		for e in World.enemies:
			if e != self and e.stats.tier == "trash" and e.state == State.IDLE and e.global_position.distance_squared_to(_at) < 400.0:
				e.run_from(_at)


## The ground's rumble and shaking, by how near it is.
func _tremble(t: float, d: float) -> void:
	var k := clampf(1.0 - d / 55.0, 0.0, 1.0)
	World.player.shake(0.34 * k, true)
	if t >= _rumble:
		_rumble = t + 1.9
		Audio.sfx("worm_rumble", lerpf(-26.0, 0.0, sqrt(k)))


func _begin_warning(t: float, p: Player) -> void:
	phase = Phase.WARN
	_since = t
	ridge.stop()
	var lead := p.get_real_velocity() * 0.3
	lead.y = 0.0
	_at = p.global_position + lead.limit_length(2.0)
	if not deep_sand(_at.x, _at.z):
		_at = p.global_position
	_at.y = World.height_at(_at.x, _at.z)
	var pts: Array = []
	for i in 33:
		var a := TAU * i / 32.0
		var row: Array = []
		for j in 9:
			var r := j / 8.0
			row.append([_at + Vector3(sin(a), 0, cos(a)) * r * (STRIKE_R + 0.2), Vector2(r, i / 32.0)])
		pts.append(row)
	_put_mark(pts, false)
	if log:
		print("WORM the sand sinks at %s" % _at.snapped(Vector3.ONE * 0.1))


func _warning(t: float, p: Player) -> void:
	var k := (t - _since) / WARN
	_tremble(t, 14.0 * (1.0 - k))
	_progress(k)
	if k >= 1.0:
		_strike_out(t, p)


func _strike_out(t: float, p: Player) -> void:
	_clear_mark(0.5)
	phase = Phase.UP
	_since = t
	_strikes -= 1
	_enc = true
	state = State.CHASE
	var away := p.global_position - _at
	away.y = 0.0
	_dir = away.normalized() if away.length() > 0.2 else -p.global_basis.z
	_pose = [0.0, -4.0, -1.5, 3.0, 1.0]
	_want = [0.0, 9.0, -1.5, 5.0, 1.0]
	_rate = 7.0
	_act = "rise"
	_act_at = t
	_act_step = 0
	_up_until = t + (UP if _strikes <= 0 else UP_SHORT)
	_out(_at)
	collision_layer = 2
	_place_body()
	_burst(_at, 1.0)
	SandRidge.heap(zone.terrain, _at, _up_until - t + 2.0)
	Audio.sfx("worm_burst", 0.0)
	Audio.sfx("worm_roar", -2.0)
	p.shake(1.0)
	if _enc_target and p.target == null:
		p.set_target(self)
	var hit := away.length() < STRIKE_R
	if hit:
		_hit_player(105.0, "Devouring Strike")
		if not p.stats.dead and not p.stats.warded():
			p.knockback((away.normalized() if away.length() > 0.2 else _dir) * 12.0)
			p.velocity.y = 6.5
	if log:
		print("WORM bursts out: %s, hero %.1f m off" % ["caught him" if hit else "missed", away.length()])


# --- out of the sand ---------------------------------------------------------------------

func _up(dt: float, t: float, p: Player) -> void:
	var to := p.global_position - _at
	to.y = 0.0
	var dist := to.length()
	var k := 1.0 - exp(-_rate * dt)
	for i in 5:
		_pose[i] = lerpf(_pose[i], _want[i], k)
	if stats.stunned():
		_act = ""
		_clear_mark()
		_want = [1.8, 3.2 + 0.2 * sin(t * 2.0), 0.9, 5.0, 0.3]
		_rate = 3.0
		_act_next = t + 0.6
	elif _act != "":
		call("_do_" + _act, t, p, dist)
	else:
		_dir = _dir.slerp(to.normalized(), 1.0 - exp(-3.2 * dt)).normalized() if dist > 0.5 and _dir.angle_to(to) < 3.1 else _dir.rotated(Vector3.UP, 0.05)
		# Swaying over him, its jaws working.
		_want = [2.6 + 0.4 * sin(t * 1.3), 4.7 + 0.35 * sin(t * 0.9 + 1.0), 0.55, 7.0, 0.32 + 0.14 * sin(t * 3.1)]
		_rate = 3.6
		if t >= _up_until:
			_begin_dive()
			return
		if t >= _act_next:
			_choose(t, dist)
	_place_body()


func _choose(t: float, dist: float) -> void:
	var can: Array = []
	if dist < BITE_REACH:
		can.append_array(["bite", "bite"])
	if dist < SLAM_LEN - 1.0 and _up_until - t > 1.5 and _can_fall(World.player):
		can.append("slam")
	if dist > 3.0 and dist < SPRAY_LEN:
		can.append("spray")
	if can.size() > 1:
		can = can.filter(func(a): return a != _last_act)
	if can.is_empty():
		_act_next = t + 0.4
		return
	_act = can.pick_random()
	_last_act = _act
	_act_at = t
	_act_step = 0
	if log:
		print("WORM %s, hero %.1f m off" % [_act, dist])


func _done(t: float, pause: float) -> void:
	_act = ""
	_act_next = t + pause


func _do_rise(t: float, _p: Player, _dist: float) -> void:
	if t - _act_at > 0.3:
		_want[4] = 0.15                           # (the jaws snap shut at the top)
	if t - _act_at > 0.75:
		_done(t, 0.5 if _strikes <= 0 else 9.0)


## A bite down at where he stands: the head drawn back, jaws wide, then down on the spot.
func _do_bite(t: float, p: Player, dist: float) -> void:
	var s := t - _act_at
	if _act_step == 0:
		var to := p.global_position - _at
		to.y = 0.0
		if s < 0.42 and dist > 0.3:
			_dir = _dir.slerp(to.normalized(), 0.16).normalized() if _dir.angle_to(to) < 3.1 else to.normalized()
			_aim = p.global_position
		_want = [0.4, 6.4, 0.1, 6.0, 1.0]
		_rate = 7.0
		if s > 0.62:
			_act_step = 1
			var d := Vector2(_aim.x - _at.x, _aim.z - _at.z).length()
			_want = [clampf(d - 1.0, 1.6, BITE_REACH), 1.5, 1.15, 5.0, 0.75]
			_rate = 17.0
	elif _act_step == 1 and s > 0.8:
		_act_step = 2
		_want[4] = 0.0
		Audio.sfx("worm_snap", -2.0)
		if Vector2(p.global_position.x - _aim.x, p.global_position.z - _aim.z).length() < 1.9:
			_hit_player(50.0, "Bite")
		else:
			Audio.sfx("miss", -8.0)
		p.shake(0.25)
	elif _act_step == 2 and s > 1.1:
		_done(t, randf_range(0.7, 1.1))


## Is there room to fall towards him: no cliff or steep dune in the way (its mark climbed the rock)?
func _can_fall(p: Player) -> bool:
	var d := Vector3(p.global_position.x - _at.x, 0, p.global_position.z - _at.z).normalized()
	for k in [4.0, 7.0, 10.0, SLAM_LEN]:
		var q: Vector3 = _at + d * float(k)
		if absf(World.height_at(q.x, q.z) - _at.y) > 1.2 + float(k) * 0.22:
			return false
	return true


## It rears up and falls its whole length along a line, marked while it rises; it lies there a moment.
func _do_slam(t: float, p: Player, dist: float) -> void:
	var s := t - _act_at
	if _act_step == 0:
		_act_step = 1
		if dist > 0.5:
			_dir = Vector3(p.global_position.x - _at.x, 0, p.global_position.z - _at.z).normalized()
		_want = [-1.3, 9.6, -1.15, 5.0, 0.6]
		_rate = 4.5
		var side := Vector3(-_dir.z, 0, _dir.x)
		var pts: Array = []
		for i in 18:
			var row: Array = []
			var d := 1.2 + (SLAM_LEN - 1.2) * i / 17.0
			for j in 9:
				var u := -1.0 + j / 4.0
				# (rounded off at its end)
				var end := smoothstep(SLAM_LEN - 1.6, SLAM_LEN, d)
				row.append([_at + _dir * d + side * u * (SLAM_HALF + 0.2), Vector2(maxf(absf(u), end), d)])
			pts.append(row)
		_put_mark(pts, true)
		Audio.sfx("worm_rumble", -4.0)
	elif _act_step == 1:
		_progress(s / 1.35)
		if s > 1.35:
			_act_step = 2
			_want = [SLAM_LEN - 1.7, 0.9, 0.12, 1.3, 0.35]
			_rate = 11.0
	elif _act_step == 2 and s > 1.6:
		_act_step = 3
		_clear_mark(0.4)
		Audio.sfx("worm_slam", 0.0)
		p.shake(0.8)
		for d in [3.5, 7.0, 10.5]:
			_puff(_at + _dir * float(d), 1.3)
		var to := p.global_position - _at
		to.y = 0.0
		var along := to.dot(_dir)
		if along > 0.0 and along < SLAM_LEN + 0.3 and (to - _dir * along).length() < SLAM_HALF + 0.2:
			_hit_player(85.0, "Crushing Fall")
			var side := (to - _dir * along)
			if not p.stats.dead:
				p.knockback((side.normalized() if side.length() > 0.1 else Vector3(-_dir.z, 0, _dir.x)) * 9.0)
	elif _act_step == 3 and s > 3.0:
		_done(t, 0.8)


## Sand spewed out in front of it: small blows as long as he stands in it, and he is slowed.
func _do_spray(t: float, p: Player, _dist: float) -> void:
	var s := t - _act_at
	var to := p.global_position - _at
	to.y = 0.0
	if _act_step == 0:
		_want = [-0.6, 5.6, -0.35, 6.5, 0.1]              # (it draws breath)
		_rate = 5.0
		_dir = _dir.slerp(to.normalized(), 0.1).normalized() if _dir.angle_to(to) < 3.1 else to.normalized()
		if s > 0.8:
			_act_step = 1
			_want = [2.6, 4.0, 0.42, 6.0, 0.95]
			_rate = 9.0
			Audio.sfx("worm_spray", -2.0)
			var c := Color(0.66, 0.5, 0.31)
			var fx := SpellFx.particles(320, 0.95, 1.5, Color(c, 0.75), c, false, 13.0, Vector2(17.0, 22.0), Vector3(0, -5.0, 0), 0.5)
			fx.name = "Spray"
			(fx.process_material as ParticleProcessMaterial).direction = Vector3(0, 0, 1)
			body._head.add_child(fx)
			fx.position.z = 1.2
			get_tree().create_timer(1.5, false).timeout.connect(func() -> void:
				if is_instance_valid(fx):
					fx.emitting = false)
			get_tree().create_timer(3.0, false).timeout.connect(func() -> void:
				if is_instance_valid(fx):
					fx.queue_free())
	else:
		if _act_step < 5 and s > 0.95 + 0.33 * _act_step:
			_act_step += 1
			if to.length() < SPRAY_LEN and _dir.angle_to(to) < SPRAY_HALF:
				var r := stats.roll_damage(p.stats, 15.0)
				p.stats.take_periodic(r.amount, r.crit, stats)
				p.stats.add_buff("sandstorm", 3.0, {"speed": 0.6})
		if s > 2.6:
			_done(t, 0.8)


## The body from its hole to the head as the pose has it.
func _place_body() -> void:
	var f: float = _pose[0]
	var pitch: float = _pose[2]
	var tip := _at + _dir * f
	var ground_there := lerpf(_at.y, World.height_at(tip.x, tip.z), clampf(absf(f) / 6.0, 0.0, 1.0)) - _at.y
	var head := _dir * f + Vector3(0, ground_there + float(_pose[1]), 0)
	var fwd := _dir * cos(pitch) + Vector3(0, -sin(pitch), 0)
	var arch: float = _pose[3]
	var a := Vector3(0, -6, 0)
	var b := Vector3(0, minf(arch, maxf(head.y * 1.2, 0.5)), 0) - _dir * 0.35 * clampf(f, 0.0, 3.0)
	var c := head - fwd * clampf(a.distance_to(head) * 0.3, 1.5, 4.0)
	_lie.clear()
	for i in 33:
		_lie.append(a.bezier_interpolate(b, c, head, i / 32.0))
	body.open(_pose[4])
	body.pose(_lie, INF, -_dir)
	_grit.emitting = Combatant.now() - _since < 2.4 and visible
	_grit.global_position = body.spine_at(4)


# --- under again -------------------------------------------------------------------------

func _begin_dive() -> void:
	if log:
		print("WORM dives at t=%.0f, health %d/%d" % [Combatant.now(), stats.hp, stats.max_hp])
	phase = Phase.DIVE
	_clear_mark()
	_act = ""
	var head: Vector3 = _lie[-1]
	var fwd := body.head_fwd
	# Over and down into the sand a few metres on (where it is deep; else back down its own hole's side).
	var d := _dir
	for a: float in [0.0, 0.7, -0.7, 1.4, -1.4, PI]:
		d = _dir.rotated(Vector3.UP, a)
		var q := _at + d * 8.0
		if deep_sand(q.x, q.z):
			break
	var down := head + d * 3.4
	down.y = World.height_at(_at.x + down.x, _at.z + down.z) - _at.y
	_path_s = 0.0
	for i in range(1, _lie.size()):
		_path_s += _lie[i].distance_to(_lie[i - 1])
	var b1 := head + (fwd + Vector3(0, 0.5, 0)).normalized() * 3.0
	var b2 := down + Vector3(0, 5.0, 0)
	_path_ground = _path_s
	var last := head
	for i in range(1, 19):
		var q := head.bezier_interpolate(b1, b2, down, i / 18.0)
		_lie.append(q)
		_path_ground += q.distance_to(last)
		last = q
	_lie.append(down + Vector3(0, -60, 0))
	_path_v = 3.0
	_act_step = 0


func _dive(dt: float) -> void:
	_path_v = minf(_path_v + 14.0 * dt, 21.0)
	_path_s += _path_v * dt
	body.open(0.12)
	body.pose(_lie, _path_s, -_dir)
	var hole := _lie[-2] + _at
	if _act_step == 0 and _path_s > _path_ground:
		_act_step = 1
		_burst(hole, 0.6)
		SandRidge.heap(zone.terrain, hole, 2.5, 0.85)
		Audio.sfx("worm_slam", -5.0)
		World.player.shake(0.4)
	if _path_s > _path_ground + 11.0:
		collision_layer = 0
	if _path_s > _path_ground + WormBody.LENGTH + 2.0:
		hole.y = World.height_at(hole.x, hole.z)
		_at = hole
		if not _enc:
			_leave()
			return
		_under()
		if _strikes <= 0:
			_strikes = _strikes_in_a_row()
		_begin_stalk(Combatant.now())


# --- what it does to the ground ----------------------------------------------------------

func _burst(at: Vector3, k: float) -> void:
	SpellFx.quake(at, 9.0 * k, SAND_DUST)
	var c := Color(0.64, 0.48, 0.29)
	for spec: Array in [[110, 1.7, 2.6, 20.0, Vector2(7, 14), 0.75], [130, 1.3, 0.42, 38.0, Vector2(6, 13), 1.0]]:
		var fx := SpellFx.particles(int(spec[0]), spec[1], spec[2], Color(c.darkened(0.12 if spec[2] < 1.0 else 0.0), spec[5]), c, false, spec[3], spec[4] * k, Vector3(0, -13.0, 0), 1.6 * k)
		fx.one_shot = true
		fx.explosiveness = 0.85
		World.root.add_child(fx)
		fx.global_position = at + Vector3(0, 0.3, 0)
		fx.emitting = true
		get_tree().create_timer(4.0, false).timeout.connect(fx.queue_free)


func _puff(at: Vector3, k: float) -> void:
	at.y = World.height_at(at.x, at.z)
	SpellFx.quake(at, 4.0 * k, SAND_DUST)


## The mark on the ground: rows of [point (world), uv], laid on the land.
func _put_mark(rows: Array, line: bool) -> void:
	_clear_mark()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: int = rows[0].size()
	for row: Array in rows:
		for c: Array in row:
			var q: Vector3 = c[0]
			st.set_normal(World.ground_normal(q.x, q.z))
			st.set_uv(c[1])
			st.add_vertex(Vector3(q.x, World.height_at(q.x, q.z) + 0.09, q.z))
	for i in rows.size() - 1:
		for j in w - 1:
			var a := i * w + j
			for k in [a, a + w, a + 1, a + 1, a + w, a + w + 1]:
				st.add_index(k)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/worm_mark.gdshader")
	m.set_shader_parameter("noise_tex", Terrain._noise())
	m.set_shader_parameter("line", line)
	_mark = MeshInstance3D.new()
	_mark.mesh = st.commit()
	_mark.material_override = m
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	World.root.add_child(_mark)
	_mark.global_transform = Transform3D.IDENTITY


func _progress(k: float) -> void:
	if _mark:
		(_mark.material_override as ShaderMaterial).set_shader_parameter("progress", clampf(k, 0.0, 1.0))


func _clear_mark(fade := 0.0) -> void:
	if _mark == null:
		return
	var m := _mark
	_mark = null
	if fade <= 0.0:
		m.queue_free()
		return
	var tw := m.create_tween()
	tw.tween_method(func(v: float) -> void: (m.material_override as ShaderMaterial).set_shader_parameter("alpha", v), 1.0, 0.0, fade)
	tw.tween_callback(m.queue_free)


func _exit_tree() -> void:
	_clear_mark()


# --- as an enemy -------------------------------------------------------------------------

func engage(_call_others := true) -> void:
	pass                                   # (it comes when it comes)


func _go_home() -> void:
	_lose(Combatant.now())


func lose_hero() -> void:
	_lose(Combatant.now())


func turn_on_guard(_g: Node3D) -> void:
	pass


func _immune() -> void:
	World.float_text(text_point(), "Immune", Color(1, 0.95, 0.6), 36, self)


func polymorph(_duration: float) -> void:
	_immune()


func fear(_seconds: float) -> void:
	_immune()


func gouge(_seconds: float) -> void:
	_immune()


func sap(_seconds: float) -> void:
	_immune()


func aim_point() -> Vector3:
	return body.spine_at(5) if visible else _at


func head_point() -> Vector3:
	return body.spine_at(1) if visible else _at


func mouth() -> Vector3:
	return body.mouth()


func text_point() -> Vector3:
	return _at + Vector3(0, 1.5, 0) if not visible else super()


func _on_damaged(amount: int, crit: bool, source: Combatant) -> void:
	super(amount, crit, source)
	_hurt = 1.0


func _on_died(killer: Combatant) -> void:
	_clear_mark()
	ridge.stop()
	_act = ""
	_enc = false
	if visible and phase == Phase.UP:
		_want = [9.5, 0.75, 0.25, 1.2, 0.7]
		_rate = 2.6
	Audio.sfx("worm_roar", -3.0, 0.72)
	super(killer)
	if log:
		print("WORM slain")


## It falls its length on the sand and lies there, then sinks into it; much later another has come.
func _dead_process(t: float) -> void:
	var since := t - _died_at
	if visible:
		var dt := get_physics_process_delta_time()
		if phase == Phase.UP:
			_rate = minf(_rate + dt * 6.0, 9.0)
			var k := 1.0 - exp(-_rate * dt)
			for i in 5:
				_pose[i] = lerpf(_pose[i], _want[i], k)
			_place_body()
			if _act_step != 99 and since > 0.75:
				_act_step = 99
				Audio.sfx("worm_slam", -2.0)
				World.player.shake(0.6)
				for d in [3.0, 6.0, 9.0]:
					_puff(_at + _dir * float(d), 1.0)
		elif phase == Phase.DIVE or phase == Phase.SHOW:
			# Slain on its way under: the arch it lay in gives way.
			var k := pow(clampf(since / 0.9, 0.0, 1.0), 2.0)
			if k < 1.0 or _act_step != 99:
				var way := _lie.duplicate()
				for i in way.size():
					way[i].y = lerpf(way[i].y, minf(way[i].y, 0.75), k)
				body.pose(way, _path_s, -_dir)
			if k >= 1.0 and _act_step != 99:
				_act_step = 99
				Audio.sfx("worm_slam", -3.0)
				_puff(_at + _dir * 3.0, 1.2)
		if since > CORPSE:
			body.global_position.y = _at.y - (since - CORPSE) * 0.25          # (the sand takes it)
		if since > CORPSE + 14.0:
			visible = false
	elif since > BACK:
		stats.revive()
		state = State.IDLE
		phase = Phase.AWAY
		_next_hunt = -1.0


## Test (--worm-log): how much of the zone is deep sand, and what rules out the rest.
func survey() -> void:
	var tr := zone.terrain
	var n := {"deep": 0, "steep": 0, "mountain": 0, "road": 0, "water": 0}
	var all := 0
	for i in range(-15, 16):
		for j in range(-15, 16):
			var q := Vector2(i, j) * 42.0
			all += 1
			n.deep += int(deep_sand(zone.position.x + q.x, zone.position.z + q.y))
			n.steep += int(tr.normal_at(q.x, q.y).y < 0.87)
			n.mountain += int(tr.mountain(q.x, q.y) > 1.5)
			n.road += int(tr.road_distance(q.x, q.y) < 3.0)
			n.water += int(tr.lake_distance(q.x, q.y) < 5.0)
	print("WORM survey of %d: %s" % [all, n])
