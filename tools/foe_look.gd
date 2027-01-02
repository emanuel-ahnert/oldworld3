## Pictures of enemies' real models (Enemy.prepare: body, clothes, weapon, crown) without the
## game's world: a sun, a sky and a grey floor. tools/foe_look.sh runs it.
##   -- <out.png> <kind,kind...> [views] [pose]
## views: front,three,side,back,face,face_side (the kinds in rows, the views in columns);
## pose (then "stride": the views follow each other through a stride): idle, or bow (an archer drawing), or a clip played (run, walk, attack...), the picture 0.35 s into it.
extends SceneTree

const SIZE := Vector2i(420, 560)
const VIEWS := {"front": 0.0, "three": 38.0, "side": 90.0, "back": 180.0, "three_back": 145.0, "face": 12.0, "face_side": 70.0}


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var kinds := a[1].split(",")
	var views := (a[2] if a.size() > 2 else "front,three,side,back,face").split(",")
	var pose := a[3] if a.size() > 3 else "idle"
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
	env.environment.ambient_light_color = Color(0.62, 0.7, 0.82)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 12.0
	vp.add_child(sun)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	(floor_.mesh as PlaneMesh).size = Vector2(30, 30)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.36, 0.36, 0.33)
	floor_.material_override = fm
	vp.add_child(floor_)
	var cam := Camera3D.new()
	cam.fov = 28.0
	vp.add_child(cam)
	cam.current = true
	var sheet := Image.create(SIZE.x * views.size(), SIZE.y * kinds.size(), false, Image.FORMAT_RGB8)
	for k in kinds.size():
		var e: Node3D = load("res://scripts/enemies/enemy.gd").new()
		e.setup(kinds[k].get_slice(":", 0), 5, Vector3.ZERO)
		e.look_n = 0
		if ":" in kinds[k]:
			e.look_n = int(kinds[k].get_slice(":", 1))        # (goblin:1, its second look)
		e.set_physics_process(false)
		e.set_process(false)
		vp.add_child(e)
		e.prepare()
		e.visible = true
		e.nameplate.visible = false
		e.set_physics_process(false)
		e.set_process(false)
		e.rotation = Vector3.ZERO
		e._model.rotation = Vector3.ZERO
		var h: Node3D = e.humanoid
		var top := 1.9 * float(e.data.get("scale", 1.0))
		for i in 10:
			await process_frame
		var tris := 0
		for mi: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				tris += (mi.mesh as ArrayMesh).surface_get_array_index_len(s) / 3 if mi.mesh is ArrayMesh else 0
		var skel: Skeleton3D = h._skel
		var head := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("Head")).origin
		print("FOE %s: %d triangles, head bone %.2f m up" % [kinds[k], tris, head.y])
		if pose != "idle":
			if h.anim.has_method("set_move") and pose in ["run", "walk"]:
				h.anim.set_move(pose)
			elif CastClips.LOOPS.has(pose):
				for i in 24:
					h.anim.set_cast(true, 1.0 / 60.0, pose)
					await process_frame
			elif pose == "bow":                     # (an archer with the string drawn)
				h.anim.set_move("ready")
				for i in 30:
					h.set_bow_aim(true, 1.0 / 60.0)
					await process_frame
				h.bow_hold(true)
				for i in 21:
					h.set_bow_aim(true, 1.0 / 60.0)
					await process_frame
			else:
				h.anim.play_shot(pose)
			for i in 21:
				await process_frame
		for v in views.size():
			if a.has("stride") and v > 0:
				for i in 7:
					await process_frame            # (the same view again, a sixth of a stride on)
			var ang := deg_to_rad(float(VIEWS[views[v]]))
			var dir := Vector3(sin(ang), 0.0, -cos(ang))
			if views[v].begins_with("face"):
				var at := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("Head")).origin + Vector3(0, 0.07 * top, 0)
				cam.look_at_from_position(at + dir * 0.9 * top + Vector3(0, 0.05, 0), at)
			else:
				var mid := Vector3(0, top * 0.52, 0)
				cam.look_at_from_position(mid + dir * top * 2.35 + Vector3(0, top * 0.18, 0), mid)
			for i in 3:
				await process_frame
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, SIZE), Vector2i(v * SIZE.x, k * SIZE.y))
		e.queue_free()
		await process_frame
	sheet.save_png(a[0])
	print("ok: ", a[0])
	quit()
