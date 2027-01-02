class_name Weather
extends Node3D
## The zones' weather (zone info "weather"): now and then it turns, blows for a minute or so and
## clears again, about a tenth of the time.
##   "sand" (the deserts): a sandstorm. The air thick with sand (DayNight.storm: sandy fog, the
##     sun dimmed), streaks of sand blowing through it and a mirage on hot days (shaders/sandstorm,
##     a quad over the screen on the camera), grains and puffs of dust driven past the hero
##     (particles round the camera), its roar and hiss (sounds/sandstorm).
##   "rain" (grassland, the unholy and undead lands): grey and wet (DayNight.rain: the fog closes
##     in, the sun behind heavy cloud), veils of rain (shaders/rain), drops falling round the
##     hero, its hiss (sounds/rain), the land soaking wet and drying after (shader global
##     rain_wet, rain_fall: shaders/terrain, grass, clutter). With zone info "thunder": lightning and thunder.
##   "snow" (the North): snowfall. Pale grey-white air and sky (DayNight.rain with .snowing),
##     white veils of snow (shaders/rain), flakes drifting and tumbling down round the hero, a
##     cold wind (sounds/snowstorm).
## The wind (world/wind.gd) rises with the weather and holds its way while it blows: the rain
## slants with it, the snow drifts along it, the sand blows at its speed.
## Not in dungeons, nor with the options' Weather off (GameMenu.load_weather). Test: --storm [L] (the zone's weather at once, and it stays), --no-storm.

const CALM := Vector2(540.0, 900.0)        ## s between storms
const RISE := 20.0                         ## s to build up, and as long to clear
const BLOW := Vector2(40.0, 80.0)          ## s at full strength
const BOLT := Vector2(6.0, 20.0)           ## s between lightning strikes in a thunderstorm

static var instance: Weather
static var enabled := GameMenu.load_weather()   ## the options' Weather (off: always calm)
var daynight: DayNight
var forced := -1.0                         ## test: a weather level that stays (--storm 1)

var level := 0.0                           ## 0..1 the weather now
var kind := ""                             ## "sand", "rain", "snow" or "" (what the level is of)
var _phase := "calm"
var _left := 0.0
var _bolt := 0.0
var _flash := 0.0
var wet := 0.0                             ## how wet the land is (shader global rain_wet)
var _fall := 0.0
const SOAK := 30.0                         ## s of full rain to soak the land
const DRY := 150.0                         ## s for it to dry again
## Test (--weather-demo): the whole round quickly, over and over (calm, rising, at its height,
## clearing; the land soaking and drying).
var demo := false
var _calm := CALM
var _rise := RISE
var _blow := BLOW
var _soak := SOAK
var _dry := DRY
var thunder := false                       ## a thunderstorm here (the wind blows harder)
var _thunder_in := -1.0
var _thunder_gain := 1.0
var _wind := Vector2(0.8, 0.6)             ## the wind's way (Wind)
var _speed := 3.0                          ## its m/s
var _aimed := Vector3(-1, -1, -1)
var _rng := RandomNumberGenerator.new()
var _overlay: MeshInstance3D
var _mats := {}                            ## kind -> ShaderMaterial of the overlay
var _parts := {}                           ## kind -> [GPUParticles3D]
var _sounds := {}                          ## kind -> AudioStreamPlayer (looped)
var _thunder: AudioStreamPlayer


