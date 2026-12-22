class_name RainDanceFx
extends Node3D
## Rain Dance (shaman): a big dark cloud gathering HEIGHT m above him (lower under a dungeon's
## roof), RADIUS m round, its shadow on the land (SHADE), and rain falling from it with splashes where
## it lands. start() at the channel's beginning, stop() lets the rain end and the cloud thin out.

const RADIUS := 40.0
const HEIGHT := 15.0
const PUFFS := 270
const DROPS := 11000
const SPLASHES := 700
const FALL := 12.0                    ## m/s
## How much of the sun its shadow takes: in a dim light (night, the dark lands), in full daylight.
## (All of it taken, the ground went nearly black.)
const SHADE := [0.3, 0.6]

var _cloud: ShaderMaterial
var _streaks: ShaderMaterial
var _rain: GPUParticles3D
var _splash: GPUParticles3D
var _shade: MeshInstance3D
var _sound: AudioStreamPlayer
var _grown := 0.0
var _loud := 0.0
var _flash := 0.0
var _flash_in := 2.2
var _stopped := false
var _height := HEIGHT


static func start(body: Node3D) -> RainDanceFx:
	var fx := RainDanceFx.new()
	World.root.add_child(fx)
	fx.global_position = body.global_position
	fx._build()
	return fx


func _build() -> void:
	var space := get_world_3d().direct_space_state
	var here := global_position
	if DayNight.instance and DayNight.instance.indoor:
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(here + Vector3(0, 1.8, 0), here + Vector3(0, HEIGHT + 3.0, 0), 1))
		if not up.is_empty():
			_height = clampf(float(up.position.y) - here.y - 1.5, 3.5, HEIGHT)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	# The cloud: puffs spread evenly over the disc, thicker in the middle, a ragged rim.
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = PUFFS
	var flat := _height / HEIGHT
	for i in PUFFS:
		var d := sqrt((i + 0.5) / PUFFS)
		var ang := i * 2.39996 + rng.randf_range(-0.25, 0.25)
		var size := rng.randf_range(12.0, 18.0) * lerpf(1.0, 0.8, d * d)
		var r := d * RADIUS * rng.randf_range(0.96, 1.05)
		var y := _height + rng.randf_range(-1.0, 5.0) * (1.0 - d * d) * flat      # (its middle that high: any higher and the camera behind him misses it)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(cos(ang) * r, y, sin(ang) * r)))
		mm.set_instance_custom_data(i, Color(rng.randf(), d, rng.randf(), 0))
	_cloud = ShaderMaterial.new()
	_cloud.shader = load("res://shaders/rain_cloud.gdshader")
	_cloud.set_shader_parameter("noise_tex", Terrain._noise())
	_cloud.render_priority = 1             # (over the sky's own clouds)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _cloud
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-RADIUS - 12, 0, -RADIUS - 12), Vector3(RADIUS * 2 + 24, HEIGHT + 20, RADIUS * 2 + 24))
	add_child(mi)
	# Its shadow: a disc that only casts one, growing with it.
	_shade = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS - 2.0
	disc.bottom_radius = RADIUS - 2.0
	disc.height = 0.5
	disc.radial_segments = 40
	_shade.mesh = disc
	_shade.position.y = _height + 3.0
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_shade.scale = Vector3(0.02, 1, 0.02)
	add_child(_shade)
	_streaks = ShaderMaterial.new()
	_streaks.shader = Weather.streak_shader()
	_streaks.set_shader_parameter("tint", Color(0.74, 0.79, 0.88, 0.34))
	_streaks.render_priority = 2           # (in front of the cloud and the water)
	_rain = _make_rain()
	add_child(_rain)
	_splash = _make_splashes(space, rng)
	if _splash:
		add_child(_splash)
	_sound = AudioStreamPlayer.new()
	_sound.stream = load("res://assets/audio/sounds/rain.wav")
	_sound.bus = "SFX"
	_sound.volume_db = -80.0
	add_child(_sound)
	_sound.play()
	Audio.sfx("thunder", -12.0, 0.9)


func _make_rain() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = DROPS
	p.lifetime = (_height + 2.0) / FALL
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-RADIUS - 6, -8 - _height, -RADIUS - 6), Vector3(RADIUS * 2 + 12, _height + 16, RADIUS * 2 + 12))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = RADIUS - 2.0
	pm.emission_ring_inner_radius = 0.0
	pm.emission_ring_height = 1.5
	pm.direction = Vector3.DOWN
	pm.spread = 2.0
	pm.initial_velocity_min = FALL * 0.9
	pm.initial_velocity_max = FALL * 1.15
	pm.gravity = Vector3.ZERO
	pm.particle_flag_align_y = true
	pm.scale_min = 0.7
	pm.scale_max = 1.4
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.022, 0.5)
	q.material = _streaks
	p.draw_pass_1 = q
	p.position.y = _height
	p.emitting = false
	return p


