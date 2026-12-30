class_name DayNight
extends Node
## Day and night (design/game-design.md, 9): one day lasts PERIOD seconds. The sun arcs over
## the sky; after sunset a bluish moon lights the world at a third of the strength, so nights
## stay playable. Sky, fog and ambient light follow. The zone type sets the daytime colors
## (set_zone); the menu can switch the cycle off (fixed morning light).

const PERIOD := 2400.0            ## seconds per day (40 min)
const NIGHT_SKY := [Color(0.03, 0.05, 0.12), Color(0.1, 0.13, 0.24)]
const NIGHT_FOG := Color(0.12, 0.15, 0.24)
const DUSK := Color(1.0, 0.55, 0.3)
const NIGHT_AMBIENT := Color(0.3, 0.38, 0.58)
const DAY_AMBIENT := Color(0.86, 0.92, 1.0)
const DIST_FOG_BEGIN := 85.0      ## m: distance fog (all zone types with it) begins here: the land round the hero clear
const DIST_FOG_END := 230.0       ## m: and is full here
const MIST_BEGIN := 0.18          ## a misty land (its own "fog_end"): begins at this share of its end, near the hero
const DIST_FOG_MAX := 0.97        ## its opacity at the end: the rim mountains only a faint shape
const MOON_SIZE := 4.2            ## degrees across (the real moon: 0.5; a game sky wants it bigger)
const MOON_HALO := 2.6           ## the moon quad in moon diameters (its halo; moon.gdshader halo_size)
const FIXED := 0.36               ## time of day when the cycle is off (morning, sun at ~48°)

static var instance: DayNight

var time := 0.3                   ## 0 = midnight, 0.25 sunrise, 0.5 noon, 0.75 sunset
var enabled := true
var sun: DirectionalLight3D
var env: Environment
var sky: ProceduralSkyMaterial
var _moon: MeshInstance3D
var _moon_mat: ShaderMaterial
var _moon_strength := 0.0
var _clouds: MeshInstance3D
var _cloud_mat: ShaderMaterial
## The deserts' burning sun (zone info "heat", 0..1): a stronger, whiter sun, the brightest sand
## glowing, colours a little bleached, the fill warm from the sand. And a sandstorm (Weather sets
## `storm` 0..1 every frame): thick fog of sand, the sun dimmed to a disc behind it.
var heat := 0.0
var storm := 0.0
const STORM_FOG := Color(0.8, 0.64, 0.44)
const STORM_DENSITY := 0.032
var _sat0 := -1.0
var _con0 := -1.0
var _base := {}                  ## what apply() set, before the storm (fog, sun, ambient)
## Rain (Weather sets `rain` 0..1 every frame): the sky and fog grey, the fog closes in, the
## sun behind heavy cloud. `flash`: lightning, the land lit up for a moment.
var rain := 0.0
var flash := 0.0
const RAIN_FOG := Color(0.4, 0.43, 0.47)
var snowing := false             ## `rain` is snow: the air and sky pale grey-white, not dark grey
const SNOW_FOG := Color(0.72, 0.76, 0.82)
var _rain_sky := 0.0             ## the rain the sky was last drawn with (apply())
var _weather_applied := Vector3(-1, -1, -1)
var _day := {"sun": Color(1, 0.96, 0.88), "energy": 1.45, "sky": [Color(0.32, 0.5, 0.78), Color(0.7, 0.78, 0.86)], "fog": Color(0.68, 0.76, 0.85)}


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


func set_zone(info: Dictionary) -> void:
	_day = {
		"sun": info.sun, "energy": 1.45 * float(info.get("sun_energy", 1.0)),
		"sky": info.get("sky", [Color(0.32, 0.5, 0.78), Color(0.7, 0.78, 0.86)]), "fog": info.fog,
		"fog_density": float(info.get("fog_density", 0.002)),
		"distance_fog": bool(info.get("distance_fog", true)), "fog_end": float(info.get("fog_end", DIST_FOG_END)), "misty": info.has("fog_end"),
		"night_fog": info.get("night_fog", NIGHT_FOG), "night_sky": info.get("night_sky", NIGHT_SKY),
		"clouds": float(info.get("clouds", 0.0)), "cloud_tint": info.get("cloud_tint", Color(1, 1, 1)),
	}
	heat = float(info.get("heat", 0.0))
	apply()


