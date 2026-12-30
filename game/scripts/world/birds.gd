class_name Birds
extends Node3D
## Birds in a land's trees (zone info "birds": how many keep round the hero; "bird_mix": which, MIX
## otherwise): their kinds: Bird.KINDS. They
## sit on limbs that bear them (Perches) and look about; now and then one flies over to another tree.
## Once in a while, when the hero walks across a bird's way, it changes its mind, flies over him and
## lets something fall on his head (Player.soil), almost straight down, to where he will be if he goes on
## as he does: standing still he is hit, stopping short or turning off he is missed. Then it flies on to its tree.
## Decoration only: no collision, not to be targeted. One per zone (Scatter); only the birds near the hero
## are there at all: one left far behind takes up a tree ahead of him, out of sight.

const SEEN := 110.0            ## m: drawn up to here
const NEAR := Vector2(9.0, 42.0)      ## m from the hero: where one takes up a tree
const LEFT := 62.0             ## m: farther than this, it moves up to the hero at once (waiting for its rest to
                               ## be over, all of them stayed behind a hero who kept running)
const PAST := 24.0             ## m: one he has run past this far, out of his sight, goes ahead of him too
const UP_FROM := 28.0          ## m: no nearer than this it turns up again
const HOP := Vector2(12.0, 40.0)       ## m: how far to the next tree
const REST := Vector2(6.0, 26.0)       ## s on a tree
const SHY := 15.0              ## m: a hero running up this close makes it fly off
const IN_AIR := 7              ## but no more than so many at once (a whole wood of them rose before him)
const OVER := 0.6              ## chance that one near a running hero flies to a tree ahead of him, across his way
const IN_VIEW := 0.27          ## up per m away: his view ends about there
const TO_A_TREE := 3           ## no more on one tree
const SPEED := 8.5             ## m/s
const CROSS := 7.0             ## m: the hero this close to its way ahead is crossing it
const CHANCE := 0.25           ## that it then goes for him (once a flight)
const PAUSE := 240.0           ## s of peace after one did
const CELL := 24.0             ## m, the trees' lookup
const MIX := ["blackbird", "blackbird", "robin", "tit", "pigeon", "pigeon", "pigeon", "magpie", "magpie", "magpie"]
static var test := false       ## --birds: short rests, and every crossing (or any flight near him) is one
static var _peace_until := 0.0

var count := 22
var mix: Array = MIX
var trees: Array = []          ## [mesh -> zone transform, perches (Perches.of), root, height, give in the wind, its MultiMeshInstance3D]
var _cells := {}               ## Vector2i -> [tree index]
var _birds: Array = []         ## Dictionary: node, fits (Perches.set_for), tree, perch, way (flying)
var _drops: Array = []         ## [node, its velocity, the bird's kind, s to go]
var _check := 0.0
var _middles := {}             ## a chunk of trees (MultiMeshInstance3D) -> the middle of its bounds (world)


func _ready() -> void:
	for i in trees.size():
		var o: Vector3 = trees[i][2]
		var c := Vector2i(floori(o.x / CELL), floori(o.z / CELL))
		if not _cells.has(c):
			_cells[c] = []
		_cells[c].append(i)


func _process(dt: float) -> void:
	var p := World.player
	if p == null or trees.is_empty():
		return
	_fall(dt, p)
	var l := to_local(p.global_position)
	var here := World.dungeon == null and absf(l.x) < Terrain.HALF + SEEN and absf(l.z) < Terrain.HALF + SEEN
	visible = here
	if not here:
		return
	_check -= dt
	if _check <= 0.0:
		_check = 0.5
		if _birds.size() < count:
			_add(l)
	var cam := get_viewport().get_camera_3d()
	for b: Dictionary in _birds:
		(b.node as Bird).visible = b.has("way") or cam == null or _tree_seen(b.tree, cam.global_position)
		if b.has("way"):
			_fly(b, dt, p)
		else:
			_sit(b, dt, l)


