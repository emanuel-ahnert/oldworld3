class_name RisingSoul
extends Node3D
## The soul of an enemy killed by the paladin's Absolution: a see-through copy of it in pale blue
## light, in the pose it died in, that hovers over the falling body and rises into the air, gone
## after about two seconds. Only something to look at.
##
## The copy shares the enemy's meshes. Its bones are a snapshot of the ones the renderer last drew,
## and its materials are the enemy's own shaders with a ghostly ending added (_derive), so whatever
## they bend or cut away (goblin heads, skin under clothes, the serpents) stays right.

const TIME := 2.3
const DELAY := 0.15                  ## s: the body has begun to fall
const HOVER := 0.35                  ## m over its place, first
const RISE := 2.6                    ## m it goes up from there
const ALPHA := 0.8

## Any StandardMaterial3D, as a shader _derive can work on.
const PLAIN := "shader_type spatial;
render_mode cull_back;
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	vec4 t = texture(albedo_tex, UV) * tint;
	ALBEDO = t.rgb;
}
"
const HEAD := "
uniform float soul_amount = 0.0;
uniform float soul_foot = 0.0;
uniform float soul_high = 1.8;
float soul_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float soul_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(soul_hash(i), soul_hash(i + vec2(1, 0)), f.x), mix(soul_hash(i + vec2(0, 1)), soul_hash(i + vec2(1, 1)), f.x), f.y);
}
"
## The end of the see-through pass: the enemy's own light and dark in blue, a bright outline, mist
## drifting through it, its feet lost in it.
const TAIL := "
	if (ALPHA < 0.35) { discard; }
	{
		vec3 soul_at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float soul_k = (soul_at.y - soul_foot) / soul_high;
		float soul_lum = smoothstep(0.02, 0.75, sqrt(max(dot(ALBEDO, vec3(0.3, 0.55, 0.15)), 0.0)));
		float soul_rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 2.2);
		float soul_mist = soul_noise(vec2((soul_at.x + soul_at.z) * 3.0, soul_k * 4.0 - TIME * 1.3));
		ALBEDO = mix(vec3(0.02, 0.09, 0.34), vec3(0.16, 0.48, 1.0), soul_lum) + vec3(0.25, 0.55, 0.95) * soul_rim;
		EMISSION = vec3(0.0);
		ALPHA = clamp(0.62 + 0.45 * soul_rim + 0.35 * (soul_mist - 0.5), 0.0, 1.0) * soul_amount * smoothstep(-0.03, 0.25, soul_k + 0.15 * (soul_mist - 0.5));
	}
"
## The end of the pass before it, which only lays down the depth: just the nearest side shows.
const DEPTH_TAIL := "
	if (ALPHA < 0.35) { discard; }
	ALPHA = 0.0;
"

static var _shaders := {}            ## code's hash: [depth pass, see-through pass]
static var _lock := Mutex.new()
static var _warming := -1            ## warm()'s task (WorkerThreadPool)
static var _used: Array[ShaderMaterial] = []
## The shaders the enemies wear: their twins are made ahead (warm), a dozen at once at the first
## kill were a hitch of 0.2 s.
const WORN := ["cloth", "body_slots", "mh_skin", "mh_eye", "fur", "hair", "armor", "metal", "headgear", "robe",
	"plumage", "wing_scales", "serpent", "serpent_eye", "worm", "ghost"]

var _enemy: Enemy
var _mats: Array[ShaderMaterial] = []
var _bones := {}                     ## the enemy's skeleton (RID): the copy's
var _parts: Array[MeshInstance3D] = []
var _light := OmniLight3D.new()
var _high := 1.8
var _from := Vector3.ZERO
var _hips := Vector3.INF
var _t := 0.0


## Called when a paladin who has Absolution enters the world: the shaders on a thread of its own.
static func warm() -> void:
	if _warming >= 0:
		return
	_warming = WorkerThreadPool.add_task(func():
		_derive(PLAIN)
		for n: String in WORN:
			_derive((load("res://shaders/%s.gdshader" % n) as Shader).code)
		# They compile when a material first takes them.
		for pair: Array in _shaders.values():
			for s: Shader in pair:
				var m := ShaderMaterial.new()
				m.shader = s
				_used.append(m), false, "Absolution's souls")


## The world is left: the task is collected and the shaders let go (kept in the static variables past
## the renderer's end, they crashed the game as it quit).
static func cool() -> void:
	if _warming >= 0:
		while not WorkerThreadPool.is_task_completed(_warming):
			OS.delay_msec(2)
			RenderingServer.force_sync()
		WorkerThreadPool.wait_for_task_completion(_warming)
	_warming = -1
	_used.clear()
	_shaders.clear()


static func of(e: Enemy) -> void:
	if e._model == null:
		return
	var soul := RisingSoul.new()
	soul._enemy = e
	World.root.add_child(soul)


func _ready() -> void:
	_from = _enemy.global_position
	global_position = _from
	_high = clampf((_enemy.aim_point().y - _from.y) / 0.7, 0.6, 8.0)
	if _enemy.humanoid:
		_hips = _enemy.humanoid.bone_global("Hips")
	var made := {}                      # the enemy's material: the copy's
	for mi: MeshInstance3D in _enemy._model.find_children("*", "MeshInstance3D", true, false):
		if _shown(mi):
			_copy(mi, made)
	_light.light_color = Color(0.45, 0.7, 1.0)
	_light.light_energy = 0.0
	_light.omni_range = 2.0 + _high
	_light.position.y = _high * 0.5
	add_child(_light)
	_set_amount(0.0)


## Seen on the living enemy (the model itself may be hidden by now: a djinn, a wisp burst).
func _shown(n: Node3D) -> bool:
	while n and n != _enemy._model:
		if not n.visible:
			return false
		n = n.get_parent() as Node3D
	return true