## Splashes on whatever lies under the cloud: ground, water's bed or a roof (rays down from it).
func _make_splashes(space: PhysicsDirectSpaceState3D, rng: RandomNumberGenerator) -> GPUParticles3D:
	var pts: Array[Vector3] = []
	var here := global_position
	for i in SPLASHES:
		# (denser near him: far off they are too small to see)
		var r := (RADIUS - 3.0) * pow(rng.randf(), 0.75)
		var a := rng.randf() * TAU
		var at := here + Vector3(cos(a) * r, 0, sin(a) * r)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, _height - 0.5, 0), at - Vector3(0, 12, 0), 1))
		if not hit.is_empty() and (hit.normal as Vector3).y > 0.4:
			pts.append((hit.position as Vector3) - here + Vector3(0, 0.03, 0))
	if pts.is_empty():
		return null
	var img := Image.create(pts.size(), 1, false, Image.FORMAT_RGBF)
	for i in pts.size():
		img.set_pixel(i, 0, Color(pts[i].x, pts[i].y, pts[i].z))
	var p := SpellFx.particles(3400, 0.22, 0.028, Color(0.8, 0.85, 0.93, 0.4), Color(0.7, 0.76, 0.86), false, 50.0, Vector2(0.7, 1.5), Vector3(0, -8, 0), 0.0)
	var pm := p.process_material as ParticleProcessMaterial
	pm.direction = Vector3.UP
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	pm.emission_point_texture = ImageTexture.create_from_image(img)
	pm.emission_point_count = pts.size()
	p.visibility_aabb = AABB(Vector3(-RADIUS, -14, -RADIUS), Vector3(RADIUS * 2, _height + 16, RADIUS * 2))
	p.emitting = false
	return p


func _process(dt: float) -> void:
	_grown = move_toward(_grown, 0.0 if _stopped else 1.0, dt / (2.5 if _stopped else 1.6))
	_loud = move_toward(_loud, 0.0 if _stopped else 1.0, dt / 1.5)
	if not _stopped and _grown > 0.45 and not _rain.emitting:
		_rain.emitting = true
		if _splash:
			_splash.emitting = true
	# Now and then lightning flickers inside it.
	_flash_in -= dt
	if _flash_in <= 0.0 and not _stopped:
		_flash_in = randf_range(2.5, 5.0)
		_flash = 1.0
	_flash = move_toward(_flash, 0.0, dt * 3.0)
	var day := 1.0
	if DayNight.instance:
		day = 0.35 if DayNight.instance.indoor else lerpf(0.16, 1.0, smoothstep(-9.0, 12.0, DayNight.instance.elevation()))
	_cloud.set_shader_parameter("grown", _grown)
	_cloud.set_shader_parameter("light", day)
	_cloud.set_shader_parameter("flash", _flash * _flash * 0.5)
	_streaks.set_shader_parameter("light", lerpf(0.35, 1.0, day))
	_shade.scale = Vector3(maxf(_grown, 0.02), 1, maxf(_grown, 0.02))
	_shade.visible = _grown > 0.05
	# (toward the sun or moon, so that the shadow lies round him and not off to one side)
	var lamp: DirectionalLight3D = DayNight.instance.sun if DayNight.instance else null
	if lamp:
		# (all shadows, not only its own: under it there are no others)
		lamp.shadow_opacity = lerpf(1.0, lerpf(SHADE[0], SHADE[1], smoothstep(0.5, 1.3, lamp.light_energy)), _grown)
		var ray := -lamp.global_transform.basis.z
		var off := Vector3(ray.x, 0, ray.z) * (_shade.position.y / maxf(-ray.y, 0.2))
		_shade.position = Vector3(-off.x, _shade.position.y, -off.z)
	_sound.volume_db = linear_to_db(maxf(_loud, 0.0001)) - 3.0
	if _stopped and _grown <= 0.0 and _loud <= 0.0:
		queue_free()


func stop() -> void:
	_stopped = true
	_rain.emitting = false
	if _splash:
		_splash.emitting = false


func _exit_tree() -> void:
	if DayNight.instance and DayNight.instance.sun:
		DayNight.instance.sun.shadow_opacity = 1.0
	if _sound:
		_sound.stop()
		_sound.stream = null