## Another one, on a tree about; the first ones all over, near the hero too.
func _add(l: Vector3) -> void:
	for i in count - _birds.size():
		var kind: String = mix[randi() % mix.size()]
		var fits := Perches.set_for(Bird.KINDS[kind].size)
		var t := _tree_near(l, NEAR.x, NEAR.y, fits)
		if t < 0:
			return
		var on := _free_perch(t, fits)
		if on < 0:
			continue
		var n := Bird.new()
		add_child(n)
		n.setup(kind)
		var b := {"node": n, "fits": fits}
		_perch(b, t, on)
		n.rotation.y = _facing(b)
		_birds.append(b)


## Whether tree `i` is still drawn, seen from `eye` (a bird on one that has gone would sit in the air):
## most go by their own distance (Scatter.BEYOND), the others a whole chunk at once, by its middle's.
func _tree_seen(i: int, eye: Vector3) -> bool:
	var m: MultiMeshInstance3D = trees[i][5]
	if m.has_meta("dithered"):
		return eye.distance_to(to_global(trees[i][2])) < m.visibility_range_end - Scatter.BEYOND - 6.0
	if not _middles.has(m):
		_middles[m] = m.global_transform * m.get_aabb().get_center()
	return eye.distance_to(_middles[m]) < m.visibility_range_end - m.visibility_range_end_margin * 0.5


## One of a tree's perches for a bird of that set, with no other bird on it or close by (there or coming);
## -1: none (taken, or inside a giant mushroom that grew into the tree). `me`: the bird that asks.
func _free_perch(tree: int, fits: String, me := {}) -> int:
	var all: Array = trees[tree][1][fits]
	var size: float = (trees[tree][0] as Transform3D).basis.get_scale().y
	var taken := []
	for b: Dictionary in _birds:
		if b.tree == tree and not is_same(b, me):
			taken.append(trees[tree][1][b.fits][b.perch][0])
	var hero := to_local(World.player.global_position)
	var high := -1                     # (one above his view)
	var hidden := -1                   # (one he can't see it on, if there is no other)
	var i := randi() % all.size()
	for k in all.size():
		var j := (i + k) % all.size()
		if _smothered(tree, (trees[tree][0] as Transform3D) * (all[j][0] as Vector3)):
			continue
		if not taken.any(func(o): return (o as Vector3).distance_to(all[j][0]) * size < 0.7):
			if not Perches.seen_from(trees[tree][0], all[j], hero):
				hidden = j
				continue
			var v := (trees[tree][0] as Transform3D) * (all[j][0] as Vector3)
			if v.y - hero.y < 2.0 + IN_VIEW * Vector2(v.x - hero.x, v.z - hero.z).length():
				return j
			high = j
	return high if high >= 0 else hidden


## Whether a spot (zone-local) on `tree` is in the cap of another tree, a giant mushroom (they grow through
## each other here and there). Their models are 1 high, the cap the upper half, about round.
func _smothered(tree: int, at: Vector3) -> bool:
	for dx: int in [-1, 0, 1]:
		for dz: int in [-1, 0, 1]:
			for i: int in _cells.get(Vector2i(floori(at.x / CELL) + dx, floori(at.z / CELL) + dz), []):
				if i == tree or not String(trees[i][5].name).begins_with("shroom") or (trees[i][2] as Vector3).distance_to(at) > 14.0:
					continue
				var inv := (trees[i][0] as Transform3D).affine_inverse()
				for up: float in [0.0, 0.45, 0.8]:           # (its feet, its body, its head)
					var q := inv * (at + Vector3(0, up, 0))
					if q.y > -0.05 and q.y < 0.52 and Vector2(q.x, q.z).length() < 0.54 * sqrt(1.0 - pow(maxf(q.y - 0.05, 0.0) / 0.48, 2.0)):
						return true
	return false


## The way a bird faces on its perch.
func _facing(b: Dictionary) -> float:
	return Perches.facing(trees[b.tree][0], trees[b.tree][1][b.fits][b.perch])


