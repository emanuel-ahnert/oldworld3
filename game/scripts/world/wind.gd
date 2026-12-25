class_name Wind
extends Node
## The wind (one for the whole world, round the hero): which way it blows and how hard, with
## gusts. The trees lean and sway in it, leaves flutter, the grass bends, the clouds drift, and
## the weather goes with it (Weather: rain slanting, snow drifting, sand blowing along it).
##   Calm: a breeze of 1-6 m/s that freshens and slackens over minutes, veering slowly round;
##     by land (zone info "wind": the North's and the coast's windier, the dead lands stiller).
##   In weather it rises (STORM, m/s, by the weather's level) and holds its way while it blows.
## Shader globals (project.godot): wind_dir (its way, x z), wind_speed (m/s), wind_gust (0..1,
## the gusts now), wind_shift (m the air has moved, x z, wrapped at WRAP: the shaders' gust
## cells and veils of rain move with it; their patterns repeat within WRAP, so no seam).
## Flames (camp fires, torches: Wind.lean) lean with it, not indoors. A strong wind is heard
## (sounds/wind; the weather's own sound takes over in a storm).
## Test: --wind S (m/s, held), --wind-dir DEG (its way, held; 0 = toward +x).

const WRAP := 1000.0
const STORM := {"sand": 16.0, "rain": 9.0, "snow": 6.0}
const THUNDER := 12.0                      ## m/s in a thunderstorm

static var instance: Wind
var dir := Vector2(0.8, 0.6)               ## the way it blows (unit, x z)
var speed := 3.0                           ## m/s
var gust := 0.0                            ## 0..1
var shift := Vector2.ZERO                  ## m the air has moved (wrapped)
var clock := 0.0                           ## the swaying's clock (s), faster in a strong wind (wrapped as TIME is)
var travel := 0.0                          ## m along its way (wrapped: the sandstorm's streaks)
var forced_speed := -1.0                   ## test: --wind
var forced_dir := -1000.0                  ## test: --wind-dir (radians)

static var _flames: Array[WeakRef] = []
var _t := 0.0
var _angle := 0.0
var _land := 1.0
var _noise := FastNoiseLite.new()
var _sound: AudioStreamPlayer


func _ready() -> void:
	instance = self
	_noise.seed = randi()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_angle = randf() * TAU
	_t = randf() * 1000.0
	_sound = AudioStreamPlayer.new()
	_sound.stream = load("res://assets/audio/sounds/wind.wav")
	_sound.bus = "SFX"
	_sound.volume_db = -80.0
	add_child(_sound)
	_process(0.0)


func _exit_tree() -> void:
	if _sound:
		_sound.stop()
		_sound.stream = null
	if instance == self:
		instance = null


func _process(dt: float) -> void:
	_t += dt
	var w: Weather = Weather.instance
	var storm := w.level if w else 0.0
	# The land's own wind, eased across (no jump at a zone's edge).
	var zone: Zone = World.zones.zone_at(World.player.global_position) if World.zones and World.player else null
	var land := float(zone.info.get("wind", 1.0)) if zone else 1.0
	_land = move_toward(_land, land, dt * 0.05)
	# Veering slowly round (not while weather blows: it comes from one way).
	if storm < 0.01:
		_angle += _noise.get_noise_1d(_t * 0.004) * 0.012 * dt
	if forced_dir > -999.0:
		_angle = forced_dir
	dir = Vector2(cos(_angle), sin(_angle))
	# A breeze freshening and slackening over minutes, and the weather's own.
	var breeze := lerpf(1.0, 6.0, clampf(0.5 + 0.8 * _noise.get_noise_1d(_t * 0.006 + 300.0), 0.0, 1.0)) * _land
	var strong := 0.0
	if w and w.kind != "":
		strong = THUNDER if w.kind == "rain" and w.thunder else float(STORM.get(w.kind, 0.0))
	var want := lerpf(breeze, maxf(breeze, strong), storm)
	if forced_speed >= 0.0:
		want = forced_speed
	speed = want if dt == 0.0 else move_toward(speed, want, dt * 1.5)
	# Gusts: every few seconds, harder in a strong wind.
	gust = clampf(0.5 + 0.9 * _noise.get_noise_1d(_t * 0.25 + 700.0) + 0.3 * _noise.get_noise_1d(_t * 0.6 + 900.0), 0.0, 1.0)
	var blow := speed * (0.75 + 0.5 * gust)
	shift = Vector2(fposmod(shift.x + dir.x * blow * dt, WRAP), fposmod(shift.y + dir.y * blow * dt, WRAP))
	travel = fposmod(travel + blow * dt, WRAP)
	RenderingServer.global_shader_parameter_set("wind_dir", dir)
	RenderingServer.global_shader_parameter_set("wind_speed", speed)
	RenderingServer.global_shader_parameter_set("wind_gust", gust)
	RenderingServer.global_shader_parameter_set("wind_shift", shift)
	clock = fposmod(clock + dt * (1.0 + 0.6 * force()), 3600.0)
	RenderingServer.global_shader_parameter_set("wind_time", clock)
	_lean_flames(w)
	# Heard from a fresh breeze up, gusting; under the weather's own roar and howl it gives way.
	var indoor := w != null and w.daynight != null and w.daynight.indoor
	var loud := smoothstep(5.0, 15.0, speed) * (0.75 + 0.25 * gust) * (1.0 - storm) * (0.0 if indoor else 1.0)
	if loud > 0.01 and not _sound.playing:
		_sound.play(randf() * 15.0)
	elif loud <= 0.01 and _sound.playing:
		_sound.stop()
	_sound.volume_db = linear_to_db(maxf(loud, 0.0001)) - 6.0