## Sun height in degrees: up to 60° at noon, down to -60° at midnight; days a bit longer.
func elevation() -> float:
	var t := time if enabled else FIXED
	return sin(TAU * (t - 0.25)) * 60.0 + 8.0


## The moon goes the opposite way: it rises in the east just after sunset (MOON_LAG degrees of
## the sun's fall later), stands highest at midnight and sets in the west at dawn.
const MOON_LAG := 4.0


func moon_elevation() -> float:
	return -elevation() - MOON_LAG


## Yaw (degrees) of a body over the sky at phase t (0.25 rising in the east, 0.5 highest, 0.75
## setting in the west): the sun at the time of day, the moon half a day later.
static func _yaw(t: float) -> float:
	return -35.0 - (t - 0.5) * 140.0


## Where the moon is: its rotation as a light's (degrees), pitched down at its elevation.
func moon_rotation() -> Vector3:
	var t := fmod((time if enabled else FIXED) + 0.5, 1.0)
	return Vector3(-maxf(moon_elevation(), 0.5), _yaw(t), 0)


var _applied_at := -1.0


## In a dungeon: no sun, moon or clouds (the time of day goes on).
var indoor := false


func set_indoor(on: bool) -> void:
	indoor = on
	if sun:
		sun.visible = not on
	if _clouds:
		_clouds.visible = not on and float(_day.get("clouds", 0.0)) > 0.001
	if _moon:
		_moon.visible = false
	if not on:
		apply()


func _process(dt: float) -> void:
	if indoor:
		time = fmod(time + (dt / PERIOD if enabled else 0.0), 1.0)
		return
	_moon_process()
	if not enabled:
		if absf(rain - _rain_sky) > 0.04:
			apply()
		elif _weather_changed():
			_weather_apply()
		return
	time = fmod(time + dt / PERIOD, 1.0)
	# Changing the sky re-renders its radiance map: only every ~1.2 s of game time (cost: ~3 FPS
	# when done every frame).
	if absf(time - _applied_at) > 0.0005 or absf(rain - _rain_sky) > 0.04:
		apply()
	elif _weather_changed():
		_weather_apply()


func _weather_changed() -> bool:
	return Vector3(storm, rain, flash).distance_to(_weather_applied) > 0.002