func _ready() -> void:
	instance = self
	_rng.randomize()
	if demo:
		_calm = Vector2(25.0, 25.0)       # (long enough to dry: the land's own pace stays near)
		_rise = 8.0
		_blow = Vector2(25.0, 25.0)
		_soak = 12.0
		_dry = 20.0
	var noise := Terrain._noise()
	for k in ["sand", "rain", "snow"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/sandstorm.gdshader" if k == "sand" else "res://shaders/rain.gdshader")
		m.set_shader_parameter("noise_tex", noise)
		m.render_priority = 100
		_mats[k] = m
	(_mats.snow as ShaderMaterial).set_shader_parameter("tint", Color(0.8, 0.83, 0.88))   # (white veils of snow)
	(_mats.snow as ShaderMaterial).set_shader_parameter("fall", 1.9)      # (as slow as its flakes: they slant far)
	# (the veils drift with the air, as the flakes do: Wind's shift)
	_overlay = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_overlay.mesh = q
	_overlay.material_override = _mats.sand
	_overlay.extra_cull_margin = 16384.0
	_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_overlay.visible = false
	add_child(_overlay)
	_parts.sand = [
		_particles(1600, 1.8, Vector3(22, 5, 22), 0.07, Color(0.88, 0.75, 0.56, 0.6), 15.0, 24.0, Vector3(0, -0.6, 0), true),
		_particles(70, 4.0, Vector3(26, 3, 26), 4.5, Color(0.86, 0.72, 0.52, 0.2), 7.0, 12.0, Vector3(0, -0.6, 0), false)]
	_parts.rain = [
		_particles(6000, 1.7, Vector3(22, 1, 22), 0.05, Color(0.74, 0.78, 0.84, 0.24), 10.0, 13.0, Vector3.ZERO, true)]
	# Snow: fine flakes, many, of all sizes, and fewer big soft ones falling slower; slow, so
	# long-lived; born all through the air round the camera, not only above it (from up there
	# they took seconds to come into view).
	_parts.snow = [
		_particles(11000, 7.0, Vector3(24, 6, 24), 0.07, Color(0.97, 0.98, 1.0, 0.9), 1.7, 2.6, Vector3.ZERO, false),
		_particles(1200, 9.0, Vector3(22, 6, 22), 0.15, Color(0.97, 0.98, 1.0, 0.8), 1.3, 1.9, Vector3.ZERO, false)]
	(_parts.snow[0].process_material as ParticleProcessMaterial).scale_min = 0.35
	(_parts.snow[0].process_material as ParticleProcessMaterial).scale_max = 1.9
	(_parts.snow[1].process_material as ParticleProcessMaterial).scale_min = 0.7
	(_parts.snow[1].process_material as ParticleProcessMaterial).scale_max = 1.6
	for fp: GPUParticles3D in _parts.snow:
		_flutter(fp.process_material)
	for k in ["sand", "rain", "snow"]:
		var s := AudioStreamPlayer.new()
		s.stream = load("res://assets/audio/sounds/%s.wav" % {"sand": "sandstorm", "rain": "rain", "snow": "snowstorm"}[k])
		s.bus = "SFX"
		s.volume_db = -80.0
		add_child(s)
		_sounds[k] = s
	_thunder = AudioStreamPlayer.new()
	_thunder.stream = load("res://assets/audio/sounds/thunder.wav")
	_thunder.bus = "SFX"
	add_child(_thunder)
	_aim()



## Snow's flutter: a gentle sway (stronger, it swirled the flakes round in circles and up again).
func _flutter(flutter: ParticleProcessMaterial) -> void:
	flutter.turbulence_enabled = true
	flutter.turbulence_noise_strength = 0.5
	flutter.turbulence_noise_scale = 7.0
	flutter.turbulence_noise_speed_random = 0.2
	flutter.turbulence_influence_min = 0.008
	flutter.turbulence_influence_max = 0.025


func _exit_tree() -> void:
	for s: AudioStreamPlayer in _sounds.values() + [_thunder]:
		if s:
			s.stop()
			s.stream = null
	if instance == self:
		instance = null


## Sand blown along the wind or rain falling round the camera: `size` m quads, soft, `color`, at
## `v0`..`v1` m/s; `streak`: thin streaks drawn out along their flight (too fast for the eye to
## see whole).
func _particles(amount: int, life: float, extent: Vector3, size: float, color: Color, v0: float, v1: float,
		gravity: Vector3, streak: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 60, 120))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extent
	pm.spread = 10.0 if gravity != Vector3.ZERO else 4.0
	pm.initial_velocity_min = v0
	pm.initial_velocity_max = v1
	pm.gravity = gravity
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.15, Color(1, 1, 1, 1))
	fade.add_point(0.85, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	p.process_material = pm
	var quad := QuadMesh.new()
	if streak:
		pm.particle_flag_align_y = true          # (the quad's length along the flight)
		quad.size = Vector2(size * 0.4, size * 9.0)
		var sm := ShaderMaterial.new()
		sm.shader = streak_shader()
		sm.set_shader_parameter("tint", color)
		sm.render_priority = 101                 # (over the overlay's air, not under it)
		quad.material = sm
	else:
		quad.size = Vector2(size, size)
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_color = color
		m.render_priority = 101
		var soft := GradientTexture2D.new()
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(0.5, 0.5)
		soft.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		soft.gradient = g
		m.albedo_texture = soft
		quad.material = m
	p.draw_pass_1 = quad
	p.emitting = false
	add_child(p)
	return p


## A quad stood along the particle's flight (its Y), turned round that axis to face the camera.
static func streak_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
uniform vec4 tint : source_color;
uniform float light = 1.0;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 ax = MODEL_MATRIX[1].xyz;
	vec3 side = normalize(cross(ax, CAMERA_POSITION_WORLD - c)) * length(MODEL_MATRIX[0].xyz);
	VERTEX = (VIEW_MATRIX * vec4(c + side * VERTEX.x + ax * VERTEX.y, 1.0)).xyz;
}
void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = tint.rgb * COLOR.rgb * light;
	ALPHA = tint.a * COLOR.a * across * sin(UV.y * PI);
}
"""
	return sh


## The particles' flight from the wind: sand along it at its speed, rain falling and carried
## along nearly as fast, snow floating down and drifting with it.
func _aim() -> void:
	var key := Vector3(_wind.x, _wind.y, _speed)
	if key.distance_to(_aimed) < 0.02:
		return
	_aimed = key
	for p: GPUParticles3D in _parts.sand:
		var pm := p.process_material as ParticleProcessMaterial
		pm.direction = Vector3(_wind.x, 0.05, _wind.y)
		var v := maxf(_speed, 6.0)
		pm.initial_velocity_min = v * (0.85 if p == _parts.sand[0] else 0.45)
		pm.initial_velocity_max = v * (1.3 if p == _parts.sand[0] else 0.7)
	for k in ["rain", "snow"]:
		var fall: float = 10.5 if k == "rain" else 1.9
		var carry: float = _speed * (0.9 if k == "rain" else 0.85)
		var v3 := Vector3(_wind.x * carry, -fall, _wind.y * carry)
		for p: GPUParticles3D in _parts[k]:
			var pm := p.process_material as ParticleProcessMaterial
			pm.direction = v3.normalized()
			var big: bool = k == "snow" and p == _parts.snow[1]      # (the big flakes fall slower)
			pm.initial_velocity_min = v3.length() * (0.85 if not big else 0.7)
			pm.initial_velocity_max = v3.length() * (1.15 if not big else 0.9)


## Where the particles are born round the camera: rain above it, snow all round it (both
## upwind as far as they drift while they fall), sand upwind (it blows in across it).
func _emit_at(k: String, cam_pos: Vector3) -> Vector3:
	var w3 := Vector3(_wind.x, 0, _wind.y)
	match k:
		"sand":
			return cam_pos - w3 * 8.0
		"rain":
			return cam_pos + Vector3(0, 10, 0) - w3 * minf(_speed * 0.9, 14.0)
		_:
			return cam_pos + Vector3(0, 3, 0) - w3 * minf(_speed * 0.85 * 3.0, 22.0)


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var zone: Zone = World.zones.zone_at(World.player.global_position) if World.zones and World.player else null
	var outdoors := zone != null and not (daynight and daynight.indoor)
	var want := String(zone.info.get("weather", "")) if outdoors and (enabled or forced >= 0.0) else ""
	_cycle(dt, want)
	# The land soaks up the rain and dries slowly after it (the shaders' rain_wet: ground, grass).
	var soak := level if kind == "rain" else 0.0
	var w0 := wet
	wet = soak if forced >= 0.0 else move_toward(wet, soak, dt / (_soak if soak > wet else _dry))
	if absf(wet - w0) > 0.0 or Engine.get_process_frames() < 3:
		RenderingServer.global_shader_parameter_set("rain_wet", wet)
	if absf(soak - _fall) > 0.0 or Engine.get_process_frames() < 3:
		_fall = soak
		RenderingServer.global_shader_parameter_set("rain_fall", soak)     # (the drops' rings on it)
	thunder = outdoors and kind == "rain" and bool(zone.info.get("thunder", false))
	_lightning(dt, thunder)
	if Wind.instance:
		_wind = Wind.instance.dir
		_speed = Wind.instance.speed
		_aim()
	var desert := want == "sand"
	if daynight:
		daynight.storm = level if kind == "sand" else 0.0
		daynight.rain = level if kind == "rain" or kind == "snow" else 0.0
		daynight.snowing = kind == "snow"
		daynight.flash = _flash
	var day := 1.0
	if daynight:
		day = smoothstep(-9.0, 12.0, daynight.elevation())
	var light := lerpf(0.18, 1.0, day)
	var heat := (daynight.heat if daynight and desert else 0.0) * day
	var shown := "sand" if kind == "sand" or (kind == "" and desert) else kind
	var on := level > 0.003 or (shown == "sand" and heat > 0.0)
	_overlay.visible = on and cam != null and shown != ""
	if cam and _overlay.visible:
		if _overlay.get_parent() != cam:
			_overlay.reparent(cam, false)
		_overlay.position = Vector3(0, 0, -0.5)
		var m: ShaderMaterial = _mats[shown]
		_overlay.material_override = m
		if shown == "sand":
			m.set_shader_parameter("wind", _wind)
			m.set_shader_parameter("travel", Wind.instance.travel if Wind.instance else 0.0)
			if daynight and daynight.sky:
				m.set_shader_parameter("horizon", daynight.sky.sky_horizon_color)
			m.set_shader_parameter("storm", level if kind == "sand" else 0.0)
			m.set_shader_parameter("heat", heat * (1.0 - level))
			m.set_shader_parameter("light", light)
		else:
			m.set_shader_parameter("rain", level)
			m.set_shader_parameter("light", light * (1.0 + 2.5 * _flash))
	for k: String in _parts:
		var lv := level if k == kind else 0.0
		for p: GPUParticles3D in _parts[k]:
			p.emitting = lv > 0.02
			p.amount_ratio = clampf(lv, 0.0, 1.0)
			if k == "rain":
				(p.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("light", light * (1.0 + 2.0 * _flash))
			elif k == "snow" and lv > 0.0:
				# (the flakes as lit as the day: grey at night, not glowing)
				var fm: StandardMaterial3D = p.draw_pass_1.surface_get_material(0)
				fm.albedo_color = Color(0.97 * light, 0.98 * light, light, 0.9)
			if cam:
				p.global_position = _emit_at(k, cam.global_position)
	for k: String in _sounds:
		var s: AudioStreamPlayer = _sounds[k]
		var lv := level if k == kind else 0.0
		if lv > 0.01 and not s.playing:
			s.play()
		elif lv <= 0.01 and s.playing:
			s.stop()
		s.volume_db = linear_to_db(maxf(lv, 0.0001)) + {"sand": 2.0, "rain": -1.0, "snow": -12.0}[k]


## Calm, rising, blowing, clearing; the zone's kind of weather only (on into another kind of
## land, what there is dies down first).
func _cycle(dt: float, want: String) -> void:
	var zs: Zone = World.zones.zone_at(World.player.global_position) if World.zones and World.player else null
	if want != "" and want == kind and zs and float(zs.info.get("storm", 0.0)) > 0.0 and forced < 0.0:
		# (a story's endless storm: it swells and eases, and never stops)
		level = move_toward(level, float(zs.info.storm) * (0.82 + 0.18 * sin(Time.get_ticks_msec() * 0.00011)), dt / 6.0)
		_phase = "clear"
		_left = 1.0
		return
	if want != kind:
		level = maxf(level - dt / 4.0, 0.0)
		if level <= 0.0:
			kind = want
			_phase = "calm"
			_left = _rng.randf_range(minf(90.0, _calm.x), _calm.y)
		return
	if kind == "":
		return
	if forced >= 0.0:
		level = forced
		return
	_left -= dt
	match _phase:
		"calm":
			level = 0.0
			if _left <= 0.0:
				_phase = "rise"
				_left = _rise
		"rise":
			level = smoothstep(0.0, 1.0, 1.0 - _left / _rise)
			if _left <= 0.0:
				_phase = "blow"
				_left = _rng.randf_range(_blow.x, _blow.y)
		"blow":
			level = 1.0
			if _left <= 0.0:
				_phase = "fall"
				_left = _rise
		"fall":
			level = smoothstep(0.0, 1.0, _left / _rise)
			if _left <= 0.0:
				_phase = "calm"
				_left = _rng.randf_range(_calm.x, _calm.y)


## In a thunderstorm: now and then lightning (a flicker of two or three flashes over the land),
## its thunder after it, sooner and louder the nearer the strike.
func _lightning(dt: float, on: bool) -> void:
	_flash = maxf(_flash - dt * 5.0, 0.0)
	if _thunder_in >= 0.0:
		_thunder_in -= dt
		if _thunder_in < 0.0:
			_thunder.volume_db = linear_to_db(_thunder_gain)
			_thunder.play()
	if not on or level < 0.6:
		_bolt = maxf(_bolt, 2.0)
		return
	_bolt -= dt
	if _bolt <= 0.0:
		_bolt = _rng.randf_range(BOLT.x, BOLT.y)
		var near := _rng.randf()
		_flash = lerpf(0.35, 1.0, near)
		_flicker(near)
		_thunder_in = lerpf(3.0, 0.25, near)
		_thunder_gain = lerpf(0.4, 1.0, near)


## (the after-flickers of a strike)
func _flicker(near: float) -> void:
	for i in _rng.randi_range(1, 2):
		await get_tree().create_timer(_rng.randf_range(0.08, 0.22) * (i + 1)).timeout
		if is_inside_tree():
			_flash = maxf(_flash, lerpf(0.25, 0.8, near) * _rng.randf_range(0.6, 1.0))
