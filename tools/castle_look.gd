## Castles (Castle) and town walls of several seeds side by side, without the game's world:
##   tools/castle_look.sh <out.png> <seed,seed,..> [land] [hostile] [near|in|high|stairs|walk|yard]
extends SceneTree

const SIZE := Vector2i(900, 620)


class Flat extends Terrain:
	func height_at(_x: float, _z: float) -> float:
		return 0.0


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var seeds := a[1].split(",")
	var land := a[2] if a.size() > 2 else "grassland"
	var cols := mini(3, seeds.size())
	var rows := ceili(seeds.size() / float(cols))
	var sheet := Image.create(SIZE.x * cols, SIZE.y * rows, false, Image.FORMAT_RGB8)
	for i in seeds.size():
		var vp := SubViewport.new()
		vp.size = SIZE
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.6, 0.72, 0.85)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.66, 0.74, 0.85)
		env.environment.ambient_light_energy = 0.65
		env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		vp.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-40, 35, 0)
		sun.light_energy = 1.25
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 400.0
		vp.add_child(sun)
		var floor_ := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(600, 600)
		floor_.mesh = pm
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(0.3, 0.42, 0.18)
		floor_.material_override = fm
		vp.add_child(floor_)
		var t0 := Time.get_ticks_msec()
		var p := Castle.plan(int(seeds[i]), land, Vector2(0, 1), not a.has("hostile"))
		p.moat_out = 78.0
		var c := Castle.new()
		vp.add_child(c)
		c.build(Flat.new(), p, 0.5)
		if a.has("hostile"):
			c.shut(true)
		var tris := 0
		for mi in c.find_children("Stonework", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				tris += mi.mesh.surface_get_array_index_len(s) / 3
		print("CASTLE seed %s: %s, %s, keep %s, walls %.1f m, %s towers, inner %s; %s; yard %d; %d triangles, %d ms" % [seeds[i], p.place, p.outline, p.keep, p.h, "round" if p.round else "square", p.inner, c.things.keys(), c.yard.size(), tris, Time.get_ticks_msec() - t0])
		var cam := Camera3D.new()
		cam.fov = 40.0
		cam.far = 900.0
		vp.add_child(cam)
		cam.current = true
		if a.has("near"):
			cam.fov = 65.0
			cam.look_at_from_position(Vector3(-7, 2.4, 82), Vector3(0, 7.0, 40))
		elif a.has("in"):
			cam.fov = 75.0
			cam.look_at_from_position(Vector3(0, 2.6, 40), Vector3(0, 7.0, -10))
		elif a.has("stairs") or a.has("walk") or a.has("yard"):
			# The steps up to the walk from inside, the walk itself, the yard before the steps.
			var st := _steps(c, p)
			var dir: Vector3 = st[1]
			var inn: Vector3 = st[2]
			cam.fov = 70.0
			if a.has("walk"):
				cam.look_at_from_position(st[0] + dir * (st[3] + 1.0) - inn * 0.6 + Vector3.UP * (float(p.h) + 1.9), st[0] - dir * 6.0 - inn * 1.9 + Vector3.UP * float(p.h))
			elif a.has("yard"):
				cam.look_at_from_position(st[0] + inn * 14.0 + Vector3.UP * 2.6, st[0] + inn * 2.0 + dir * 6.0 + Vector3.UP * 1.0)
			else:
				cam.look_at_from_position(st[0] + inn * 5.5 - dir * 4.0 + Vector3.UP * 3.2, st[0] + dir * 6.0 + Vector3.UP * 2.6)
		elif a.has("high"):
			cam.look_at_from_position(Vector3(10, 170, 120), Vector3(0, 0, 4))
		else:
			cam.look_at_from_position(Vector3(-75, 62, 150), Vector3(0, 6, 0))
		for f in 6:
			await process_frame
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, SIZE), Vector2i((i % cols) * SIZE.x, (i / cols) * SIZE.y))
		vp.queue_free()
		await process_frame
	sheet.save_png(a[0])
	quit()


## Where the first steps up to the walk start: [their foot, the way up, inward, how long] (Fortress.ring).
func _steps(c: Castle, p: Dictionary) -> Array:
	var o := Castle._shape(p)
	var half := Fortress.gate_half(o)
	var run := ceili(float(p.h) / 0.27) * 0.42
	for i in p.pts.size():
		var a: Vector2 = p.pts[i]
		var b: Vector2 = p.pts[(i + 1) % p.pts.size()]
		var dir := (b - a).normalized()
		var l := a.distance_to(b)
		var g := Fortress.gate_on(p.pts, p.dir, 12.0)
		if int(g.edge) == i:
			l = (Vector2(g.at) - a).dot(dir) - half
		if l > 16.0 and run < l - 3.0:
			var inn := Vector2(dir.y, -dir.x)
			var s := a + dir * (l - run - 1.5) + inn * (float(o.thick) + 0.75)
			return [Vector3(s.x, 0, s.y), Vector3(dir.x, 0, dir.y), Vector3(inn.x, 0, inn.y), run]
	return [Vector3.ZERO, Vector3.FORWARD, Vector3.RIGHT, 10.0]
