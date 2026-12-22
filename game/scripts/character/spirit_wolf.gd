class_name SpiritWolf
extends Node3D
## The shaman's Spirit Wolf (perk, level 4; Player._set_wolf): the wolf's model as a see-through
## blue ghost (shaders/spirit_wolf), run and bite clips as the wild ones', mist trailing behind it
## and a puff of it at every change. Kept by the hero and shown while he sprints.

const PATHS := ["res://assets/creatures/wolf_rig.glb", "res://assets/creatures/wolf.glb"]
const SIZE := 1.2                 ## of the wild wolf: it carries a man's strength
const GAIT_MAX := 3.4             ## the run's fastest playback (the wild ones' 2.6 slid at this speed)
const GLOW := Color(0.45, 0.72, 1.0)

var anim: CreatureAnim
var _model: Node3D
var _trail: CPUParticles3D
var _puff: CPUParticles3D


func _init() -> void:
	name = "SpiritWolf"
	var path: String = PATHS[0] if ResourceLoader.exists(PATHS[0]) else PATHS[1]
	_model = (load(path) as PackedScene).instantiate()
	_model.scale = Vector3.ONE * SIZE
	add_child(_model)
	anim = CreatureAnim.attach(_model, path)
	if anim:
		anim.max_rate = GAIT_MAX
		for k in ["walk", "run"]:
			anim.speeds[k] = float(anim.speeds[k]) * SIZE
	# The ghost on the instance only: the mesh is shared with the wild wolves.
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		var old := mi.mesh.surface_get_material(0)
		var tex: Texture2D = null
		if old is StandardMaterial3D:
			tex = (old as StandardMaterial3D).albedo_texture
		elif old is ShaderMaterial:
			tex = (old as ShaderMaterial).get_shader_parameter("albedo_tex")
		var box := mi.mesh.get_aabb()
		var ghost := ShaderMaterial.new()
		ghost.shader = preload("res://shaders/spirit_wolf.gdshader")
		ghost.set_shader_parameter("albedo_tex", tex)
		ghost.set_shader_parameter("bottom", box.position.y)
		ghost.set_shader_parameter("height", maxf(box.size.y, 0.1))
		ghost.render_priority = 1
		var depth := ShaderMaterial.new()
		depth.shader = preload("res://shaders/spirit_wolf_depth.gdshader")
		depth.next_pass = ghost
		mi.material_override = depth
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail = _mist(26, 0.7, false)
	_trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_trail.emission_box_extents = Vector3(0.14, 0.22, 0.5)
	_puff = _mist(22, 0.55, true)
	_puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_puff.emission_sphere_radius = 0.45
	_puff.initial_velocity_min = 0.6
	_puff.initial_velocity_max = 1.8
	_model.visible = false


## Wisps of blue mist left hanging in the world (once: a puff, all at once).
func _mist(count: int, life: float, once: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.one_shot = once
	p.explosiveness = 0.95 if once else 0.0
	p.emitting = false
	p.local_coords = false
	p.position.y = 0.75
	p.gravity = Vector3(0, 0.5, 0)
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.5
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var size := Curve.new()
	size.add_point(Vector2(0, 0.5))
	size.add_point(Vector2(1, 1.3))
	p.scale_amount_curve = size
	var fade := Gradient.new()
	fade.set_color(0, Color(GLOW, 0.30 if once else 0.12))
	fade.set_color(1, Color(GLOW, 0.0))
	p.color_ramp = fade
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 48
	tex.height = 48
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.02)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = tex
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## The wolf shown or gone, at once, in a puff of mist.
func show_wolf(on: bool) -> void:
	_model.visible = on
	_trail.emitting = on
	_puff.restart()
	if on and anim:
		anim.reset()


## Every frame while it shows: faced where the hero runs (his model's yaw), its gait by speed;
## in the air no steps, it flies stretched out, the forelegs in front.
func run(yaw: float, speed: float, dt: float, airborne := false) -> void:
	rotation.y = PI + yaw
	if anim:
		if not (airborne and anim.leap()):
			anim.move(speed)
		anim.tick(dt, global_position)


## The hero's blow, spell or flinch (CharAnimator.shot_started), as the wolf does it.
func act(clip: String) -> void:
	if anim and _model.visible:
		anim.shot("hit" if clip == "hit" else "attack")
