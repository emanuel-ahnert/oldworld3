class_name DeathAndDecay
extends Node3D
## The death knight bosses' Death and Decay (design/dungeons.md 10b): the ground round where
## the hero stood rots, a red pentagram in a ring of runes burning on it, dark red mist and
## faint skulls rising from it. After ARM s the hero standing in it takes Dark damage every
## TICK s (walk out, and draw the knight out after you). Gone after LIFE s, or when he dies.

const RADIUS := 4.2
const ARM := 1.0
const LIFE := 9.0
const TICK := 0.5
const POWER := 15.0
const RED := Color(1.0, 0.12, 0.06)

var source: Enemy
var _t := 0.0
var _next := ARM
var _mat: ShaderMaterial
var _mist: Array[CPUParticles3D] = []
var _light: OmniLight3D

static var _shader: Shader
static var _skull_mat: StandardMaterial3D


static func spawn(p_source: Enemy, at: Vector3) -> DeathAndDecay:
	var d := DeathAndDecay.new()
	d.source = p_source
	World.root.add_child(d)
	d.global_position = at
	d._make()
	return d


func _make() -> void:
	var ground := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * RADIUS * 2.0
	q.orientation = PlaneMesh.FACE_Y
	ground.mesh = q
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = _ground_shader()
	_mat.set_shader_parameter("fade", 0.0)
	_mat.set_shader_parameter("seed", randf() * 10.0)
	ground.material_override = _mat
	ground.position.y = 0.06
	add_child(ground)
	# Dark red mist over the whole circle, and faint skulls drifting up out of it.
	var mist := DungeonEntrance.flames(1.6, [Color(0.75, 0.06, 0.04), Color(0.12, 0.0, 0.0)])
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	mist.emission_ring_axis = Vector3.UP
	mist.emission_ring_radius = RADIUS * 0.95
	mist.emission_ring_inner_radius = 0.0
	mist.emission_ring_height = 0.05
	mist.amount = 70
	mist.lifetime = 1.6
	mist.gravity = Vector3(0, 0.5, 0)
	mist.initial_velocity_min = 0.2
	mist.initial_velocity_max = 0.6
	mist.position.y = 0.1
	add_child(mist)
	_mist.append(mist)
	var skulls := CPUParticles3D.new()
	skulls.amount = 7
	skulls.lifetime = 2.2
	skulls.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	skulls.emission_ring_axis = Vector3.UP
	skulls.emission_ring_radius = RADIUS * 0.8
	skulls.emission_ring_inner_radius = 0.0
	skulls.emission_ring_height = 0.05
	skulls.direction = Vector3.UP
	skulls.spread = 8.0
	skulls.gravity = Vector3.ZERO
	skulls.initial_velocity_min = 0.5
	skulls.initial_velocity_max = 0.9
	skulls.scale_amount_min = 1.6
	skulls.scale_amount_max = 2.4
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.35, 0.25, 0.0), Color(1.0, 0.3, 0.2, 0.55), Color(0.5, 0.05, 0.03, 0.0)])
	skulls.color_ramp = grad
	var sm: Mesh = CryptDecor.skull_mesh().duplicate()
	sm.surface_set_material(0, _skull_material())
	skulls.mesh = sm
	skulls.position.y = 0.2
	add_child(skulls)
	_mist.append(skulls)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.2, 0.1)
	_light.light_energy = 0.0
	_light.omni_range = RADIUS + 3.0
	_light.position.y = 1.2
	add_child(_light)


func _process(dt: float) -> void:
	_t += dt
	var gone := source == null or not is_instance_valid(source) or source.stats.dead
	var fade := clampf(_t / ARM, 0.0, 1.0) * clampf((LIFE - _t) / 0.8, 0.0, 1.0)
	_mat.set_shader_parameter("fade", fade)
	_light.light_energy = 2.2 * fade
	if _t > LIFE or gone:
		for m in _mist:
			m.emitting = false
		set_process(false)
		var tw := create_tween()
		tw.tween_method(func(v: float): _mat.set_shader_parameter("fade", v), fade, 0.0, 0.6)
		tw.parallel().tween_property(_light, "light_energy", 0.0, 0.6)
		tw.tween_interval(1.4)
		tw.tween_callback(queue_free)
		return
	if _t < _next:
		return
	_next += TICK
	var p := World.player
	if p == null or p.stats.dead:
		return
	var d3 := p.global_position - global_position
	if absf(d3.y) > 2.5 or Vector2(d3.x, d3.z).length() > RADIUS:
		return
	var r := source.stats.roll_damage_elem(p.stats, POWER, "Dark")
	p.stats.take_damage(r.amount, r.crit, source.stats)


## The rotting ground: a ring of runes round a five-pointed star, burning red and slowly
## pulsing, the earth inside dark and smouldering, its edge ragged.
static func _ground_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fade = 0.0;
uniform float seed = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;                  // the circle's radius 1
	float r = length(p);
	float a = atan(p.y, p.x);
	float t = TIME;
	// The star: five points on r = 0.78, each joined to the second next; turning slowly.
	float star = 1e3;
	float rot = t * 0.15 + seed;
	for (int i = 0; i < 5; i++) {
		float a0 = rot + float(i) * 6.2832 / 5.0;
		float a1 = rot + float(i + 2) * 6.2832 / 5.0;
		star = min(star, seg(p, 0.78 * vec2(cos(a0), sin(a0)), 0.78 * vec2(cos(a1), sin(a1))));
	}
	float w = fwidth(r) * 1.5 + 0.004;
	float lines = 1.0 - smoothstep(0.012, 0.012 + w, star);
	lines = max(lines, 1.0 - smoothstep(0.012, 0.012 + w, abs(r - 0.78)));
	lines = max(lines, 1.0 - smoothstep(0.01, 0.01 + w, abs(r - 0.97)));
	// The runes between the two outer rings: short strokes in a ring, turning the other way.
	float ra = a - rot * 0.6;
	float cell = floor(ra / 6.2832 * 36.0);
	float fa = fract(ra / 6.2832 * 36.0);
	float band = step(0.82, r) * step(r, 0.93);
	float h = hash(vec2(cell, seed));
	float stroke = step(abs(fa - 0.5), 0.12 + 0.2 * h) * step(abs(r - 0.875 - (h - 0.5) * 0.03), 0.03 + 0.02 * fract(h * 7.0));
	lines = max(lines, band * stroke * 0.85);
	// The rotting ground: dark, smouldering patches, a ragged edge.
	float n = noise(p * 4.0 + seed + vec2(t * 0.1, -t * 0.07)) * 0.6 + noise(p * 11.0 - t * 0.2) * 0.4;
	float edge = 1.0 - smoothstep(0.9 + 0.08 * n, 1.0, r);
	float pulse = 0.75 + 0.25 * sin(t * 3.0 + r * 6.0);
	vec3 rot_col = mix(vec3(0.05, 0.0, 0.0), vec3(0.45, 0.03, 0.02), smoothstep(0.55, 0.9, n));
	vec3 col = mix(rot_col, vec3(1.0, 0.15, 0.06) * 1.6 * pulse, lines);
	ALBEDO = col;
	ALPHA = clamp((edge * (0.55 + 0.25 * n) + lines * 0.6) * fade, 0.0, 1.0);
}
"""
	return _shader


static func _skull_material() -> StandardMaterial3D:
	if _skull_mat == null:
		_skull_mat = StandardMaterial3D.new()
		_skull_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_skull_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_skull_mat.vertex_color_use_as_albedo = true
	return _skull_mat