func _copy(mi: MeshInstance3D, made: Dictionary) -> void:
	if mi.mesh == null or mi is WeaponTrail:
		return
	var mats := []
	for i in mi.mesh.get_surface_count():
		var m := mi.get_active_material(i)
		if not made.has(m):
			made[m] = _ghost(m)
		if made[m] == null:
			return                         # (glows and flames are no part of the body)
		mats.append(made[m])
	var c := MeshInstance3D.new()
	c.mesh = mi.mesh
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.custom_aabb = mi.custom_aabb
	c.extra_cull_margin = maxf(mi.extra_cull_margin, 2.0)
	add_child(c)
	c.global_transform = mi.global_transform
	for i in mats.size():
		c.set_surface_override_material(i, mats[i])
	for i in mi.get_blend_shape_count():
		c.set_blend_shape_value(i, mi.get_blend_shape_value(i))
	_parts.append(c)
	var ref := mi.get_skin_reference()
	if ref:
		RenderingServer.instance_attach_skeleton(c.get_instance(), _snapshot(ref.get_skeleton()))


func _snapshot(from: RID) -> RID:
	if not _bones.has(from):
		var n := RenderingServer.skeleton_get_bone_count(from)
		var sk := RenderingServer.skeleton_create()
		RenderingServer.skeleton_allocate_data(sk, n)
		for b in n:
			RenderingServer.skeleton_bone_set_transform(sk, b, RenderingServer.skeleton_bone_get_transform(from, b))
		_bones[from] = sk
	return _bones[from]


## The ghostly twin of a material, or null for what only glows.
func _ghost(m: Material) -> ShaderMaterial:
	var depth: ShaderMaterial
	var pair: Array
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		var code := (m as ShaderMaterial).shader.code
		if code.contains("blend_add"):
			return null
		pair = _derive(code)
		depth = m.duplicate() as ShaderMaterial
	else:
		var b := m as BaseMaterial3D
		if b and (b.blend_mode != BaseMaterial3D.BLEND_MODE_MIX or b.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED):
			return null
		pair = _derive(PLAIN)
		depth = ShaderMaterial.new()
		if b:
			depth.set_shader_parameter("albedo_tex", b.albedo_texture)
			depth.set_shader_parameter("tint", b.albedo_color)
	depth.next_pass = null
	var seen := depth.duplicate() as ShaderMaterial
	depth.shader = pair[0]
	depth.render_priority = 0
	seen.shader = pair[1]
	seen.render_priority = 1
	seen.set_shader_parameter("soul_high", _high)
	depth.next_pass = seen
	_mats.append(seen)
	return depth


static func _derive(code: String) -> Array:
	var key := code.hash()
	_lock.lock()
	var known: Array = _shaders.get(key, [])
	_lock.unlock()
	if known.is_empty():
		var full := _included(code)
		var pair := []
		for seen in [false, true]:
			var s := Shader.new()
			s.code = _with_ending(full, seen)
			pair.append(s)
		known = pair
		_lock.lock()
		_shaders[key] = pair
		_lock.unlock()
	return known


static func _included(code: String) -> String:
	var out := PackedStringArray()
	for line in code.split("\n"):
		if line.strip_edges().begins_with("#include"):
			out.append(_included((load(line.get_slice("\"", 1)) as ShaderInclude).code))
		else:
			out.append(line)
	return "\n".join(out)


static func _with_ending(code: String, seen: bool) -> String:
	var cull := "cull_disabled" if code.contains("cull_disabled") else "cull_back"
	var out := PackedStringArray()
	for line in code.split("\n"):
		var l := line.strip_edges()
		if l.begins_with("render_mode") or l.begins_with("ALPHA_"):      # (cut-outs are cut in the ending)
			continue
		out.append(line)
		if l.begins_with("shader_type"):
			out.append("render_mode blend_mix, unshaded, shadows_disabled, %s, %s;" % [cull, "depth_draw_never" if seen else "depth_draw_always"])
			if seen:
				out.append(HEAD)
	code = "\n".join(out)
	# The closing brace of fragment().
	var at := code.find("{", code.find("void fragment()"))
	var open := 0
	while at < code.length():
		if code[at] == "{":
			open += 1
		elif code[at] == "}":
			open -= 1
			if open == 0:
				break
		at += 1
	return code.insert(at, TAIL if seen else DEPTH_TAIL)


func _set_amount(a: float) -> void:
	for m in _mats:
		m.set_shader_parameter("soul_amount", a * ALPHA)
		m.set_shader_parameter("soul_foot", global_position.y)
	_light.light_energy = 0.9 * a


func _process(dt: float) -> void:
	_t += dt
	var t := clampf((_t - DELAY) / (TIME - DELAY), 0.0, 1.0)
	if t >= 1.0:
		queue_free()
		return
	# It drifts to over the middle of the body as that falls.
	if _hips != Vector3.INF and is_instance_valid(_enemy) and _enemy.stats.dead and _enemy.humanoid:
		var off := (_enemy.humanoid.bone_global("Hips") - _hips).limit_length(1.5)
		off.y = 0.0
		var to := _from + off
		var k := 1.0 - exp(-4.0 * dt)
		global_position.x = lerpf(global_position.x, to.x, k)
		global_position.z = lerpf(global_position.z, to.z, k)
	global_position.y = _from.y + HOVER * smoothstep(0.0, 0.35, t) + RISE * t * t
	_set_amount(smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.6, 1.0, t)))


func _exit_tree() -> void:
	for c in _parts:
		RenderingServer.instance_attach_skeleton(c.get_instance(), RID())
	for sk: RID in _bones.values():
		RenderingServer.free_rid(sk)
	_bones.clear()
