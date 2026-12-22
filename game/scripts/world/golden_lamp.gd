class_name GoldenLamp
extends Node3D
## The golden lamp (design/quests.md): one lying out in the sand of each Desert zone (Spawner),
## an old oil lamp of gold, a glint now and then. Coming near it wakes its djinn (EnemyData
## "djinn"): he rises out of it in blue smoke and attacks. Slain, he leaves the lamp to the hero
## (Player.take_lamp: into the bags, its quest on, to sell to a merchant). With full bags it
## stays where it lies, picked up on walking onto it once there is room. Taken, it is never there
## again (Quests.lamps); the djinn stays beaten (Quests.lamp_freed).

const WAKE := 6.0                 ## m: this close, the djinn comes out
const REACH := 1.8                ## m: this close, the hero takes it (the djinn beaten)
const LENGTH := 0.4               ## m, spout to handle (a little big: seen in the sand)

var zone: Zone
var level := 1
var djinn: Enemy
var _full_said := false
var _glint: MeshInstance3D
var _glint_t := 0.0
const GLINT_EVERY := 2.4          ## s between glints


func setup(p_zone: Zone, p_level: int) -> void:
	zone = p_zone
	level = p_level
	name = "GoldenLamp"
	add_child(model())
	# A glint now and then over it (as GoldenFigure's).
	_glint = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	_glint.mesh = q
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.92, 0.6, 1.0))
	gr.set_color(1, Color(1.0, 0.7, 0.2, 0.0))
	tex.gradient = gr
	gm.albedo_texture = tex
	gm.albedo_color = Color(1, 1, 1, 0)
	_glint.material_override = gm
	_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glint.position = Vector3(0, 0.16, 0)
	add_child(_glint)
	_glint_t = randf() * GLINT_EVERY


