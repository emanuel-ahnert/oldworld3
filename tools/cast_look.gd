## The casting clips (CastClips), pictured over time without the game's world:
##   tools/cast_look.sh <out.png> <clip,clip...> [staff|sword|two|none] [male|female|boy] [back] [run]
## A row a clip: nine moments, a loop's spread over it, a one-shot's over its length (from the combat stance).
extends SceneTree

const SIZE := Vector2i(250, 330)
const COLS := 9


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var clips := a[1].split(",")
	var arm := a[2] if a.size() > 2 else "staff"
	var who := a[3] if a.size() > 3 else "male"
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
	sun.rotation_degrees = Vector3(-42, 150, 0)
	sun.light_energy = 1.3
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 26.0
	vp.add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(3.3, 1.5, 4.6) if a.has("back") else Vector3(3.0, 1.4, -4.7), Vector3(0, 1.08, 0))
	var cfg := {"mh": who, "dress": {"trousers": Color(0.3, 0.3, 0.4), "gear/cloth_robe": Color(0.25, 0.33, 0.55), "gear/sash": Color(0.6, 0.5, 0.3), "shoes": Color(0.2, 0.13, 0.08), "hair": Color(0.3, 0.16, 0.08)}}
	if arm == "sword" or arm == "two":
		cfg.weapon = "res://assets/characters/warrior/sword.glb"
		cfg.dress = {"trousers": Color(0.3, 0.3, 0.4), "shirt": Color(0.5, 0.45, 0.35), "gear/leather_feet": Color(0.2, 0.13, 0.08), "hair": Color(0.3, 0.16, 0.08)}
	elif arm != "none":
		cfg.weapon = "res://assets/weapons/%s.glb" % arm
	var sheet := Image.create(SIZE.x * COLS, SIZE.y * clips.size(), false, Image.FORMAT_RGB8)
	var dt := 1.0 / 60.0
	for k in clips.size():
		var h: Node3D = load("res://scripts/character/humanoid.gd").new()
		vp.add_child(h)
		h.build(cfg)
		if arm == "two":
			h.set_two_handed(true)
		for i in 30:
			h.anim.set_move("run" if a.has("run") else "ready")
			h.set_two_hand_stance(true, dt)
			await process_frame
		var loop := CastClips.LOOPS.has(clips[k]) or clips[k] == "cast_loop"
		var length: float = h.anim.lib.get_animation(clips[k]).length
		if loop:
			for i in 30:
				h.anim.set_cast(true, dt, clips[k])
				h.set_two_hand_stance(true, dt)
				await process_frame
		else:
			h.anim.play_shot(clips[k])
		var n := 0
		for v in COLS:
			var until := int(length / dt * v / COLS) + (2 if not loop else 0)
			while n < until:
				if loop:
					h.anim.set_cast(true, dt, clips[k])
				h.set_two_hand_stance(true, dt)
				await process_frame
				n += 1
			RenderingServer.force_draw(false)
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, SIZE), Vector2i(v * SIZE.x, k * SIZE.y))
		h.queue_free()
		await process_frame
	sheet.save_png(a[0])
	print("ok: ", a[0])
	quit()
