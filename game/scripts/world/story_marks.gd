class_name StoryMark
extends Node3D
## What a story's step has the hero go up to and do something about (StoryWorks "burn", any `what`
## but the grassland's stores and siege engines): beacons are lit and stay so, open graves closed,
## plague carts, sledges, coffins and workshops burnt, ritual circles broken, rifts shut, ice stones
## shattered, statues turned back into people. light() does it; `burnt`: it has been done (built so).

const DONE := {"beacons": "The beacon burns", "graves": "The grave is sealed", "carts": "The cart burns", "circles": "The circle is broken", "rifts": "The rift closes",
	"coffins": "The coffin burns", "icestones": "The stone shatters", "sledges": "The sledge burns", "workshops": "The workshop burns", "statues": "Flesh again!", "frozen": "The ice melts", "boneengines": "It burns"}

var what := "circles"
var terrain: Terrain
var seed := 0
var burnt := false
var tint := Color(0.75, 0.1, 0.08)        ## a circle's or a rift's light
var _gone: Array[Node3D] = []              ## what is there only before it
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = seed
	rotation.y = _rng.randf() * TAU
	match what:
		"beacons": _beacon()
		"graves": _grave()
		"carts": _cart()
		"sledges": _sledge()
		"circles": _circle()
		"rifts": _rift()
		"coffins": _coffin()
		"icestones": _icestone()
		"workshops": _workshop()
		"statues": _statue()
		"frozen": _statue(true)
		"boneengines": _engine()
	if burnt:
		_after(false)


