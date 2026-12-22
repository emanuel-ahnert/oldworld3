class_name Children
extends Node3D
## A town's children (tools/build_children.sh: a boy and a girl), playing tag on the plaza: one is
## it and runs after the nearest, the others keep out of reach, round the well, the stalls and the
## people; whoever is caught is it. Out of breath after a while they stand together and talk, then
## start again. Built by the settlement; the children are Villagers it steers (Villager.driven).

const PLAY_R := 17.0               ## m round the plaza's middle they keep to
const CATCH := 0.85                ## m
const RUN := 3.9                   ## m/s
const JOG := 2.6                   ## with whoever is it far off
const CHASE := 4.35                ## the one who is it
const COUNT := 2.2                 ## s: it stands and counts before running
const GAME := Vector2(45.0, 80.0)  ## s: a game, then the rest
const REST := Vector2(14.0, 24.0)
const SEEN := 90.0                 ## m: farther from the hero they stand still (nobody sees them)

const START := ["You're it!", "Can't catch me!", "Not it!", "Last one to the well is it!"]
const CAUGHT := ["Got you! You're it!", "Tag! You're it!", "Caught you!", "Ha! You're it now!"]
const TEASE := ["Too slow!", "Over here!", "You run like a goose!", "Nyah nyah!"]
const TALK := ["Again! Again!", "I'm the fastest in the whole town.", "That didn't count, I tripped.", "Wait... I have a stitch.",
	"When I'm big I'll slay a dragon.", "Did you see the big spider by the well?", "You always run round the well, that's cheating!"]
const HERO := ["Are you a real hero?", "Is that thing heavy? Can I hold it?", "Have you ever fought a dragon?", "Whoa...", "Mother says not to bother you. What's your name?"]

var kids: Array[Villager] = []
var _vel: Array[Vector3] = []
var _it := 0
var _count_until := 0.0
var _resting := true
var _until := 0.0                  ## when the game (or the rest) ends
var _spot := Vector3.ZERO          ## where they stand together
var _say_at := 0.0
var _met := -100.0
var _things: Array = []            ## [place (zone-local), radius]: what they run round
var _rng := RandomNumberGenerator.new()


## `things`: [[place, radius] ...] standing on the plaza.
static func build(town: Node3D, terrain: Terrain, seed: int, robed: bool, things: Array) -> Children:
	var c := Children.new()
	c.name = "Children"
	c._things = things
	c._rng.seed = hash([seed, "children"])
	town.add_child(c)
	var n := 2 + c._rng.randi() % 3
	var first := c._rng.randi() % 2
	for i in n:
		Zone.breathe()
		var v := Villager.new()
		v.look = Villager.child_look(c._rng, "boy" if (i + first) % 2 == 0 else "girl")
		v.tall = Villager.CHILD_TALL
		v.robed = robed
		v.driven = true
		var a := TAU * i / n
		v.setup("child", Vector3(2.0 + cos(a) * 1.2, 0, 4.0 + sin(a) * 1.2), terrain, false, seed + 90 + i)
		town.add_child(v)
		c.kids.append(v)
		c._vel.append(Vector3.ZERO)
	c._spot = Vector3(2.0, 0, 4.0)
	return c


func _process(dt: float) -> void:
	var p := World.player
	if p == null or kids.size() < 2 or p.global_position.distance_to(global_position) > SEEN:
		return
	dt = minf(dt, 0.1)
	var now := Combatant.now()
	if now > _until:
		_resting = not _resting
		var span := REST if _resting else GAME
		_until = now + _rng.randf_range(span.x, span.y)
		_say_at = now + 2.0
		if _resting:
			_spot = _clear_spot()
		else:
			_it = _rng.randi() % kids.size()
			_count_until = now + COUNT
			kids[(_it + 1) % kids.size()].say(START[_rng.randi() % START.size()], 2.5)
	if _resting:
		_rest(p, now, dt)
	else:
		_play(now, dt)


## Somewhere on the plaza with nothing in the way.
func _clear_spot() -> Vector3:
	for k in 20:
		var a := _rng.randf() * TAU
		var q := Vector3(cos(a), 0, sin(a)) * _rng.randf_range(3.0, PLAY_R - 4.0)
		if _things.all(func(t): return Vector2(t[0].x - q.x, t[0].z - q.z).length() > float(t[1]) + 2.5):
			return q
	return Vector3(2.0, 0, 4.0)