func apply() -> void:
	if sun == null:
		return
	_applied_at = time
	var el := elevation()
	var day := smoothstep(-9.0, 12.0, el)            # 0 night .. 1 day (a long twilight)
	var dusk := clampf(1.0 - absf(el - 4.0) / 14.0, 0.0, 1.0) * day   # orange near the horizon
	# One light, handed over between sun and moon in the twilight: the sun fades as it sinks to
	# the horizon, the moon fades in as it rises; the handover (a jump of direction) happens
	# where both are nearly dark, so neither the light nor the shadows ever snap.
	var mel := moon_elevation()
	var sun_k := smoothstep(-3.0, 8.0, el)
	var moon_k := smoothstep(-3.0, 10.0, mel)
	_moon_strength = smoothstep(-4.0, 3.0, mel) * (1.0 - 0.5 * day)
	var t := time if enabled else FIXED
	if sun_k >= moon_k:
		# The sun: east in the morning, west in the evening (yaw follows the time); reddening
		# and dimming down to nothing as it sets.
		sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
		sun.rotation_degrees = Vector3(-maxf(el, 0.5), _yaw(t), 0)
		var c: Color = _day.sun
		sun.light_color = c.lerp(DUSK, dusk * 0.7 + (1.0 - sun_k) * 0.3)
		sun.light_energy = float(_day.energy) * sun_k
	else:
		# The moon, along its own arc; its light rises with it.
		sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		sun.rotation_degrees = moon_rotation()
		sun.light_color = Color(0.62, 0.72, 1.0)
		sun.light_energy = 0.55 * moon_k
	var sk: Array = _day.sky
	var nsk: Array = _day.get("night_sky", NIGHT_SKY)
	sky.sky_top_color = (nsk[0] as Color).lerp(sk[0], day)
	sky.sky_horizon_color = (nsk[1] as Color).lerp(sk[1], day).lerp(DUSK, dusk * 0.45)
	sky.ground_horizon_color = sky.sky_horizon_color
	env.fog_light_color = (_day.get("night_fog", NIGHT_FOG) as Color).lerp(_day.fog, day).lerp(DUSK, dusk * 0.25)
	# Rain: a grey sky and fog (here, with the sky: redrawn as the rain comes and goes, ~1/s).
	_rain_sky = rain
	if rain > 0.0:
		var grey := (SNOW_FOG if snowing else RAIN_FOG) * lerpf(0.25, 1.0, day)
		sky.sky_top_color = sky.sky_top_color.lerp(grey * 0.6, rain * 0.85)
		sky.sky_horizon_color = sky.sky_horizon_color.lerp(grey * 0.8, rain * 0.8)
		sky.ground_horizon_color = sky.sky_horizon_color
		env.fog_light_color = env.fog_light_color.lerp(grey * 0.82, rain * 0.7)
	var low := World.fog_end > 0.0
	if low or bool(_day.get("distance_fog", true)):
		# Depth fog: dense toward the distance, so the mountains around a zone fade into it
		# (not in the deserts, whose clear air shows the dunes far off). Low quality: the world
		# ends in it (World.set_view). The sky's horizon takes the fog's color so the fogged land
		# runs into it without an edge.
		var end := float(_day.get("fog_end", DIST_FOG_END))
		if low:
			end = minf(end, World.fog_end)
		env.fog_mode = Environment.FOG_MODE_DEPTH
		if low:
			env.fog_depth_begin = end * 0.25
		else:
			env.fog_depth_begin = end * MIST_BEGIN if bool(_day.get("misty", false)) else DIST_FOG_BEGIN
		env.fog_depth_end = end
		env.fog_depth_curve = 1.0 if low else 1.4
		env.fog_density = 1.0 if low else DIST_FOG_MAX
		env.fog_sky_affect = 0.0
		env.fog_aerial_perspective = 0.0
		sky.sky_horizon_color = sky.sky_horizon_color.lerp(env.fog_light_color, 0.85 if low else 1.0)
		sky.ground_horizon_color = sky.sky_horizon_color
		if not low:
			# The fogged mountains have the horizon's color; a wide horizon band reaches up past
			# their tops, so they melt into the sky instead of standing out against its blue.
			sky.sky_curve = 0.45
		sky.ground_bottom_color = env.fog_light_color
	else:
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_aerial_perspective = 0.35
		sky.sky_curve = 0.15
		env.fog_sky_affect = 1.0
		env.fog_density = float(_day.get("fog_density", 0.002))
		sky.ground_bottom_color = Color(0.25, 0.3, 0.2)
	_cloud_colors(day, dusk)
	# At night the sky is nearly black: a bluish ambient fill keeps the world readable.
	# By day a cooler, weaker fill than the warm sun (it was as strong as the sun's own light on
	# the ground: shade came out flat, the meadows one even green); SSAO darkens where things
	# meet the ground.
	env.ambient_light_color = NIGHT_AMBIENT.lerp(Color(1, 0.85, 0.7), dusk * 0.5).lerp(DAY_AMBIENT, day * (1.0 - dusk * 0.5))
	env.ambient_light_sky_contribution = lerpf(0.25, 0.85, day)
	env.ambient_light_energy = lerpf(0.85, 0.72, day)
	if _sat0 < 0.0:
		_sat0 = env.adjustment_saturation
		_con0 = env.adjustment_contrast
	var hd := heat * day
	sun.light_energy *= 1.0 + 0.45 * hd
	sun.light_color = sun.light_color.lerp(Color(1.0, 0.97, 0.9), 0.4 * hd)
	env.ambient_light_color = env.ambient_light_color.lerp(Color(1.0, 0.88, 0.7), 0.45 * hd)
	# Hard, dark shade under a burning sun: less fill, more contrast (brighter alone only bleached).
	env.ambient_light_energy *= 1.0 - 0.3 * hd
	env.glow_enabled = hd > 0.01
	env.glow_intensity = 0.7 * hd
	env.glow_bloom = 0.06 * hd
	env.glow_hdr_threshold = 0.95
	env.glow_strength = 1.1
	env.adjustment_saturation = lerpf(_sat0, 0.98, hd)
	env.adjustment_contrast = _con0 + 0.1 * hd
	env.adjustment_brightness = 1.0 - 0.02 * hd
	env.tonemap_exposure = 1.0
	_base = {"fog": env.fog_density, "fog_color": env.fog_light_color, "aerial": env.fog_aerial_perspective,
		"sun": sun.light_energy, "ambient": env.ambient_light_energy,
		"begin": env.fog_depth_begin, "end": env.fog_depth_end}
	_weather_apply()