## A tree between `lo` and `hi` m from a spot (zone-local) with a perch for a bird of the set `fits`,
## the one of a few that the hero sees best (fewest other trees in between); -1: none found.
func _tree_near(at: Vector3, lo: float, hi: float, fits: String, not_this := -1) -> int:
	var best := -1
	var least := 99
	var found := 0
	for _try in 40:
		var a := randf() * TAU
		var r := lerpf(lo, hi, sqrt(randf()))
		var c: Array = _cells.get(Vector2i(floori((at.x + cos(a) * r) / CELL), floori((at.z + sin(a) * r) / CELL)), [])
		if c.is_empty():
			continue
		var i: int = c[randi() % c.size()]
		var o: Vector3 = trees[i][2]
		var d := Vector2(o.x - at.x, o.z - at.z).length()
		if i != not_this and d >= lo and d <= hi and not (trees[i][1].get(fits, []) as Array).is_empty() \
				and _birds.reduce(func(sum, b): return sum + int(b.tree == i), 0) < TO_A_TREE:
			var n := _between(i)
			if n < least:
				best = i
				least = n
			found += 1
			if least == 0 or found >= 6:
				break
	return best


## How many trees stand between the hero and tree `i`.
func _between(i: int) -> int:
	var h := to_local(World.player.global_position)
	var a := Vector2(h.x, h.z)
	var b := Vector2(trees[i][2].x, trees[i][2].z)
	var n := 0
	var lo := Vector2i((a.min(b) / CELL).floor())
	var hi := Vector2i((a.max(b) / CELL).floor())
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			for k: int in _cells.get(Vector2i(x, z), []):
				var o := Vector2(trees[k][2].x, trees[k][2].z)
				if k != i and o.distance_to(a) > 5.0 and o.distance_to(Geometry2D.get_closest_point_to_segment(o, a, b)) < 4.0:
					n += 1
	return n


func _perch(b: Dictionary, tree: int, perch: int) -> void:
	b.erase("way")
	b.tree = tree
	b.perch = perch
	b.rest = randf_range(REST.x, REST.y) if not test else randf_range(1.0, 5.0)
	if DayNight.instance and DayNight.instance.elevation() < 0.0 and not test:
		b.rest *= 5.0                  # (asleep, mostly)
	var n := b.node as Bird
	n.position = _spot(tree, perch, b.fits)
	n.sit()


## Where a perch is now (zone-local): it goes with its tree in the wind (Wind.sway).
func _spot(tree: int, perch: int, fits: String) -> Vector3:
	var t: Array = trees[tree]
	var v: Vector3 = (t[0] as Transform3D) * (t[1][fits][perch][0] as Vector3)
	if Wind.instance == null:
		return v
	return v + Wind.instance.sway(position_of(v), position_of(t[2]), t[3]) * float(t[4])


## Zone-local -> world (zones are only moved, never turned).
func position_of(v: Vector3) -> Vector3:
	return global_position + v


func _sit(b: Dictionary, dt: float, l: Vector3) -> void:
	var n := b.node as Bird
	n.position = _spot(b.tree, b.perch, b.fits)
	n.rotation.y = lerp_angle(n.rotation.y, _facing(b), 1.0 - exp(-7.0 * dt))      # (a last hop round, across the limb)
	n.idle(dt)
	b.rest -= dt
	var run := World.player.get_real_velocity()        # (not against a fence)
	run.y = 0.0
	var from := Vector3(n.position.x - l.x, 0, n.position.z - l.z)
	var off := from.length()
	if off > LEFT or (off > PAST and run.length() > 2.0 and from.dot(run) < 0.0 and not _in_picture(n)):
		b.look = float(b.get("look", 0.0)) - dt        # (few trees about: not every frame)
		if b.look > 0.0:
			return
		b.look = 0.4
		# Ahead of him, the way he runs, if there is a tree.
		var ahead := l + run.limit_length(1.0) * 24.0
		var t := _tree_near(ahead, 0.0, 36.0, b.fits)
		if t < 0 or Vector2(trees[t][2].x - l.x, trees[t][2].z - l.z).length() < UP_FROM:
			t = _tree_near(l, UP_FROM, NEAR.y, b.fits) if off > LEFT else -1
		var on := _free_perch(t, b.fits) if t >= 0 else -1
		if on >= 0:
			_perch(b, t, on)
			n.rotation.y = _facing(b)
		return
	if off < SHY and run.length() > 2.0 and b.rest > 1.5 and _birds.reduce(func(sum, o): return sum + int(o.has("way") or o.rest < 1.5), 0) < IN_AIR:
		b.rest = minf(b.rest, randf_range(0.0, 1.5))
	if b.rest > 0.0:
		return
	var to := -1
	if off < 45.0 and run.length() > 2.0 and randf() < OVER:
		to = _tree_near(l + run.normalized() * 24.0, 0.0, 20.0, b.fits, b.tree)
	var low := to >= 0
	if to < 0:
		to = _tree_near(n.position, HOP.x, HOP.y, b.fits, b.tree)
	if to < 0:
		b.rest = 10.0
		return
	_take_off(b, to, Vector3.ZERO, low)


