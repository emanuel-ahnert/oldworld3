class_name LightWings
extends Node3D
## Holy Wrath (paladin, level 16): angel wings on his back made of rays of light, for as long as the
## buff lasts. Each wing is an arm of light from the shoulder blade, up and out, with rays springing
## from it: long ones fanning out from its end, shorter ones hanging toward the back, a second,
## shorter row over them. They shoot open when it is cast, breathe while he stands, lie back and
## beat as he runs, and go out from the tips at the end. One mesh; shaders/light_wings.gdshader
## bends it. It follows the chest bone (as DemonWings). He glows golden himself meanwhile
## (shaders/holy_glow.gdshader over body, gear and weapon).

const GOLD := Color(1.0, 0.8, 0.4)
const RAYS := 13                     ## the long row's, each wing
const SHORT_RAYS := 10               ## the row over it
const STEPS := 8                     ## a ray's pieces, along
const OPEN_TIME := 0.45

var stats: Combatant
var hero: Player
var _mat := ShaderMaterial.new()
var _glow := ShaderMaterial.new()
var _glowing := 0.0
var _scan := 0.0
var _light := OmniLight3D.new()
var _motes: GPUParticles3D
var _skel: Skeleton3D
var _age := 0.0
var _fading := false
var _sweep := 0.4
var _amp := 0.05
var _rate := 0.35
var _phase := 0.0
static var _mesh: ArrayMesh


static func start(p: Player) -> void:
	SpellFx.light_rays(p.global_position + Vector3(0, 1.3, 0), 1.3, GOLD)
	if p.has_node("LightWingsFx"):
		return                          # (still on from the last one)
	var fx := LightWings.new()
	fx.name = "LightWingsFx"
	fx.hero = p
	fx.stats = p.stats
	p.add_child(fx)


func _ready() -> void:
	if _mesh == null:
		_mesh = _build()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	_mat.shader = preload("res://shaders/light_wings.gdshader")
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-2.4, -1.8, -1.0), Vector3(4.8, 4.2, 3.2))     # (the shader moves it)
	add_child(mi)
	_glow.shader = preload("res://shaders/holy_glow.gdshader")
	_light.light_color = GOLD
	_light.light_energy = 0.0
	_light.omni_range = 4.5
	_light.position = Vector3(0, 0.1, 1.0)
	add_child(_light)
	_motes = SpellFx.particles(22, 1.4, 0.05, Color(1.0, 0.96, 0.78, 0.9), GOLD, true, 40.0, Vector2(0.1, 0.4), Vector3(0, -0.25, 0))
	var pm := _motes.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(1.0, 0.45, 0.1)
	_motes.position = Vector3(0, 0.3, 0.45)
	add_child(_motes)


static func _build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 16
	for side: float in [1.0, -1.0]:
		rng.seed = 16                   # (both wings alike)
		_strip(st, side, 0.0, Color(0.3, 0.0, 0.75, 0.0))
		for i in RAYS:
			var u := (i + 0.5) / RAYS
			var l := lerpf(0.55, 1.35, smoothstep(0.0, 0.85, u)) * rng.randf_range(0.9, 1.08)
			_strip(st, side, u, Color(rng.randf(), l / 1.6, rng.randf_range(0.6, 0.95), 1.0))
		for i in SHORT_RAYS:
			var u := (i + 0.3) / SHORT_RAYS
			var l := lerpf(0.3, 0.7, u) * rng.randf_range(0.85, 1.1)
			_strip(st, side, u, Color(rng.randf(), l / 1.6, rng.randf_range(0.45, 0.65), 1.0))
	return st.commit()


static func _strip(st: SurfaceTool, side: float, u: float, c: Color) -> void:
	for k in STEPS:
		var a := float(k) / STEPS
		var b := float(k + 1) / STEPS
		for q: Vector2 in [Vector2(-1, a), Vector2(1, a), Vector2(1, b), Vector2(-1, a), Vector2(1, b), Vector2(-1, b)]:
			st.set_color(c)
			st.set_uv(q)
			st.set_uv2(Vector2(u, side))
			st.add_vertex(Vector3.ZERO)