## Flames that lean with the wind: their particles' upward pull (`up`, m/s²) gets a sideways
## push along it.
static func lean(f: CPUParticles3D, up := 1.2) -> void:
	f.set_meta("wind_up", up)
	_flames.append(weakref(f))


func _lean_flames(w: Weather) -> void:
	var indoor := w != null and w.daynight != null and w.daynight.indoor
	var k := 0.0 if indoor else speed * 0.22 * (0.7 + 0.6 * gust)
	for i in range(_flames.size() - 1, -1, -1):
		var f := _flames[i].get_ref() as CPUParticles3D
		if f == null:
			_flames.remove_at(i)
			continue
		f.gravity = Vector3(dir.x * k, float(f.get_meta("wind_up", 1.2)), dir.y * k)


## How far a point `p` (world) of a tree rooted at `root`, `height` m tall, is moved by the wind
## now: shaders/wind's wind_bend and wind_branch, for what sits in it (Birds).
func sway(p: Vector3, root: Vector3, height: float) -> Vector3:
	var f := force()
	var q := (Vector2(root.x, root.z) - shift) * (TAU / 1000.0)
	var g := sin(q.dot(Vector2(11, 7)) + 0.3) * 0.35 + sin(q.dot(Vector2(-9, 16)) + 1.7) * 0.3 \
		+ sin(q.dot(Vector2(23, -19)) + 4.1) * 0.2 + sin(q.dot(Vector2(-31, -27)) + 2.6) * 0.15
	g = clampf(0.5 + g, 0.0, 1.0) * (0.55 + 0.45 * gust)
	var h := clampf((p.y - root.y) / height, 0.0, 1.5)
	var ph := Vector2(root.x, root.z).dot(Vector2(0.37, 0.71))
	var freq := 1.5 / sqrt(maxf(height, 0.8) / 8.0)
	var sw := sin(clock * freq + ph) * 0.65 + sin(clock * freq * 2.3 + ph * 1.7) * 0.25
	var o := (dir * (f * (0.45 + 0.9 * g) + sw * (0.06 + 0.5 * f * g)) + Vector2(-dir.y, dir.x) * sw * (0.03 + 0.12 * f)) * h * h * height * 0.08
	var out := Vector3(o.x, -o.dot(o) / maxf(2.0 * height * maxf(h, 0.1), 0.1), o.y)
	var r := Vector2(p.x - root.x, p.z - root.z).length()
	var s := sin(clock * 2.0 + p.dot(Vector3(0.45, 0.3, 0.55)))
	return out + Vector3(dir.x * 0.5, 1.0, dir.y * 0.5) * s * (0.006 + 0.05 * f * (0.3 + g)) * r


## How hard the wind pushes (0 still .. about 0.7 in a gale): what bends trees and grass.
func force() -> float:
	return speed * speed / (speed * speed + 120.0)
