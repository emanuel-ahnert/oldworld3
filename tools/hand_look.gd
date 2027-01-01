## Close pictures of a dressed hero's (or an enemy's) hands, without the game's world.
##   tools/hand_look.sh <out.png> <weapon,weapon...> [clip] [body]
## Rows: the weapons (a file in assets/weapons, "sword", "none"); columns: the whole man from the
## front and the side, the right hand from the front, outside and behind, the left from outside.
extends SceneTree

const SIZE := Vector2i(380, 460)


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var arms := a[1].split(",")
	var clip := a[2] if a.size() > 2 else "idle"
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
	cam.fov = 24.0
	cam.near = 0.02
	vp.add_child(cam)
	cam.current = true
	var cols := 6
	var sheet := Image.create(SIZE.x * cols, SIZE.y * arms.size(), false, Image.FORMAT_RGB8)
	for k in arms.size():
		var h: Node3D = load("res://scripts/character/humanoid.gd").new()
		vp.add_child(h)
		var dress := {"shirt": Color(0.5, 0.45, 0.35), "trousers": Color(0.25, 0.2, 0.15), "gear/leather_feet": Color(0.2, 0.13, 0.08)}
		if who != "female":
			dress["hair_crop"] = Color(0.2, 0.12, 0.06)
		if a.has("gloves"):
			dress["gear/leather_hands"] = Color(0.3, 0.18, 0.1)
		if a.has("plate"):
			dress["gear/plate_hands"] = Color(0.6, 0.6, 0.6)
		var cfg := {"mh": who, "dress": dress}
		var w := arms[k]
		if w != "none":
			cfg["weapon" if w != "bow" else "bow"] = "res://assets/characters/warrior/sword.glb" if w == "sword" else "res://assets/weapons/%s.glb" % w
		if a.has("dual"):
			cfg["offhand"] = cfg.weapon
		if a.has("shield"):
			cfg["shield"] = "res://assets/weapons/shield.glb"
		h.build(cfg)
		if cfg.has("offhand"):
			h.equip_model("offhand", cfg.offhand)
		for i in 12:
			await process_frame
		if clip in ["run", "walk", "ready"]:
			h.anim.set_move(clip)
		elif clip != "idle":
			h.anim.play_shot(clip)
		for i in 24:
			await process_frame
		var sk: Skeleton3D = h._skel
		for v in cols:
			if v < 2:
				var d := Vector3(0, 0, -1) if v == 0 else Vector3(1, 0, -0.15)
				cam.look_at_from_position(Vector3(0, 1.1, 0) + d * 5.2, Vector3(0, 0.95, 0))
			else:
				var b := "RightHand" if v < 5 else "LeftHand"
				var t := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))
				if b == "RightHand" and h._held.has("weapon"):
					t = (h._held["weapon"] as Node3D).global_transform         # (with what the modifiers did)
				var at := t.origin + t.basis.y.normalized() * 0.08
				var s := 1.0 if at.x > 0 else -1.0
				var d: Vector3 = [Vector3(0.15 * s, 0.1, -1), Vector3(s, 0.15, -0.2), Vector3(-0.25 * s, 0.25, 1), Vector3(s, 0.15, -0.2)][v - 2]
				cam.look_at_from_position(at + d.normalized() * 1.0, at)
			for i in 3:
				await process_frame
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, SIZE), Vector2i(v * SIZE.x, k * SIZE.y))
		for b in ["RightUpperArm", "RightLowerArm", "RightHand", "LeftHand"]:
			print(arms[k], " ", b, " ", (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))).basis.y.normalized())
		h.queue_free()
		await process_frame
	sheet.save_png(a[0])
	print("ok: ", a[0])
	quit()
