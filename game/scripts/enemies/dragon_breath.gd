class_name DragonBreath
extends Node3D
## A dragon's breath (EnemyData "breath": its element): a stream from the mouth out over the
## ground in front, `LENGTH` m and widening, for `TIME` s. A child of the dragon (gone with it),
## placed each frame at its mouth (Enemy.mouth) along its facing; every TICK the hero is hurt if
## he stands in the cone, with the element's own sting (burning, poison, a chill, a drain).

const LENGTH := 18.0          ## m the stream reaches past the mouth (with the neck: ~26 m from its middle)
const RANGE := 25.0           ## m from its middle it breathes at a hero (one kiting it is not out of reach)
const HALF_ANGLE := 24.0      ## degrees either side of the dragon's facing
const TIME := 2.4
const TICK := 0.3
const POWER := 30.0           ## per tick (its Magic against the hero's Resistance)

var dragon: Enemy
var element := "Fire"
var _age := 0.0
var _next_tick := 0.25        ## (the first a moment after the stream leaves the mouth)
var _core: GPUParticles3D
var _smoke: GPUParticles3D
var _light: OmniLight3D
var _low := false             ## breathing down on a hero at its feet (close)


static func start(e: Enemy, p_element: String) -> DragonBreath:
	var b := DragonBreath.new()
	b.dragon = e
	b.element = p_element
	b._low = close(e)
	b.top_level = true
	e.add_child(b)
	b._build()
	b._place()
	return b


## The breath's colour by element (the spell colours, deeper: pale ones washed out to white in
## daylight).
const TINT := {"Fire": Color(1.0, 0.38, 0.06), "Ice": Color(0.35, 0.68, 1.0), "Nature": Color(0.26, 0.5, 0.08),
	"Holy": Color(1.0, 0.72, 0.18), "Dark": Color(0.16, 0.05, 0.24)}


func _build() -> void:
	var c: Color = TINT.get(element, SpellFx.color(element))
	var speed := LENGTH / 0.8
	var widen := Curve.new()
	widen.add_point(Vector2(0, 0.25))
	widen.add_point(Vector2(0.4, 1.4))
	widen.add_point(Vector2(1, 3.2))         # (narrow at the mouth, wide out over the ground: a cone)
	var wt := CurveTexture.new()
	wt.curve = widen
	# The stream in its colour, drawn over (added up, it washed out white in daylight).
	_core = SpellFx.particles(260, 0.8, 0.8, Color(c.r, c.g, c.b, 0.85), c.darkened(0.35), false, 9.0, Vector2(speed * 0.85, speed), Vector3(0, -1.0, 0), 0.15)
	var pm := _core.process_material as ParticleProcessMaterial
	pm.direction = Vector3(0, 0, -1)
	pm.scale_curve = wt
	add_child(_core)
	# A hot heart to the stream for the shining elements (fire, light, frost); a murk trailing
	# off it for the dark ones (shadow, poison).
	if element in ["Fire", "Holy", "Ice"]:
		var hot := c.lightened(0.6)
		_smoke = SpellFx.particles(160, 0.55, 0.45, Color(hot.r, hot.g, hot.b, 1.0), c, true, 5.0, Vector2(speed * 0.9, speed * 1.05), Vector3.ZERO, 0.08)
	else:
		var murk := c.darkened(0.5)
		_smoke = SpellFx.particles(90, 1.3, 1.6, Color(murk.r, murk.g, murk.b, 0.5), murk, false, 14.0, Vector2(speed * 0.55, speed * 0.75), Vector3(0, 0.8, 0), 0.25)
	var spm := _smoke.process_material as ParticleProcessMaterial
	spm.direction = Vector3(0, 0, -1)
	spm.scale_curve = wt
	add_child(_smoke)
	_light = OmniLight3D.new()
	_light.light_color = c
	_light.light_energy = 3.0
	_light.omni_range = LENGTH * 0.7
	_light.position = Vector3(0, 0, -LENGTH * 0.4)
	add_child(_light)
	_core.emitting = true
	_smoke.emitting = true


## The hero near enough to be under its jaws (melee and a little more): it breathes down on him
## (the "breath_low" clip, the stream aimed at him) rather than out over his head.
static func close(e: Enemy) -> bool:
	var p := World.player
	if p == null or p.stats.dead:
		return false
	var v := p.global_position - e.global_position
	return Vector2(v.x, v.z).length() < Player.MELEE_RANGE + float(e.data.radius) + 2.5