## The lamp itself, LENGTH long, its foot on the ground at the origin, the spout toward -Z: a
## round squat belly drawn out into a long spout that tips up at the end, a ring handle at the
## back, a domed lid with a knob, a low foot.
static func model() -> Node3D:
	var root := Node3D.new()
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.76, 0.3)
	gold.metallic = 1.0
	gold.roughness = 0.2
	gold.emission_enabled = true          # (a glint: seen in the sand at dusk too)
	gold.emission = Color(1.0, 0.7, 0.25)
	gold.emission_energy_multiplier = 0.25
	var s := LENGTH / 0.32
	var add := func(mesh: Mesh, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = gold
		mi.position = pos * s
		mi.rotation = rot
		mi.scale = scl * s
		root.add_child(mi)
	# The foot: a low ring.
	var foot := CylinderMesh.new()
	foot.top_radius = 0.035
	foot.bottom_radius = 0.045
	foot.height = 0.02
	add.call(foot, Vector3(0, 0.01, 0.01))
	# The belly: a squat sphere, longer than wide.
	var belly := SphereMesh.new()
	belly.radius = 0.06
	belly.height = 0.12
	add.call(belly, Vector3(0, 0.062, 0.01), Vector3.ZERO, Vector3(1.0, 0.62, 1.35))
	# The spout: two cones, the first drawn out forward and a little up, the tip turned up.
	var sp1 := CylinderMesh.new()
	sp1.top_radius = 0.014
	sp1.bottom_radius = 0.032
	sp1.height = 0.11
	add.call(sp1, Vector3(0, 0.072, -0.1), Vector3(deg_to_rad(-75), 0, 0))
	var sp2 := CylinderMesh.new()
	sp2.top_radius = 0.009
	sp2.bottom_radius = 0.0145
	sp2.height = 0.045
	add.call(sp2, Vector3(0, 0.094, -0.168), Vector3(deg_to_rad(-45), 0, 0))
	var lip := TorusMesh.new()
	lip.inner_radius = 0.006
	lip.outer_radius = 0.012
	add.call(lip, Vector3(0, 0.11, -0.184), Vector3(deg_to_rad(-45), 0, 0))
	# The handle: a ring standing upright at the back, and a curl over it.
	var handle := TorusMesh.new()
	handle.inner_radius = 0.026
	handle.outer_radius = 0.036
	add.call(handle, Vector3(0, 0.075, 0.1), Vector3(0, 0, deg_to_rad(90)))
	var curl := SphereMesh.new()
	curl.radius = 0.008
	curl.height = 0.016
	add.call(curl, Vector3(0, 0.112, 0.112))
	# The lid: a low dome on a collar, a knob on top.
	var collar := CylinderMesh.new()
	collar.top_radius = 0.03
	collar.bottom_radius = 0.034
	collar.height = 0.014
	add.call(collar, Vector3(0, 0.1, 0.02))
	var lid := SphereMesh.new()
	lid.radius = 0.03
	lid.height = 0.03
	lid.is_hemisphere = true
	add.call(lid, Vector3(0, 0.106, 0.02))
	var knob := SphereMesh.new()
	knob.radius = 0.009
	knob.height = 0.018
	add.call(knob, Vector3(0, 0.142, 0.02))
	return root


func _process(dt: float) -> void:
	if _glint:
		_glint_t = fmod(_glint_t + dt, GLINT_EVERY)
		var k := clampf(1.0 - absf(_glint_t - 0.3) / 0.3, 0.0, 1.0)
		(_glint.material_override as StandardMaterial3D).albedo_color.a = 0.12 + k * k * 0.8
	var p := World.player
	if p == null or zone == null:
		return
	var key := Quests.key_of(zone.cell)
	if p.quests.lamp_taken(key):
		queue_free()                       # (picked up before: a loaded game)
		return
	if p.stats.dead:
		return
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
	var level_with := absf(p.global_position.y - global_position.y) < 3.0
	if not p.quests.lamp_freed(key):
		if djinn and not is_instance_valid(djinn):
			djinn = null
		if djinn == null and d < WAKE and level_with:
			_wake()
		return
	# The djinn beaten: the lamp is the hero's to pick up.
	if d < REACH and level_with:
		if not _full_said or p.bag.size() < Items.BAG_SIZE:
			if p.take_lamp(zone, level):
				queue_free()
			else:
				_full_said = true          # (the bags full: said once, tried again once there is room)
	elif d >= REACH:
		_full_said = false


## The djinn out of the lamp: blue smoke pouring from the spout, he rises over it and attacks.
func _wake() -> void:
	var host := get_parent()
	var at := global_position + global_basis * Vector3(0, 0, -1.6)
	at.y = World.height_at(at.x, at.z)
	djinn = Enemy.new()
	djinn.setup("djinn", level + 1, at)
	djinn.no_respawn = true
	djinn.lamp = self
	djinn.prepare()
	host.add_child(djinn)
	djinn.global_position = at
	djinn.home = at
	var pl := World.player
	djinn.look_at(Vector3(pl.global_position.x, at.y, pl.global_position.z))
	if host is Spawner:
		(host as Spawner).zone.enemies.append(djinn)
	World.enemies.append(djinn)
	var spout := global_position + global_basis * Vector3(0, 0.12, -0.18)
	SpellFx.puff(spout, Enemy.DJINN_BLUE)
	SpellFx.puff(at + Vector3(0, 1.2, 0), Enemy.DJINN_BLUE)
	SpellFx.Shatter.burst(at + Vector3(0, 0.8, 0), Enemy.DJINN_BLUE, 1.2)
	Audio.sfx("stat_up", -2.0)
	djinn.callout(WAKE_SAYS.pick_random(), Color(0.6, 0.8, 1.0))
	djinn.engage(false)


const WAKE_SAYS := ["Who dares wake me?", "A thousand years I slept!", "Mortal! Your wish is your death!",
	"You rubbed the wrong lamp."]


## The djinn fell to the hero (Player.on_kill): the lamp is his.
func djinn_slain() -> void:
	var p := World.player
	if p == null or zone == null:
		return
	p.quests.lamps[Quests.key_of(zone.cell)] = "freed"
	djinn = null                       # (it lies dead and gone: Enemy, no respawn)
	if p.take_lamp(zone, level):
		queue_free()
	else:
		_full_said = true
