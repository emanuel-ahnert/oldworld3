## The long robes in motion, side by side, without the game's world, a picture a frame
## (tools/foe_look.sh's sun and floor): godot --path game -s tools/robe_film.gd -- <out dir> [walk|run|idle|ready|cast|blows|jump|go] [old]
## cast: a spell cast and let go; blows: three swings; jump: with its flight; go: setting off, stopping, turning.
## old: the skirt by the bones alone, as before the cloth simulation (tools/pipeline/robe_sim.py).
extends SceneTree

const SIZE := Vector2i(1280, 460)
const LOOKS := [
	{"mh": "male", "dress": {"trousers": Color(0.3, 0.3, 0.4), "gear/cloth_robe": Color(0.32, 0.42, 0.66), "gear/sash": Color(0.6, 0.5, 0.3), "shoes": Color(0.2, 0.13, 0.08), "hair": Color(0.2, 0.12, 0.07)}},
	{"mh": "male", "dress": {"trousers": Color(0.3, 0.3, 0.4), "gear/ornate_robe": [Color(0.66, 0.62, 0.54), 0, Color(0.7, 0.52, 0.2)], "gear/sash": Color(0.5, 0.36, 0.15), "shoes": Color(0.2, 0.13, 0.08), "hair_long": Color(0.5, 0.48, 0.44)}},
	{"mh": "female", "dress": {"trousers": Color(0.5, 0.4, 0.3), "gear/cloth_robe": Color(0.62, 0.3, 0.2), "gear/belt": Color(0.3, 0.2, 0.1), "shoes": Color(0.2, 0.13, 0.08), "hair": Color(0.12, 0.07, 0.04)}},
	{"mh": "boy", "dress": {"trousers": Color(0.5, 0.45, 0.35), "gear/cloth_robe": Color(0.6, 0.56, 0.44), "gear/belt": Color(0.3, 0.2, 0.1), "shoes": Color(0.2, 0.13, 0.08), "hair": Color(0.3, 0.18, 0.08)}},
]


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var clip := a[1] if a.size() > 1 else "run"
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
	sun.rotation_degrees = Vector3(-38, 40, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 16.0
	vp.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(40, 40)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.36, 0.33)
	ground.material_override = gm
	vp.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 24.0
	vp.add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(0, 1.3, -7.6), Vector3(0, 0.95, 0))
	if clip == "jump":
		cam.fov = 36.0             # (room above them)
		cam.look_at_from_position(Vector3(0, 1.9, -7.6), Vector3(0, 1.7, 0))
	var all: Array[Node3D] = []
	for i in 8:
		var h: Node3D = load("res://scripts/character/humanoid.gd").new()
		vp.add_child(h)
		h.build(LOOKS[i % 4])
		h.position = Vector3((i % 4 - 1.5) * 1.25 + (2.6 if i >= 4 else -2.6) * 0.0, 0, 0)
		h.position.x = (i - 3.5) * 1.12
		h.rotation.y = deg_to_rad(-90.0 if i < 4 else 145.0)        # (from the side, then from behind)
		all.append(h)
	var old := a.has("old")
	for h in all:
		if old:
			h._skel.get_node("RobeLegs").active = false
	for i in 50:
		for h in all:
			_act(h, clip, 0.0)
		await process_frame
	var gait := clip in ["walk", "run"]
	for f in (46 if gait else int(LENGTH.get(clip, 4.0) * 30.0)):
		vp.get_texture().get_image().save_png("%s/%s%s_%03d.png" % [a[0], clip, "_old" if old else "", f])
		for i in 2:
			for h in all:
				_act(h, clip, (f * 2 + i) / 60.0)
			cam.position.x = all[0].position.x + 3.5 * 1.12
			cam.position.z = all[0].position.z - 7.6
			await process_frame
	quit()


const LENGTH := {"idle": 4.0, "ready": 2.5, "cast": 3.2, "blows": 3.6, "jump": 3.2, "go": 4.2}


## What the figure does at second `t` of the film.
func _act(h: Node3D, clip: String, t: float) -> void:
	var dt := 1.0 / 60.0
	var an: CharAnimator = h.anim
	var at := func(s: float) -> bool: return t >= s and t < s + dt - 0.0001
	match clip:
		"cast":
			an.set_move("ready" if t > 0.3 else "idle")
			an.set_cast(t > 0.3 and t < 2.0, dt)
			if at.call(2.0):
				an.play_shot("release")
		"blows":
			an.set_move("ready")
			for i in 3:
				if at.call(0.2 + i * 1.1):
					an.play_shot(["attack1", "attack3", "strike"][i])
		"jump":
			var u := fmod(t, 1.6) - 0.3
			var up := u > 0.0 and u < 0.8
			h.position.y = 7.2 * u - 9.0 * u * u if up else 0.0
			an.set_move("jump" if up else "idle", CharAnimator.JUMP_RATE if up else 1.0)
		"go":
			# (all the same way, the camera beside them: running, standing, turning half round and back)
			var on := t > 0.3 and t < 1.7
			an.set_move("run" if on else "idle")
			if on:
				h.position.z -= 7.0 * dt
			if t <= 0.3:
				h.rotation.y = 0.0
			var turn := 1.0 if t > 2.6 and t < 3.0 else (-1.0 if t > 3.3 and t < 3.7 else 0.0)
			h.rotation.y += turn * 4.5 * dt
		_:
			an.set_move(clip)