## At the mouth, aimed along the dragon's facing and down to the ground ahead; at a hero close
## by, down at him (his middle, in front of the dragon).
func _place() -> void:
	var m := dragon.mouth()
	var fwd := -dragon.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var ground := World.height_at(m.x + fwd.x * LENGTH * 0.6, m.z + fwd.z * LENGTH * 0.6)
	var dir := (fwd * LENGTH * 0.6 + Vector3(0, ground + 0.6 - m.y, 0)).normalized()
	# At the hero in front, near or far (down on him at its feet; out after him when he keeps his
	# distance): the stream aimed at his middle.
	var p := World.player
	var at := Vector3.INF
	if p and not p.stats.dead and _in_front(p.global_position):
		at = p.global_position + Vector3(0, 0.6, 0)
	elif _low:
		at = dragon.global_position + fwd * (Player.MELEE_RANGE + float(dragon.data.radius))
	if at != Vector3.INF:
		var to := at - m
		if to.length() > 0.5 and (to.normalized().y < -0.2 or not _low):
			dir = to.normalized()
	global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), m)


func _process(dt: float) -> void:
	if not is_instance_valid(dragon) or dragon.stats.dead or dragon.stats.stunned():
		_stop()
		return
	_age += dt
	_place()
	if _age >= TIME:
		_stop()
		return
	if _age >= _next_tick:
		_next_tick += TICK
		_tick()


func _tick() -> void:
	var p := World.player
	if p == null or p.stats.dead:
		return
	if not _in_front(p.global_position):
		return
	var st := dragon.stats
	var r := st.roll_spell(p.stats, POWER, element)
	p.stats.take_periodic(r.amount, r.crit, st)
	match element:
		"Fire":
			dragon.dot_on(p, "burn", 6.0, Enemy.DOT_POWER * 1.4, "Fire")
		"Nature":
			dragon.dot_on(p, "poison", 12.0, Enemy.DOT_POWER * 1.2)
		"Ice":
			p.stats.slow(3.0, 0.5, "Chilled")
		"Dark":
			st.heal(r.amount)                     # (shadow breath feeds the black dragon)
		"Holy":
			pass                                  # (the hardest stream: no sting after)


## In the stream: in front of the dragon, out to the mouth and LENGTH m on from it, and inside the
## cone, which starts as wide as the dragon (measured from its middle: from the mouth, a hero
## under the jaws was behind it, and the stream went over him).
func _in_front(at: Vector3) -> bool:
	var fwd := -dragon.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var v := at - dragon.global_position
	v.y = 0.0
	var m := dragon.mouth() - dragon.global_position
	var reach := Vector2(m.x, m.z).length() + LENGTH
	var ahead := v.dot(fwd)
	var side := absf(v.dot(fwd.cross(Vector3.UP)))
	return ahead > 0.0 and ahead < reach and side < float(dragon.data.radius) + ahead * tan(deg_to_rad(HALF_ANGLE))


## The stream stops; what is in the air flies on and fades, then it goes.
func _stop() -> void:
	set_process(false)
	if _core:
		_core.emitting = false
		_smoke.emitting = false
	var tw := create_tween()
	tw.tween_property(_light, "light_energy", 0.0, 0.6)
	tw.tween_interval(0.6)
	tw.tween_callback(queue_free)


## The green dragon's Toxic Cloud: a poison fog where the hero stood, `RADIUS` m, `CLOUD_TIME`
## s; each second in it renews the poison. It keeps only the dragon's id (the dragon may be gone
## before the fog: then it poisons as a plain cloud of its level, no more).
class ToxicCloud extends Node3D:
	const RADIUS := 6.0
	const CLOUD_TIME := 9.0
	var source_id := 0
	var _age := 0.0
	var _next := 0.5
	var _fog: GPUParticles3D

	static func spawn(at: Vector3, dragon: Enemy) -> void:
		var c := ToxicCloud.new()
		c.source_id = dragon.get_instance_id()
		World.root.add_child(c)
		c.global_position = at
		var col := SpellFx.color("Nature")
		c._fog = SpellFx.particles(120, 2.2, 3.2, Color(col.r * 0.6, col.g * 0.8, col.b * 0.3, 0.45), Color(0.25, 0.4, 0.1), false, 180.0, Vector2(0.1, 0.5), Vector3(0, 0.25, 0), RADIUS * 0.85)
		var pm := c._fog.process_material as ParticleProcessMaterial
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(RADIUS * 0.8, 0.4, RADIUS * 0.8)
		c._fog.position.y = 0.6
		c.add_child(c._fog)
		c._fog.emitting = true

	func _process(dt: float) -> void:
		_age += dt
		if _age >= CLOUD_TIME:
			_fog.emitting = false
			set_process(false)
			var tw := create_tween()
			tw.tween_interval(2.4)
			tw.tween_callback(queue_free)
			return
		if _age < _next:
			return
		_next += 1.0
		var p := World.player
		var d := instance_from_id(source_id) as Enemy
		if p == null or p.stats.dead or d == null or d.stats.dead:
			return
		if Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < RADIUS:
			d.dot_on(p, "poison", 6.0, Enemy.DOT_POWER * 1.6)