func _in_picture(n: Bird) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(n.global_position)


## Off to tree `to`: a curve from here (going `vel` already, or up off the twig) down onto a perch
## there, over the ground between. `low`: swooping down between the trees, where the hero sees it (his view
## ends not far above the horizon).
func _take_off(b: Dictionary, to: int, vel: Vector3, low := false) -> void:
	var n := b.node as Bird
	var on := _free_perch(to, b.fits, b)
	if on < 0:
		b.rest = 1.0
		return
	b.tree = to
	b.perch = on
	var a := n.position
	var d := _spot(to, b.perch, b.fits)
	var len := maxf(a.distance_to(d), 4.0)
	var flat := Vector3(d.x - a.x, 0, d.z - a.z).normalized()
	var top := maxf(a.y, d.y)
	for i: int in 3:
		var m := position_of(a.lerp(d, (i + 1) / 4.0))
		top = maxf(top, World.height_at(m.x, m.z) - global_position.y + 6.0)
	var p1 := a + flat * len * 0.3 + Vector3.UP * (top - a.y + randf_range(1.0, 3.5))
	if vel != Vector3.ZERO:
		p1 = a + vel.normalized() * len * 0.35
	var p2 := d - flat * len * 0.3 + Vector3.UP * (top - d.y + randf_range(1.0, 3.0))
	if low:
		var ground := -INF
		for i: int in 5:
			var m := position_of(a.lerp(d, (i + 1) / 6.0))
			ground = maxf(ground, World.height_at(m.x, m.z) - global_position.y)
		p1 = a + flat * len * 0.25
		p2 = d - flat * len * 0.25
		p1.y = minf(a.y, ground + randf_range(0.8, 2.5))
		p2.y = minf(d.y, ground + randf_range(0.8, 2.5))
	b.way = [a, p1, p2, d]
	b.len = len * 1.1
	b.u = 0.0
	b.speed = maxf(vel.length(), 3.0)
	b.vel = vel
	b.asked = vel != Vector3.ZERO           # (once a flight)
	b.erase("at_him")


func _fly(b: Dictionary, dt: float, p: Player) -> void:
	var n := b.node as Bird
	var was: Vector3 = b.vel
	if b.has("at_him"):
		_dive(b, dt, p)
	else:
		var left: float = (1.0 - b.u) * b.len
		b.speed = move_toward(b.speed, clampf(left * 1.3, 2.5, SPEED), dt * 9.0)
		b.u = minf(1.0, b.u + b.speed * dt / b.len)
		var w: Array = b.way
		var goal := _spot(b.tree, b.perch, b.fits)              # (the twig sways)
		var at := (w[0] as Vector3).bezier_interpolate(w[1], w[2], goal, b.u)
		if dt > 0.0:
			b.vel = (at - n.position) / dt
		n.position = at
		if b.u >= 1.0:
			_perch(b, b.tree, b.perch)
			return
		if not b.asked:
			_crossed(b, p)
	var turned := 0.0
	var v: Vector3 = b.vel
	if dt > 0.0 and Vector2(was.x, was.z).length() > 0.5 and Vector2(v.x, v.z).length() > 0.5:
		turned = Vector2(v.x, v.z).angle_to(Vector2(was.x, was.z)) / dt
	b.bank = lerpf(float(b.get("bank", 0.0)), turned, 1.0 - exp(-6.0 * dt))
	var land := 0.0 if b.has("at_him") else smoothstep(4.0, 0.8, (1.0 - b.u) * b.len)
	n.fly(dt, v, b.bank, land)


