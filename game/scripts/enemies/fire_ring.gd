class_name FireRing
extends Node3D
## The Efreet's Ring of Fire (design/dungeons.md): flames rise in a ring of RADIUS m round where
## the hero stood, with one gap; after ARM s, inside the ring the hero burns every TICK s, and
## the flames themselves burn three times as hard (walk out by the gap). Gone after LIFE s, or
## when the Efreet dies.

const RADIUS := 4.6
const GAP := 0.5                ## rad: half the gap's width
const ARM := 1.0
const LIFE := 6.5
const TICK := 0.5

var source: Enemy
var gap_at := 0.0
var _t := 0.0
var _next := ARM
var _flames: Array[CPUParticles3D] = []


static func spawn(p_source: Enemy, at: Vector3) -> void:
	var r := FireRing.new()
	r.source = p_source
	r.gap_at = randf() * TAU
	World.root.add_child(r)
	r.global_position = at
	r._make()


func _make() -> void:
	var n := 26
	for i in n:
		var a := TAU * (i + 0.5) / n
		if absf(angle_difference(a, gap_at)) < GAP + 0.08:
			continue
		var f := DungeonEntrance.flames(1.1, [Color(1.0, 0.6, 0.18), Color(0.7, 0.12, 0.02)])
		f.position = Vector3(cos(a), 0.05, sin(a)) * RADIUS
		f.amount = 16
		add_child(f)
		_flames.append(f)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.2)
	l.light_energy = 2.4
	l.omni_range = RADIUS + 4.0
	l.position.y = 1.0
	add_child(l)
	scale = Vector3(1, 0.2, 1)


func _process(dt: float) -> void:
	_t += dt
	scale.y = clampf(0.2 + _t / ARM, 0.2, 1.0)
	var gone := source == null or not is_instance_valid(source) or source.stats.dead
	if _t > LIFE or gone:
		for f in _flames:
			f.emitting = false
		set_process(false)
		get_tree().create_timer(1.0, false).timeout.connect(queue_free)
		return
	if _t < _next:
		return
	_next += TICK
	var p := World.player
	if p == null or p.stats.dead:
		return
	var d3 := p.global_position - global_position
	var d := Vector2(d3.x, d3.z).length()
	if absf(d3.y) > 2.5:
		return
	var in_gap := absf(angle_difference(atan2(d3.z, d3.x), gap_at)) < GAP
	var power := 0.0
	if absf(d - RADIUS) < 0.7 and not in_gap:
		power = 36.0                  # in the flames
	elif d < RADIUS - 0.7:
		power = 12.0                  # inside the ring
	if power > 0.0:
		var r := source.stats.roll_damage_elem(p.stats, power, "Fire")
		p.stats.take_periodic(r.amount, r.crit, source.stats)
