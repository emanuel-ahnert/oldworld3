## The demon wings (DemonWings) on a warlock, pictured without the game's world: tools/wing_look.sh <out.png>
extends SceneTree

const SIZE := Vector2i(480, 480)
const POSES := [[0.0, 0.0, 0.0], [0.25, 8.0, 0.0], [0.55, 14.0, 1.57], [0.55, 14.0, 4.7], [1.0, 0.0, 0.0]]   # spread, beat, phase
const EYES := [Vector3(0, 1.9, 5.2), Vector3(3.4, 1.7, 3.9), Vector3(-1.6, 1.5, -5.0)]


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.42, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.75, 0.82)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 30, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	var h: Node3D = load("res://scripts/character/humanoid.gd").new()
	vp.add_child(h)
	h.build({"mh": "male", "dress": {"trousers": Color(0.3, 0.3, 0.4), "gear/cloth_robe": Color(0.35, 0.05, 0.07), "gear/sash": Color(0.2, 0.1, 0.12), "shoes": Color(0.2, 0.13, 0.08), "hair": Color(0.08, 0.07, 0.07)}})
	var w: Node3D = load("res://scripts/character/demon_wings.gd").new()
	vp.add_child(w)
	w.set_process(false)
	var sheet := Image.create(SIZE.x * POSES.size(), SIZE.y * EYES.size(), false, Image.FORMAT_RGB8)
	for i in 30:
		h.anim.set_move("idle")
		await process_frame
	w.global_position = h.bone_global("UpperChest") + w.SEAT
	for v in EYES.size():
		cam.look_at_from_position(EYES[v], Vector3(0, 1.3, 0))
		for k in POSES.size():
			w._spread = POSES[k][0]
			w._amp = POSES[k][1]
			w._phase = POSES[k][2]
			w._pose()
			await process_frame
			await process_frame
			RenderingServer.force_draw(false)
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, SIZE), Vector2i(k * SIZE.x, v * SIZE.y))
	sheet.save_png(a[0])
	print("ok: ", a[0])
	quit()