## On the shoulder blades, turned with the chest, once the skeleton has been posed (DemonWings).
func _place() -> void:
	if not is_instance_valid(hero) or hero.model == null or not hero.model.is_inside_tree() or not is_inside_tree():
		return
	var chest := hero.model.bone_global("UpperChest")
	var found := chest != Vector3.INF
	var at: Vector3 = chest if found else hero.global_position + Vector3(0, 1.35, 0)
	var turn: Basis = hero.model.bone_turn("UpperChest") if found else Basis.IDENTITY
	var frame := hero.model.global_basis.orthonormalized()
	global_basis = turn * frame
	global_position = at + turn * (frame * Vector3(0, 0.12, 0.17))


## Where in its beat the wing is (Player._fly_bob: he rides up and down with it).
func beat_phase() -> float:
	return _phase


func _process(dt: float) -> void:
	var sk: Skeleton3D = hero.model._skel if hero.model else null
	if sk != _skel:
		if _skel and is_instance_valid(_skel) and _skel.skeleton_updated.is_connected(_place):
			_skel.skeleton_updated.disconnect(_place)
		_skel = sk
		if _skel:
			_skel.skeleton_updated.connect(_place)
	if _skel == null:
		_place()
	var v := Vector2(hero.velocity.x, hero.velocity.z).length()
	var want := [0.35, 0.05, 0.35]            # sweep, beat, beats a second: standing
	if v > 0.5:
		want = [0.65, 0.14, 1.0]
		if hero.sprinting:
			want = [0.55, 0.34, 1.5]          # flying (Player._hovers): open wider, beating strongly
	var k := 1.0 - exp(-4.0 * dt)
	_sweep = lerpf(_sweep, want[0], k)
	_amp = lerpf(_amp, want[1], k)
	_rate = lerpf(_rate, want[2], k)
	_phase += dt * _rate * TAU
	_age += dt
	var o := clampf(_age / OPEN_TIME, 0.0, 1.0)
	var back := 1.0 + 2.2 * pow(o - 1.0, 3.0) + 1.2 * pow(o - 1.0, 2.0)     # (past open and back: a snap)
	_mat.set_shader_parameter("open", back)
	_mat.set_shader_parameter("sweep", _sweep)
	_mat.set_shader_parameter("beat", _amp * sin(_phase))
	_mat.set_shader_parameter("beat_late", _amp * sin(_phase - 0.9))
	_glowing = move_toward(_glowing, 0.0 if _fading else 1.0, dt * (1.5 if _fading else 2.5))
	_glow.set_shader_parameter("amount", _glowing)
	if _fading:
		return
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.5                     # (gear changed meanwhile: it glows too)
		_cover(true)
	_mat.set_shader_parameter("grow", clampf((_age - 0.1) / 0.5, 0.0, 1.0))
	_light.light_energy = move_toward(_light.light_energy, 0.55, dt * 3.0)
	if not stats.dead and stats.has_buff("holy_wrath"):
		return
	_fading = true
	name = "LightWingsOld"
	_motes.emitting = false
	var tw := create_tween().set_parallel()
	tw.tween_method(func(x: float):
		_mat.set_shader_parameter("fade", x)
		_mat.set_shader_parameter("grow", 0.35 + 0.65 * x), 1.0, 0.0, 0.7)
	tw.tween_property(_light, "light_energy", 0.0, 0.7)
	tw.chain().tween_interval(0.8)
	tw.chain().tween_callback(queue_free)


func _exit_tree() -> void:
	_cover(false)


## The glow laid over every part of the figure, or taken off; not the enchantments' effects, and
## not what has a glow of its own (Holy Shield's).
func _cover(on: bool) -> void:
	if not is_instance_valid(hero) or hero.model == null:
		return
	for g: GeometryInstance3D in hero.model.find_children("*", "MeshInstance3D", true, false):
		if on and g.material_overlay == null and not _enchant(g):
			g.material_overlay = _glow
		elif not on and g.material_overlay == _glow:
			g.material_overlay = null


func _enchant(g: Node) -> bool:
	var n := g.get_parent()
	while n and n != hero.model:
		if n is EnchantFx:
			return true
		n = n.get_parent()
	return false