func _rest(p: Node3D, now: float, dt: float) -> void:
	var all_there := true
	for i in kids.size():
		var a := TAU * i / kids.size()
		var to := _spot + Vector3(cos(a), 0, sin(a)) * 0.75 - kids[i].position
		to.y = 0.0
		if to.length() > 0.25:
			all_there = false
			_run(i, to.normalized() * minf(JOG, to.length() * 2.0), dt)
		else:
			_run(i, Vector3.ZERO, dt)
			var see := p.global_position - kids[i].global_position
			if see.length() > 5.0:
				see = kids[i].get_parent().global_transform.basis * (_spot - kids[i].position)
			kids[i].turn_to(see, dt)
	if not all_there:
		return
	var near := p.global_position.distance_to(kids[0].global_position) < 5.0
	if near and now - _met > 60.0:
		_met = now
		_say_at = now + 6.0
		kids[_rng.randi() % kids.size()].say(HERO[_rng.randi() % HERO.size()], 3.5)
	elif now > _say_at:
		_say_at = now + _rng.randf_range(5.0, 9.0)
		kids[_rng.randi() % kids.size()].say(TALK[_rng.randi() % TALK.size()], 3.5)


func _play(now: float, dt: float) -> void:
	var it := kids[_it]
	# The one who is it: after the nearest.
	var prey := -1
	var best := INF
	for i in kids.size():
		if i != _it:
			var d := _flat(kids[i].position - it.position).length()
			if d < best:
				best = d
				prey = i
	if now < _count_until:
		_run(_it, Vector3.ZERO, dt)
	else:
		var to := _flat(kids[prey].position + _vel[prey] * 0.35 - it.position)      # (a little ahead of where he is)
		_run(_it, _steer(_it, to.normalized()) * CHASE, dt)
		if best < CATCH:
			it.say(CAUGHT[_rng.randi() % CAUGHT.size()], 2.2)
			if OS.get_cmdline_user_args().has("--children-log"):
				print("TAG t %.1f: %d caught %d" % [now, _it, prey])      # test
			_it = prey
			_count_until = now + COUNT
			_say_at = now + 6.0
			return
	for i in kids.size():
		if i == _it:
			continue
		var away := _flat(kids[i].position - it.position)
		var d := away.length()
		var dir := away.normalized()
		# Not into the edge: along it, back over the middle.
		var out := _flat(kids[i].position)
		var edge := smoothstep(PLAY_R - 6.0, PLAY_R, out.length())
		if edge > 0.0:
			var round := Vector3(-out.z, 0, out.x).normalized()
			round *= 1.0 if round.dot(dir) >= 0.0 else -1.0
			dir = (dir * (1.0 - edge) + round * edge - out.normalized() * edge * 0.6).normalized()
		dir = dir.rotated(Vector3.UP, 0.5 * sin(now * 1.3 + i * 2.1))          # (never quite straight)
		if d > 9.0:
			_run(i, _steer(i, dir) * (JOG if d < 12.0 else 0.0), dt)
			if d > 12.0:
				kids[i].turn_to(kids[i].get_parent().global_transform.basis * -away, dt)
		else:
			_run(i, _steer(i, dir) * RUN, dt)
		if i == prey and now > _say_at and d > 3.0:
			_say_at = now + _rng.randf_range(7.0, 13.0)
			kids[i].say(TEASE[_rng.randi() % TEASE.size()], 2.2)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


## `dir` bent round what stands in the way: the plaza's things, its people, the hero.
func _steer(i: int, dir: Vector3) -> Vector3:
	var at := kids[i].position
	var out := dir
	var blocks := _things.duplicate()
	for c in get_parent().get_children():
		if c is Villager and not c in kids:
			blocks.append([(c as Villager).position, 0.5])
	if World.player:
		blocks.append([(get_parent() as Node3D).to_local(World.player.global_position), 0.6])
	for k in kids.size():
		if k != i and k != _it and i != _it:
			blocks.append([kids[k].position, 0.3])
	for b: Array in blocks:
		var to := _flat((b[0] as Vector3) - at)
		var gap := to.length() - float(b[1])
		if gap > 2.2:
			continue
		var n := to.normalized()
		var ahead := dir.dot(n)
		if ahead > 0.0:
			# Past it on the side he is heading for anyway.
			var side := n.cross(Vector3.UP)
			out += side * (1.0 if side.dot(dir) >= 0.0 else -1.0) * ahead * (2.2 - gap)
		out -= n * maxf(0.0, 0.7 - gap) * 3.0
	return out.normalized()


func _run(i: int, vel: Vector3, dt: float) -> void:
	_vel[i] = _vel[i].lerp(vel, 1.0 - exp(-6.0 * dt))
	if vel == Vector3.ZERO and _vel[i].length() < 0.3:
		_vel[i] = Vector3.ZERO
	var v := kids[i]
	var next := v.position + _vel[i] * dt
	# Never into a thing's own circle, whatever pushed him.
	for b: Array in _things:
		var off := _flat(next - (b[0] as Vector3))
		if off.length() < float(b[1]) and off.length() > 0.01:
			next = (b[0] as Vector3) + off.normalized() * float(b[1])
	v.drive(next, _vel[i], dt)
