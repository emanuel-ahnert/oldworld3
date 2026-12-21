class_name GoldenFigure
extends Node3D
## The golden figure (design/quests.md): one in a camp of each zone (Spawner), a little man of
## solid gold (the body model scaled down to HEIGHT, all gold) lying on his back in the grass.
## The hero picks it up on coming close (Player.take_figure: into the bags, its quest on); the
## zone's merchant takes it back. Once picked up it is never there again (Quests.figures).

const HEIGHT := 0.3               ## m, head to foot
const REACH := 1.8                ## m: this close, the hero takes it

var zone: Zone
var level := 1
var _full_said := false


func setup(p_zone: Zone, p_level: int) -> void:
	zone = p_zone
	level = p_level
	name = "GoldenFigure"
	var body: Node3D = load(Humanoid.BODY + ".glb").instantiate()
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.76, 0.3)
	gold.metallic = 1.0
	gold.roughness = 0.22
	gold.emission_enabled = true           # (a glint: seen in the grass at dusk too)
	gold.emission = Color(1.0, 0.7, 0.25)
	gold.emission_energy_multiplier = 0.25
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = gold
	for ap: AnimationPlayer in body.find_children("*", "AnimationPlayer", true, false):
		ap.autoplay = ""
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.add_child(body)
	var box := Placement._aabb(body)
	var s := HEIGHT / maxf(box.size.y, 0.001)
	# On his back: the front (-Z) turned up, the head toward +Z ((x, y, z) -> (x, -z, y)); the back
	# on the ground, the middle over the spot.
	pivot.scale = Vector3.ONE * s
	pivot.rotation.x = PI * 0.5
	var c := box.get_center()
	pivot.position = Vector3(-c.x * s, box.end.z * s + 0.01, -c.y * s)
	# A glint now and then over it (a soft star, facing the camera): caught by the eye from a
	# way off, as the sun on gold.
	_glint = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.45, 0.45)
	_glint.mesh = q
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	gm.no_depth_test = false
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
	_glint.position = Vector3(0, 0.12, 0)
	add_child(_glint)
	_glint_t = randf() * GLINT_EVERY


var _glint: MeshInstance3D
var _glint_t := 0.0
const GLINT_EVERY := 2.6          ## s between glints


func _process(dt: float) -> void:
	if _glint:
		_glint_t = fmod(_glint_t + dt, GLINT_EVERY)
		var k := clampf(1.0 - absf(_glint_t - 0.3) / 0.3, 0.0, 1.0)      # (a quick flash, then dark)
		(_glint.material_override as StandardMaterial3D).albedo_color.a = 0.12 + k * k * 0.8
	var p := World.player
	if p == null or zone == null:
		return
	if p.quests.figure_taken(Quests.key_of(zone.cell)):
		queue_free()                       # (picked up before: a loaded game)
		return
	if p.stats.dead:
		return
	var near := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < REACH
	if near and absf(p.global_position.y - global_position.y) < 3.0:
		if not _full_said or p.bag.size() < Items.BAG_SIZE:
			if p.take_figure(zone, level):
				queue_free()
			else:
				_full_said = true          # (the bags full: said once, tried again once there is room)
	elif not near:
		_full_said = false