## The storm over what apply() set (every frame while it changes: cheap, the sky isn't redrawn).
func _weather_apply() -> void:
	_weather_applied = Vector3(storm, rain, flash)
	if _base.is_empty() or indoor:
		return
	var st := storm
	if env.fog_mode == Environment.FOG_MODE_EXPONENTIAL:
		env.fog_density = lerpf(float(_base.fog), STORM_DENSITY, st)
		env.fog_density = lerpf(env.fog_density, 0.018, rain)
		env.fog_aerial_perspective = lerpf(float(_base.aerial), 0.0, maxf(st, rain))
	else:
		# (the rain closes in: the far land greys out sooner)
		env.fog_depth_begin = float(_base.begin) * (1.0 - 0.7 * rain)
		env.fog_depth_end = float(_base.end) * (1.0 - 0.45 * rain)
	env.fog_light_color = (_base.fog_color as Color).lerp(STORM_FOG * lerpf(0.35, 1.0, clampf(float(_base.sun) / 1.5, 0.0, 1.0)), st * 0.9)
	env.fog_light_color = env.fog_light_color.lerp(Color(0.85, 0.88, 1.0), flash * 0.5)
	_fog_globals()
	sun.light_energy = float(_base.sun) * (1.0 - 0.6 * st) * (1.0 - 0.85 * rain)
	env.ambient_light_energy = float(_base.ambient) * (1.0 + 0.25 * st) * (1.0 - 0.1 * rain) * (1.0 + 3.0 * flash)


## The fog as it is now, for shaders/water (what shows through the water is fogged already).
func _fog_globals() -> void:
	var c := env.fog_light_color.srgb_to_linear() * env.fog_light_energy
	RenderingServer.global_shader_parameter_set("fog_tint", Vector3(c.r, c.g, c.b))
	RenderingServer.global_shader_parameter_set("fog_now", Vector4(0, 0, 0, env.fog_density) if env.fog_mode == Environment.FOG_MODE_EXPONENTIAL
		else Vector4(env.fog_depth_begin, env.fog_depth_end, env.fog_depth_curve, env.fog_density))


## The cloud dome round the camera (shaders/clouds), a little inside the moon's distance so
## the clouds pass in front of it; hidden where a zone has none (the deserts).
func _clouds_process(cam: Camera3D) -> void:
	if _clouds == null:
		_cloud_mat = ShaderMaterial.new()
		_cloud_mat.shader = load("res://shaders/clouds.gdshader")
		# Before everything else see-through: a tree about to go out of sight fades (it is see-through
		# then and hides nothing), and the clouds were drawn over it.
		_cloud_mat.render_priority = -100
		var nt := NoiseTexture2D.new()
		nt.width = 512
		nt.height = 512
		nt.seamless = true
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.008
		fn.fractal_octaves = 4
		nt.noise = fn
		_cloud_mat.set_shader_parameter("noise_tex", nt)
		# Round lumps in three directions (made on another thread, as the one above).
		var bt := NoiseTexture3D.new()
		bt.width = 64
		bt.height = 64
		bt.depth = 64
		bt.seamless = true
		bt.invert = true
		var bn := FastNoiseLite.new()
		bn.noise_type = FastNoiseLite.TYPE_CELLULAR
		bn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		bn.frequency = 0.06
		bn.fractal_octaves = 2
		bt.noise = bn
		_cloud_mat.set_shader_parameter("billow_tex", bt)
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 1.0                 # a flattened dome is enough (only the upper half shows)
		sm.radial_segments = 24
		sm.rings = 12
		_clouds = MeshInstance3D.new()
		_clouds.mesh = sm
		_clouds.material_override = _cloud_mat
		_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_clouds.extra_cull_margin = 16384.0
		add_child(_clouds)
		apply()
	_clouds.visible = float(_day.get("clouds", 0.0)) > 0.001
	if _clouds.visible:
		var r := cam.far * 0.78
		_clouds.global_transform = Transform3D(Basis().scaled(Vector3(r, r * 2.0, r)), cam.global_position)
		_cloud_mat.set_shader_parameter("steps", 9 if World.fog_end > 0.0 else 12)       # (Low quality)
		if sun:
			_cloud_mat.set_shader_parameter("sun_dir", sun.global_basis.z)