static func _stone(c := Color(0.5, 0.49, 0.46)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/buildings/tex/fieldstone.png")
	m.albedo_color = c * 1.5
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.4
	m.roughness = 0.95
	return m


static func _oak(c := Color(0.55, 0.41, 0.29)) -> StandardMaterial3D:
	return SiegeEngine._timber(c)


func _put(mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE, only_before := false) -> MeshInstance3D:
	var mi := SideQuests.part(self, mesh, m, at, rot, scl)
	mi.visibility_range_end = 220.0
	if only_before:
		_gone.append(mi)
	return mi


func _solid(size: Vector3, at: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.position = at
	b.add_child(cs)
	add_child(b)


func _light(c: Color, e: float, r: float, at: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	l.position = at
	l.distance_fade_enabled = true
	l.distance_fade_begin = 90.0
	l.distance_fade_length = 30.0
	add_child(l)
	return l


func _fire(at: Vector3, big: float) -> CPUParticles3D:
	var f := DungeonEntrance.flames(big)
	f.position = at
	add_child(f)
	return f


# --- each of them -----------------------------------------------------------------------------

func _beacon() -> void:
	# A round stone hearth as high as a man, steps to it, wood piled in an iron basket.
	_put(SideQuests.cyl(1.5, 1.85, 1.9, 10), _stone(), Vector3(0, 0.55, 0))
	_put(SideQuests.cyl(1.68, 1.68, 0.2, 10), _stone(Color(0.6, 0.58, 0.54)), Vector3(0, 1.55, 0))
	for i in 3:
		_put(SideQuests.box(Vector3(1.3, 0.34, 0.5)), _stone(), Vector3(0, 0.1 + 0.3 * i, 2.7 - 0.42 * i))
	var iron := SideQuests.mat(Color(0.13, 0.13, 0.14), 0.6, 0.6)
	for i in 10:
		var a := TAU * i / 10.0
		_put(SideQuests.cyl(0.035, 0.035, 1.1, 6), iron, Vector3(cos(a) * 1.05, 2.15, sin(a) * 1.05), Vector3(sin(a) * 0.18, 0, -cos(a) * 0.18))
	for i in 14:
		var a := _rng.randf() * TAU
		_put(SideQuests.cyl(0.09, 0.11, 1.9, 7), _oak(Color(0.5, 0.36, 0.25)), Vector3(cos(a) * 0.4, 2.2 + 0.03 * i, sin(a) * 0.4), Vector3(_rng.randf_range(0.5, 1.2), a, _rng.randf_range(-0.4, 0.4)))
	_solid(Vector3(2.7, 2.2, 2.7), Vector3(0, 0.6, 0))


func _grave() -> void:
	# A shaft's mouth framed in stone, a slab pushed aside, something green stirring below.
	var s := _stone(Color(0.62, 0.55, 0.42))
	for x: float in [-1.0, 1.0]:
		_put(SideQuests.box(Vector3(0.45, 0.6, 3.4)), s, Vector3(x * 1.1, 0.1, 0))
	for z: float in [-1.0, 1.0]:
		_put(SideQuests.box(Vector3(2.6, 0.6, 0.45)), s, Vector3(0, 0.1, z * 1.6))
	_put(SideQuests.box(Vector3(1.9, 0.06, 2.9)), SideQuests.mat(Color(0.01, 0.01, 0.01), 1.0), Vector3(0, 0.2, 0))
	var slab := _put(SideQuests.box(Vector3(2.5, 0.28, 3.5)), _stone(Color(0.7, 0.62, 0.47)), Vector3(2.2, 0.35, 0.3), Vector3(0, 0.25, -0.24))
	slab.name = "Slab"
	_gone.append(_light(Color(0.5, 1.0, 0.45), 1.6, 6.0, Vector3(0, 0.9, 0)))
	_solid(Vector3(2.7, 0.9, 3.7), Vector3(0, 0, 0))


func _cart() -> void:
	var w := _oak(Color(0.45, 0.36, 0.26))
	_put(SideQuests.box(Vector3(1.7, 0.1, 2.9)), w, Vector3(0, 0.95, 0))
	for x: float in [-1.0, 1.0]:
		_put(SideQuests.box(Vector3(0.07, 0.6, 2.9)), w, Vector3(x * 0.85, 1.25, 0), Vector3(0, 0, -x * 0.12))
		for z: float in [-0.85, 0.85]:
			_put(SideQuests.cyl(0.58, 0.58, 0.09, 18), _oak(Color(0.34, 0.25, 0.17)), Vector3(x * 1.02, 0.55, z), Vector3(0, 0, PI / 2))
			_put(SideQuests.cyl(0.1, 0.1, 0.2, 8), w, Vector3(x * 1.05, 0.55, z), Vector3(0, 0, PI / 2))
	_put(SideQuests.box(Vector3(0.1, 0.1, 2.2)), w, Vector3(0.35, 0.75, 2.2), Vector3(0.22, 0, 0))
	_put(SideQuests.box(Vector3(0.1, 0.1, 2.2)), w, Vector3(-0.35, 0.75, 2.2), Vector3(0.22, 0, 0))
	# Its load under a stained cloth: bundles, nothing one wants to look at closer.
	var cloth := SideQuests.mat(Color(0.42, 0.4, 0.28), 1.0)
	for i in 7:
		_put(SideQuests.ball(0.42), cloth, Vector3(_rng.randf_range(-0.45, 0.45), 1.25 + 0.05 * i, -1.1 + 0.36 * i), Vector3(0, _rng.randf() * TAU, 0), Vector3(1.3, 0.6, 0.8))
	_gone.append(_light(Color(0.7, 0.9, 0.3), 0.7, 5.0, Vector3(0, 1.9, 0)))
	_solid(Vector3(2.1, 1.6, 3.0), Vector3(0, 0.8, 0))


func _sledge() -> void:
	var w := _oak(Color(0.5, 0.38, 0.26))
	for x: float in [-0.7, 0.7]:
		_put(SideQuests.box(Vector3(0.12, 0.14, 3.6)), w, Vector3(x, 0.12, 0))
		_put(SideQuests.box(Vector3(0.12, 0.14, 0.8)), w, Vector3(x, 0.36, 2.05), Vector3(-0.75, 0, 0))
		for z: float in [-1.2, 0.0, 1.2]:
			_put(SideQuests.box(Vector3(0.1, 0.4, 0.1)), w, Vector3(x, 0.34, z))
	_put(SideQuests.box(Vector3(1.7, 0.1, 3.2)), w, Vector3(0, 0.56, 0))
	for i in 5:
		_put(SideQuests.box(Vector3(0.75, 0.6, 0.7)), _oak(Color(0.62, 0.47, 0.32)), Vector3(-0.4 + 0.8 * (i % 2), 0.92 + 0.62 * (i / 4), -1.1 + 0.95 * ((i / 2) % 3)), Vector3(0, _rng.randf_range(-0.2, 0.2), 0))
	for i in 4:
		_put(SideQuests.ball(0.34), SideQuests.mat(Color(0.55, 0.5, 0.42), 1.0), Vector3(_rng.randf_range(-0.5, 0.5), 1.35, _rng.randf_range(-1.0, 0.8)), Vector3.ZERO, Vector3(1.2, 0.7, 0.9))
	_solid(Vector3(1.9, 1.5, 3.4), Vector3(0, 0.75, 0))


func _circle() -> void:
	# A ring and a star drawn on the ground, candles round it, a stone with a bowl in its middle.
	var glow := SideQuests.mat(Color(tint.r, tint.g, tint.b), 1.0, 0.0, 2.2)
	for r: float in [2.9, 2.55]:
		var t := TorusMesh.new()
		t.inner_radius = r - 0.045
		t.outer_radius = r + 0.045
		t.rings = 40
		t.ring_segments = 6
		_put(t, glow, Vector3(0, _h(0, 0) + 0.06, 0), Vector3.ZERO, Vector3(1, 0.4, 1), true)
	for i in 5:
		var a := TAU * i / 5.0
		var b := TAU * (i + 2) / 5.0
		var p := Vector3(cos(a), 0, sin(a)) * 2.5
		var q := Vector3(cos(b), 0, sin(b)) * 2.5
		_put(SideQuests.box(Vector3(0.07, 0.03, p.distance_to(q))), glow, (p + q) * 0.5 + Vector3(0, _h(0, 0) + 0.06, 0), Vector3(0, atan2(q.x - p.x, q.z - p.z), 0), Vector3.ONE, true)
	for i in 9:
		var a := TAU * i / 9.0
		var c := Vector3(cos(a), 0, sin(a)) * 3.2
		var h := _rng.randf_range(0.16, 0.36)
		_put(SideQuests.cyl(0.05, 0.06, h, 8), SideQuests.mat(Color(0.16, 0.1, 0.1), 0.6), c + Vector3(0, _h(c.x, c.z) + h * 0.5, 0))
		_put(SideQuests.ball(0.035), SideQuests.mat(Color(1.0, 0.7, 0.3), 1.0, 0.0, 4.0), c + Vector3(0, _h(c.x, c.z) + h + 0.05, 0), Vector3.ZERO, Vector3(0.8, 1.7, 0.8), true)
	_put(SideQuests.cyl(0.55, 0.7, 0.95, 7), _stone(Color(0.36, 0.34, 0.36)), Vector3(0, 0.4, 0))
	_put(SideQuests.cyl(0.42, 0.2, 0.22, 12), SideQuests.mat(Color(0.3, 0.2, 0.1), 0.4, 0.7), Vector3(0, 0.98, 0))
	_gone.append(_light(tint, 2.4, 9.0, Vector3(0, 1.6, 0)))
	_solid(Vector3(1.2, 1.2, 1.2), Vector3(0, 0.5, 0))


func _h(x: float, z: float) -> float:
	if terrain == null:
		return 0.0
	var w := transform * Vector3(x, 0, z)
	return terrain.height_at(w.x, w.z) - position.y


func _rift() -> void:
	# A tear in the air, flickering, scorched ground and split stones under it.
	var m := ShaderMaterial.new()
	m.shader = rift_shader()
	m.set_shader_parameter("tint", tint)
	var q := QuadMesh.new()
	q.size = Vector2(3.2, 5.4)
	var mi := _put(q, m, Vector3(0, 2.9, 0), Vector3.ZERO, Vector3.ONE, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Tear"
	for i in 9:
		var a := TAU * i / 9.0 + _rng.randf() * 0.4
		var r := _rng.randf_range(1.5, 2.9)
		_put(SideQuests.cyl(0.02, _rng.randf_range(0.25, 0.5), _rng.randf_range(0.8, 2.1), 5), _stone(Color(0.16, 0.13, 0.13)), Vector3(cos(a) * r, 0.4, sin(a) * r), Vector3(sin(a) * 0.5, a, -cos(a) * 0.5))
	_put(SideQuests.cyl(3.0, 3.2, 0.16, 20), SideQuests.mat(Color(0.05, 0.04, 0.04), 1.0), Vector3(0, 0.0, 0))
	_gone.append(_light(tint, 3.5, 13.0, Vector3(0, 2.6, 0)))


static var _rift_sh: Shader

static func rift_shader() -> Shader:
	if _rift_sh == null:
		_rift_sh = Shader.new()
		_rift_sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0, 0.2, 0.05, 1.0);
uniform float open = 1.0;
float n1(float x) { return fract(sin(x * 91.7) * 4371.3); }
float vn(float x) { float i = floor(x); return mix(n1(i), n1(i + 1.0), smoothstep(0.0, 1.0, fract(x))); }
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - c;
	float a = atan(to.x, to.z);
	mat4 r = mat4(vec4(cos(a), 0.0, -sin(a), 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(sin(a), 0.0, cos(a), 0.0), vec4(c, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * r;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float y = p.y;
	float mid = (vn(y * 3.0 + 7.0) - 0.5) * 0.5 + (vn(y * 9.0 + TIME * 1.3) - 0.5) * 0.14;
	float w = 0.34 * open * pow(max(0.0, 1.0 - y * y), 0.7) * (0.75 + 0.35 * vn(y * 5.0 - TIME * 2.0));
	float d = abs(p.x - mid);
	float inner = smoothstep(w, w * 0.3, d);
	float rim = exp(-max(0.0, d - w) * 9.0) * step(0.001, w);
	float e = (1.0 - smoothstep(0.75, 1.0, abs(y))) * (1.0 - smoothstep(0.7, 1.0, abs(p.x)));
	ALBEDO = tint.rgb * (rim * 1.3 + inner * 0.7) * e + vec3(1.0, 0.85, 0.6) * smoothstep(0.09, 0.0, abs(d - w)) * e;
}
"""
	return _rift_sh


func _coffin() -> void:
	var w := SideQuests.mat(Color(0.09, 0.05, 0.05), 0.5)
	var body := PrismMesh.new()
	body.size = Vector3(1, 1, 1)
	_put(SideQuests.box(Vector3(0.95, 0.5, 2.3)), w, Vector3(0, 0.62, 0))
	_put(SideQuests.box(Vector3(1.1, 0.12, 2.45)), w, Vector3(0, 0.92, 0))
	_put(SideQuests.box(Vector3(0.1, 0.05, 1.3)), SideQuests.mat(Color(0.6, 0.45, 0.16), 0.35, 0.9), Vector3(0, 1.0, 0.1))
	_put(SideQuests.box(Vector3(0.55, 0.05, 0.1)), SideQuests.mat(Color(0.6, 0.45, 0.16), 0.35, 0.9), Vector3(0, 1.0, 0.4))
	for z: float in [-0.8, 0.8]:
		_put(SideQuests.box(Vector3(1.4, 0.45, 0.35)), _stone(Color(0.35, 0.34, 0.38)), Vector3(0, 0.16, z))
	for x: float in [-1.1, 1.1]:
		_put(SideQuests.cyl(0.05, 0.16, 1.3, 8), SideQuests.mat(Color(0.12, 0.12, 0.13), 0.5, 0.7), Vector3(x, 0.6, 1.2))
		_put(SideQuests.ball(0.05), SideQuests.mat(Color(1.0, 0.4, 0.25), 1.0, 0.0, 4.0), Vector3(x, 1.32, 1.2), Vector3.ZERO, Vector3(0.8, 1.7, 0.8), true)
	_gone.append(_light(Color(1.0, 0.3, 0.2), 1.0, 6.0, Vector3(0, 1.8, 0.6)))
	_solid(Vector3(1.2, 1.1, 2.5), Vector3(0, 0.5, 0))


func _icestone() -> void:
	var m := SideQuests.mat(Color(0.6, 0.82, 1.0), 0.12, 0.0, 0.35)
	for i in 7:
		var a := TAU * i / 7.0
		var r := 0.0 if i == 0 else _rng.randf_range(0.5, 1.1)
		var h := 4.6 if i == 0 else _rng.randf_range(1.2, 2.8)
		_put(SideQuests.cyl(0.0, 0.62 if i == 0 else 0.34, h, 6), m, Vector3(cos(a) * r, h * 0.5 - 0.3, sin(a) * r), Vector3(sin(a) * 0.3 * minf(1.0, r), a, -cos(a) * 0.3 * minf(1.0, r)), Vector3.ONE, true)
	for i in 8:
		var a := TAU * i / 8.0
		_put(SideQuests.ball(0.35), _stone(Color(0.5, 0.55, 0.62)), Vector3(cos(a) * 1.5, 0.05, sin(a) * 1.5), Vector3(0, a, 0), Vector3(1.2, 0.7, 1.0))
	_gone.append(_light(Color(0.5, 0.8, 1.0), 2.5, 10.0, Vector3(0, 2.4, 0)))
	_solid(Vector3(1.7, 3.0, 1.7), Vector3(0, 1.2, 0))


func _workshop() -> void:
	# A table on trestles with saws and bones, a rack of limbs of wood and bone, a steaming vat.
	var w := _oak(Color(0.4, 0.32, 0.24))
	_put(SideQuests.box(Vector3(2.8, 0.12, 1.2)), w, Vector3(0, 0.95, 0))
	for x: float in [-1.1, 1.1]:
		for z: float in [-0.45, 0.45]:
			_put(SideQuests.box(Vector3(0.12, 1.0, 0.12)), w, Vector3(x, 0.45, z))
	var bone := SideQuests.mat(Color(0.82, 0.77, 0.62), 0.8)
	for i in 8:
		_put(SideQuests.cyl(0.05, 0.05, _rng.randf_range(0.4, 0.8), 6), bone, Vector3(_rng.randf_range(-1.1, 1.1), 1.06, _rng.randf_range(-0.4, 0.4)), Vector3(PI / 2, _rng.randf() * TAU, 0))
	for i in 3:
		_put(SideQuests.ball(0.15), bone, Vector3(-0.9 + 0.8 * i, 1.15, -0.3))
	for x: float in [-1.5, 1.5]:
		_put(SideQuests.cyl(0.07, 0.09, 2.8, 7), w, Vector3(x, 1.3, -1.3))
	_put(SideQuests.cyl(0.06, 0.06, 3.3, 7), w, Vector3(0, 2.6, -1.3), Vector3(0, 0, PI / 2))
	for i in 6:
		_put(SideQuests.cyl(0.05, 0.08, _rng.randf_range(0.7, 1.2), 6), bone, Vector3(-1.2 + 0.48 * i, 2.0, -1.3), Vector3(_rng.randf_range(-0.1, 0.1), 0, _rng.randf_range(-0.15, 0.15)))
	var pot: Node3D = load("res://assets/buildings/grave/cauldron.glb").instantiate()
	TownHouse.dress(pot, "undead", 0, 0.5)
	pot.position = Vector3(2.9, 0, 0.6)
	add_child(pot)
	_gone.append(_light(Color(0.5, 1.0, 0.35), 1.2, 7.0, Vector3(2.4, 1.6, 0.6)))
	_solid(Vector3(3.0, 1.4, 1.5), Vector3(0, 0.6, 0))


func _statue(ice := false) -> void:
	# A man or a woman of white stone on a low base, caught in the middle of a step.
	_put(SideQuests.cyl(0.75, 0.85, 0.4, 12), _stone(Color(0.72, 0.7, 0.66) if not ice else Color(0.75, 0.82, 0.9)), Vector3(0, 0.1, 0))
	var v := Villager.new()
	v.look = {"mh": "female" if seed % 2 == 0 else "male", "mh_skin": Color(0.86, 0.85, 0.82), "mh_pale": 1.0, "mh_eyes": Color(0.72, 0.71, 0.68), "mh_white": Color(0.78, 0.77, 0.74),
		"dress": {"trousers": Color(0.72, 0.71, 0.68), "gear/cloth_robe": Color(0.74, 0.73, 0.7), "gear/belt": Color(0.72, 0.71, 0.68), "shoes": Color(0.72, 0.71, 0.68), ("hair_long" if seed % 2 == 0 else "hair_crop"): Color(0.72, 0.71, 0.68)}}
	v.setup("villager", Vector3.ZERO, terrain, false, seed)
	v.ground = func(_x, _z): return 0.3
	v.process_mode = Node.PROCESS_MODE_DISABLED
	v.name = "Stone"
	add_child(v)
	v.position = Vector3(0, 0.3, 0)
	_gone.append(v)
	if ice:
		var m := SideQuests.mat(Color(0.62, 0.84, 1.0, 0.45), 0.08, 0.0, 0.12)
		_put(SideQuests.cyl(0.55, 0.85, 2.3, 7), m, Vector3(0, 1.3, 0), Vector3(0.04, 0.3, 0.05), Vector3.ONE, true)
		for i in 5:
			var a := TAU * i / 5.0
			_put(SideQuests.cyl(0.0, 0.3, _rng.randf_range(0.8, 1.7), 6), m, Vector3(cos(a) * 0.8, 0.5, sin(a) * 0.8), Vector3(sin(a) * 0.3, a, -cos(a) * 0.3), Vector3.ONE, true)
		_gone.append(_light(Color(0.5, 0.8, 1.0), 1.2, 6.0, Vector3(0, 1.8, 0.8)))



func _engine() -> void:
	var e := SiegeEngine.new()
	e.seed = seed - seed % 2                  # (a catapult)
	add_child(e)
	var bone := SideQuests.mat(Color(0.8, 0.75, 0.6), 0.85)
	for mi in e.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = bone


# --- done -----------------------------------------------------------------------------------------

func light() -> void:
	burnt = true
	_after(true)


func _after(now: bool) -> void:
	match what:
		"beacons":
			_fire(Vector3(0, 2.4, 0), 5.0)
			_light(Color(1.0, 0.6, 0.25), 4.0, 22.0, Vector3(0, 3.6, 0))
			if now:
				Audio.sfx("fireball", -6.0, 0.7)
		"graves":
			var slab: Node3D = get_node("Slab")
			if now:
				Audio.sfx("stone_crash", -6.0, 0.8)
				var tw := create_tween()
				tw.tween_property(slab, "position", Vector3(0, 0.55, 0), 1.1).set_trans(Tween.TRANS_SINE)
				tw.parallel().tween_property(slab, "rotation", Vector3.ZERO, 1.1)
			else:
				slab.position = Vector3(0, 0.55, 0)
				slab.rotation = Vector3.ZERO
			_drop_gone(now)
		"circles", "rifts", "icestones":
			if now:
				Audio.sfx("ice" if what == "icestones" else "fireball", -5.0, 1.2)
				var tw := create_tween()
				for n in _gone:
					if n is OmniLight3D:
						tw.parallel().tween_property(n, "light_energy", 0.0, 0.9)
					elif what == "icestones":
						tw.parallel().tween_property(n, "scale", Vector3(1.3, 0.02, 1.3), 0.35 + _rng.randf() * 0.3).set_trans(Tween.TRANS_BOUNCE)
					elif n.name == "Tear":
						tw.parallel().tween_method(func(v: float): (n.material_override as ShaderMaterial).set_shader_parameter("open", v), 1.0, 0.0, 0.9)
				tw.tween_callback(_drop_gone.bind(false))
			else:
				_drop_gone(false)
		"statues", "frozen":
			if now:
				Audio.sfx("heal", -4.0)
			_drop_gone(false)
			var v := Villager.new()
			var rng := RandomNumberGenerator.new()
			rng.seed = seed
			v.look = Villager.townsfolk_look(rng)
			v.look.mh = "female" if seed % 2 == 0 else "male"
			v.setup("villager", Vector3.ZERO, terrain, false, seed)
			v.ground = func(_x, _z): return 0.3
			add_child(v)
			v.position = Vector3(0, 0.3, 0)
			if now:
				v.say(["I... I was on my way home. What day is it?", "My arms! I can feel my arms!", "I heard everything, all those weeks. Everything."].pick_random(), 5.0)
		_:
			if not now:
				_char()
				return
			Audio.sfx("fireball", -6.0, 0.8)
			var fires: Array[CPUParticles3D] = []
			for q: Vector3 in [Vector3(0, 0.9, 0.2), Vector3(0.7, 1.1, 0.8), Vector3(-0.6, 1.2, -0.7)]:
				fires.append(_fire(q, 3.0))
			var l := _light(Color(1.0, 0.6, 0.25), 3.0, 14.0, Vector3(0, 2.2, 0))
			var tw := create_tween()
			tw.tween_interval(5.0)
			tw.tween_callback(_char)
			tw.tween_interval(14.0)
			tw.tween_property(l, "light_energy", 0.0, 3.0)
			tw.tween_callback(func():
				for f in fires:
					f.emitting = false)


func _drop_gone(_now := false) -> void:
	for n in _gone:
		if is_instance_valid(n):
			n.queue_free()
	_gone.clear()


func _char() -> void:
	_drop_gone()
	var black := SideQuests.mat(Color(0.05, 0.045, 0.04), 1.0)
	for mi in find_children("*", "MeshInstance3D", true, false):
		mi.material_override = black


# --- what stands at a step's place -----------------------------------------------------------------

## A step's "set": things standing where it happens, in `on` (its origin on the ground there).
static func set_piece(on: Node3D, kind: String, t: Terrain, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var put := func(path: String, at: Vector3, size: float, yaw: float) -> Node3D:
		var n: Node3D = load(path).instantiate()
		on.add_child(n)
		Placement.put_on_ground(n, t, on.position + at, size, yaw)
		n.position -= on.position
		Placement.add_box_collision(n)
		return n
	match kind:
		"caravan":
			for i in 2:
				put.call("res://assets/props/wagon_wreck.glb", Vector3(-3.5 + 7.5 * i, 0, 1.0 - 2.0 * i), 4.2, rng.randf_range(-0.3, 0.3) + PI / 2)
			for i in 5:
				put.call("res://assets/props/crate.glb", Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(3.0, 5.0)), rng.randf_range(0.6, 0.9), rng.randf() * TAU)
			for i in 3:
				var v := Villager.new()
				v.look = Villager.townsfolk_look(rng)
				v.setup("villager", on.position + Vector3(-2.0 + 2.0 * i, 0, 2.2), t, false, rng.randi())
				v.ground = func(x: float, z: float) -> float: return t.height_at(x + on.position.x, z + on.position.z) - on.position.y
				v.position = Vector3(-2.0 + 2.0 * i, 0, 2.2)
				on.add_child(v)
		"well":
			Well.build(on, TerrainAt.of(t, Vector2(on.position.x, on.position.z)), Vector3.ZERO, rng.randf() * TAU)
			for c in on.get_children():
				if c is Well:
					c.position.y -= on.position.y
			for i in 3:
				put.call("res://assets/props/crate.glb", Vector3(2.4 + i * 0.9, 0, -1.4), 0.7, rng.randf())
		"tents":
			for i in 3:
				var a := TAU * i / 3.0
				put.call("res://assets/props/tent.glb", Vector3(cos(a), 0, sin(a)) * 7.0, 3.4, atan2(-cos(a), -sin(a)))
			put.call("res://assets/props/campfire.glb", Vector3.ZERO, 1.3, 0.0)
		"ashes":
			# The ground burns here at night: glowing cracks, small flames.
			for i in 12:
				var a := rng.randf() * TAU
				var r := rng.randf_range(1.0, 8.0)
				var p := Vector3(cos(a) * r, 0, sin(a) * r)
				p.y = t.height_at(on.position.x + p.x, on.position.z + p.z) - on.position.y
				SideQuests.part(on, SideQuests.box(Vector3(rng.randf_range(0.8, 2.2), 0.05, 0.13)), SideQuests.mat(Color(1.0, 0.38, 0.08), 1.0, 0.0, 3.0), p + Vector3(0, 0.03, 0), Vector3(0, rng.randf() * TAU, 0))
				if i % 2 == 0:
					var f := DungeonEntrance.flames(1.4)
					f.position = p
					on.add_child(f)
		"garden":
			for i in 7:
				var s := StoryMark.new()
				s.what = "statues"
				s.terrain = t
				s.seed = seed + i * 7 + i
				var a := TAU * i / 7.0 + 0.3
				s.position = Vector3(cos(a), 0, sin(a)) * (4.5 if i % 2 else 7.5)
				s.position.y = t.height_at(on.position.x + s.position.x, on.position.z + s.position.z) - on.position.y
				on.add_child(s)
			for i in 10:
				var a := TAU * i / 10.0
				SideQuests.part(on, SideQuests.box(Vector3(2.4, 0.7, 0.6)), SideQuests.mat(Color(0.16, 0.27, 0.1), 1.0), Vector3(cos(a), 0, sin(a)) * 10.5 + Vector3(0, 0.3, 0), Vector3(0, -a + PI / 2, 0))
		"coach":
			var w := SideQuests.mat(Color(0.05, 0.045, 0.055), 0.35)
			var g := SideQuests.mat(Color(0.5, 0.38, 0.14), 0.35, 0.9)
			SideQuests.part(on, SideQuests.box(Vector3(1.7, 1.7, 2.5)), w, Vector3(0, 1.75, 0))
			SideQuests.part(on, SideQuests.box(Vector3(1.9, 0.14, 2.8)), w, Vector3(0, 2.66, 0))
			SideQuests.part(on, SideQuests.box(Vector3(1.4, 0.5, 0.8)), w, Vector3(0, 1.3, 1.7))
			for x: float in [-1.0, 1.0]:
				SideQuests.part(on, SideQuests.box(Vector3(0.04, 0.6, 0.8)), SideQuests.mat(Color(0.4, 0.05, 0.05), 0.3, 0.0, 0.6), Vector3(x * 0.86, 2.0, 0))
				SideQuests.part(on, SideQuests.box(Vector3(0.05, 0.05, 2.5)), g, Vector3(x * 0.87, 1.5, 0))
				SideQuests.part(on, SideQuests.ball(0.12), SideQuests.mat(Color(1.0, 0.5, 0.25), 1.0, 0.0, 3.0), Vector3(x * 0.95, 2.1, 1.4))
				for z: float in [-1.0, 1.35]:
					var tm := TorusMesh.new()
					tm.inner_radius = 0.5
					tm.outer_radius = 0.6
					SideQuests.part(on, tm, w, Vector3(x * 1.05, 0.6, z), Vector3(0, 0, PI / 2))
					for k in 4:
						SideQuests.part(on, SideQuests.box(Vector3(0.05, 1.1, 0.05)), w, Vector3(x * 1.05, 0.6, z), Vector3(PI * k / 4.0, 0, 0))
			var b := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var s := BoxShape3D.new()
			s.size = Vector3(2.1, 2.8, 3.6)
			cs.shape = s
			cs.position.y = 1.4
			b.add_child(cs)
			on.add_child(b)
		"bier":
			# A burial: the open grave, the bier beside it, two mourners and a priest.
			var earth := SideQuests.mat(Color(0.14, 0.1, 0.07), 1.0)
			SideQuests.part(on, SideQuests.box(Vector3(1.3, 0.08, 2.5)), SideQuests.mat(Color(0.03, 0.025, 0.02), 1.0), Vector3(0, 0.05, 0))
			for i in 8:
				SideQuests.part(on, SideQuests.ball(0.5), earth, Vector3(1.5 + rng.randf_range(-0.2, 0.3), 0.1, -1.2 + 0.34 * i), Vector3(0, rng.randf() * TAU, 0), Vector3(1.0, 0.6, 1.0))
			SideQuests.part(on, SideQuests.box(Vector3(0.8, 0.5, 2.1)), SideQuests.mat(Color(0.3, 0.21, 0.13), 0.9), Vector3(-1.7, 0.55, 0))
			for z: float in [-0.7, 0.7]:
				SideQuests.part(on, SideQuests.box(Vector3(1.0, 0.3, 0.2)), SideQuests.mat(Color(0.25, 0.17, 0.1), 0.9), Vector3(-1.7, 0.15, z))
			for i in 3:
				var v := Villager.new()
				v.look = Villager.townsfolk_look(rng)
				var at := Vector3(-0.6 + i * 1.0, 0, 2.6)
				v.setup("villager", at, t, false, rng.randi())
				v.ground = func(x: float, z: float) -> float: return t.height_at(x + on.position.x, z + on.position.z) - on.position.y
				on.add_child(v)
				v.position = at