## The hero across its way ahead: does it go for him?
func _crossed(b: Dictionary, p: Player) -> void:
	var n := b.node as Bird
	var h := to_local(p.global_position)
	var a := Vector2(n.position.x, n.position.z)
	var goal: Vector3 = b.way[3]
	var on := Geometry2D.get_closest_point_to_segment(Vector2(h.x, h.z), a, Vector2(goal.x, goal.z))
	var off := on.distance_to(Vector2(h.x, h.z))
	var ahead := on.distance_to(a)
	if off > (CROSS if not test else 30.0) or ahead < 5.0 or ahead > 40.0:
		return
	b.asked = true
	if (randf() > CHANCE or Combatant.now() < _peace_until) and not test:
		return
	if not p.can_be_soiled() or not _clear(n, p):
		return
	_peace_until = Combatant.now() + PAUSE
	b.at_him = 0.0
	if test:
		print("BIRD %s goes for him from %.1f m, %.1f m up" % [n.kind, ahead, n.global_position.y - p.global_position.y])


## Nothing solid between it and his head (a roof, a rock, a trunk).
func _clear(n: Bird, p: Player) -> bool:
	var q := PhysicsRayQueryParameters3D.create(n.global_position, p.head_top() + Vector3(0, 0.4, 0), 1)
	q.exclude = [p.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


const DROP_UP := 4.5           ## m over his head it lets go
const DROP_NEAR := 1.0         ## m (level) from the right spot: near enough
const DROP_PULL := 9.8         ## m/s², its fall
const DROP_R := 0.38           ## m: this near his middle line, feet to head, it hits
const DROP_TIME := 4.0         ## s it falls at most
const SPLAT_TIME := 25.0       ## s a miss is seen on the ground


## Where his head will be when something let go at `from` (world) has fallen that deep, if he keeps going
## (not where he jumps to): [the spot, s until then].
func _under(from: Vector3, p: Player) -> Array:
	var head := p.head_top() - Vector3(0, 0.12, 0)
	var go := Vector3(p.velocity.x, 0, p.velocity.z)
	var at := head
	var t := sqrt(2.0 * maxf(from.y - at.y, 0.1) / DROP_PULL)
	if go.length() > 0.4:
		for _i in 3:
			at = head + go * t
			at.y += World.height_at(at.x, at.z) - World.height_at(head.x, head.z)
			t = sqrt(2.0 * maxf(from.y - at.y, 0.1) / DROP_PULL)
	return [at, t]


## Over him, or over the spot he is running to: there it lets go, then on to its tree.
func _dive(b: Dictionary, dt: float, p: Player) -> void:
	var n := b.node as Bird
	b.at_him += dt
	var under := _under(n.global_position, p)
	var spot := to_local(under[0])
	var flat := Vector2(spot.x - n.position.x, spot.z - n.position.z).length()
	var to := spot + Vector3(0, DROP_UP + clampf((flat - 6.0) * 0.25, 0.0, 6.0), 0)
	b.speed = move_toward(b.speed, maxf(SPEED + 1.5, p.velocity.length() + 4.5), dt * 10.0)
	var want := (to - n.position).normalized() * float(b.speed)
	b.vel = (b.vel as Vector3).lerp(want, 1.0 - exp(-(3.0 + 1.5 * float(b.at_him)) * dt))
	n.position += b.vel * dt
	b.look = float(b.get("look", 0.0)) - dt
	var give_up: bool = b.at_him > 7.0 or not p.can_be_soiled()
	if b.look <= 0.0:
		b.look = 0.3
		give_up = give_up or not _clear(n, p)
	var up := n.position.y - spot.y
	if flat < DROP_NEAR and up > DROP_UP * 0.7 and up < DROP_UP * 1.6 and not give_up and _clear(n, p):
		_let_go(n, p)
		give_up = true
	elif give_up and test:
		print("BIRD %s gives up after %.1f s, %.1f m off" % [n.kind, b.at_him, flat])
	if give_up:
		var v := b.vel as Vector3
		v.y = maxf(v.y, 0.0) + v.length() * 0.3
		b.erase("look")
		_take_off(b, b.tree, v)


func _let_go(n: Bird, p: Player) -> void:
	var under := _under(n.global_position, p)
	var at: Vector3 = under[0]
	var v: Vector3 = (at - n.global_position) / float(under[1])      # (hardly any: it is right above the spot)
	v.y = 0.0
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.045
	s.height = 0.2
	s.radial_segments = 8
	s.rings = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.93, 0.92, 0.85)
	m.roughness = 0.3
	s.material = m
	mi.mesh = s
	add_child(mi)
	mi.global_position = n.global_position
	_drops.append([mi, v, n.kind, DROP_TIME])
	if test:
		print("BIRD %s lets go %.1f m over his head, sideways %.1f m/s, he goes %.1f m/s, the spot %.1f m ahead of him" % [n.kind,
			n.global_position.y - p.head_top().y, v.length(), Vector2(p.velocity.x, p.velocity.z).length(), Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length()])