## The moon in the sky at night, where its light comes from: a quad far out (inside the camera's
## far plane, so hills and trees in front hide it), facing the camera, not fogged. The sky's own
## disc for the light is off at night (that was the old moon: a blurry white spot).
func _moon_process() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or sun == null:
		return
	if _moon == null:
		_moon_mat = ShaderMaterial.new()
		_moon_mat.shader = load("res://shaders/moon.gdshader")
		_moon_mat.render_priority = -101                  # (behind the clouds)
		_moon_mat.set_shader_parameter("disc", load("res://assets/sky/moon.png"))
		_moon_mat.set_shader_parameter("halo_size", MOON_HALO)
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		_moon = MeshInstance3D.new()
		_moon.mesh = q
		_moon.material_override = _moon_mat
		_moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_moon.extra_cull_margin = 16384.0
		add_child(_moon)
	_clouds_process(cam)
	_moon.visible = _moon_strength > 0.001
	if not _moon.visible:
		return
	var mr := moon_rotation()
	mr.x = -moon_elevation()                                      # the disc itself sinks below the horizon
	var dir := Basis.from_euler(mr * PI / 180.0).z                # toward the moon
	var dist := cam.far * 0.85
	var across := 2.0 * dist * tan(deg_to_rad(MOON_SIZE) / 2.0) * MOON_HALO
	_moon.global_transform = Transform3D(Basis().scaled(Vector3(across, across, 1.0)), cam.global_position + dir * dist)
	_moon_mat.set_shader_parameter("strength", _moon_strength)


## The clouds' colors with the time of day: white tops and grey undersides by day, warm at
## dusk, dark blue-grey at night; the horizon they fade into is the sky's.
func _cloud_colors(day: float, dusk: float) -> void:
	if _cloud_mat == null:
		return
	var tint: Color = _day.get("cloud_tint", Color(1, 1, 1))
	var lit := Color(0.16, 0.19, 0.27).lerp(Color(1.0, 0.98, 0.95) * tint, day).lerp(Color(1.0, 0.72, 0.5), dusk * 0.6)
	var dark := Color(0.08, 0.1, 0.15).lerp(Color(0.5, 0.525, 0.57) * tint, day).lerp(Color(0.55, 0.42, 0.45), dusk * 0.5)
	_cloud_mat.set_shader_parameter("light", lit)
	_cloud_mat.set_shader_parameter("shade", dark)
	_cloud_mat.set_shader_parameter("horizon", sky.sky_horizon_color)
	_cloud_mat.set_shader_parameter("coverage", lerpf(float(_day.get("clouds", 0.0)), 0.97, rain))
	if rain > 0.0:
		# (heavy, dark rain clouds)
		var cg := SNOW_FOG * 0.9 if snowing else RAIN_FOG
		_cloud_mat.set_shader_parameter("light", lit.lerp(cg * lerpf(0.15, 0.72, day), rain * 0.85))
		_cloud_mat.set_shader_parameter("shade", dark.lerp(cg * lerpf(0.08, 0.42, day), rain * 0.9))


## "06:30" for the menu / HUD.
func clock() -> String:
	var t := time if enabled else FIXED
	var minutes := int(t * 24.0 * 60.0)
	return "%02d:%02d" % [minutes / 60, minutes % 60]