## What was let go, falling: on him, or on whatever stands or lies under it.
func _fall(dt: float, p: Player) -> void:
	for i in range(_drops.size() - 1, -1, -1):
		var d: Array = _drops[i]
		var mi := d[0] as MeshInstance3D
		var v: Vector3 = d[1]
		var from := mi.global_position
		var to := from + v * dt + Vector3.DOWN * (0.5 * DROP_PULL * dt * dt)
		v.y -= DROP_PULL * dt
		d[1] = v
		d[3] -= dt
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		q.exclude = [p.get_rid()]
		var wall := get_world_3d().direct_space_state.intersect_ray(q)
		if not wall.is_empty():
			to = wall.position
		var near := Geometry3D.get_closest_points_between_segments(from, to, p.global_position + Vector3(0, 0.2, 0), p.head_top())
		var hit: bool = near[0].distance_to(near[1]) < DROP_R and p.can_be_soiled()
		mi.global_position = to
		mi.quaternion = Quaternion(Vector3.UP, -v.normalized()) if v.y < 0.0 else Quaternion.IDENTITY      # (drawn out along its way)
		if hit:
			p.soil(false, String(d[2]))
		elif not wall.is_empty():
			_splat(to, wall.normal)
		if hit or not wall.is_empty() or float(d[3]) <= 0.0:
			if test:
				print("BIRD %s, %.1f m from him%s" % ["hit" if hit else "missed", to.distance_to(p.global_position), "" if hit or p.can_be_soiled() else " (he had one on him already)"])
			mi.queue_free()
			_drops.remove_at(i)


## A miss, on the ground or a wall, for a while.
func _splat(at: Vector3, up: Vector3) -> void:
	var s := Decal.new()
	s.texture_albedo = load(Player.SPLAT)
	s.size = Vector3(0.4, 0.4, 0.5)
	s.normal_fade = 0.2
	s.distance_fade_enabled = true
	s.distance_fade_begin = 25.0
	s.distance_fade_length = 10.0
	add_child(s)
	s.global_position = at
	s.quaternion = Quaternion(Vector3.UP, up) * Quaternion(Vector3.UP, randf() * TAU) if up.y > -0.99 else Quaternion.IDENTITY
	Audio.sfx("bird_splat", -14.0)
	var tw := s.create_tween()
	tw.tween_interval(SPLAT_TIME)
	tw.tween_property(s, "modulate:a", 0.0, 3.0)
	tw.tween_callback(s.queue_free)
