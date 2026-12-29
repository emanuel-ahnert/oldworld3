class_name Consecration
extends Node3D
## Consecration (paladin, level 12): the ground within RADIUS m of where he cast it is holy for TIME s:
## every second Holy damage to each enemy on it and a heal for him and his allies on it (whatever
## fights under his control). It stays where it was cast.
## The look: shaders/consecration.gdshader on a mesh that is the ground itself (outdoors the terrain's own
## triangles, so no slope cuts into it; in a dungeon and on built floors a fine net laid on what is
## there), tongues of light and sparks rising from points on that same mesh, a light over it.

const BUILT := 0.25                ## m its spot is over the ground to count as something built
const CAVE_CELL := 0.7             ## m, the squares on a dungeon's bumpy floor
const RADIUS := 7.0
const TIME := 10.0
const MARGIN := 1.2                ## m the mesh goes on past the rim (the light standing up there needs it)
const LIFT := 0.03
const SHOW := 0.5                 ## its strength
const GOLD := Color(1.0, 0.76, 0.32)
static var _cracks: NoiseTexture2D
static var _smoke: NoiseTexture2D

var p: Player
var power := 10.0
var _t := 0.0
var _ticks := 0
var _since := 0.0                  ## s since the light last rose (as it is cast, then with every tick)
var _m := ShaderMaterial.new()
var _rise: Array[GPUParticles3D] = []
var _light := OmniLight3D.new()


static func cast(player: Player, pw: float) -> void:
	var c := Consecration.new()
	c.p = player
	c.power = pw
	World.root.add_child(c)


## The noise the shader is drawn with, made once (when a paladin comes into the world: it takes a moment).
static func prepare() -> void:
	if _cracks:
		return
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	n.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	n.frequency = 0.028
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	n.domain_warp_enabled = true
	n.domain_warp_amplitude = 14.0
	n.domain_warp_frequency = 0.03
	_cracks = _texture(n)
	var s := FastNoiseLite.new()
	s.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	s.frequency = 0.02
	s.fractal_octaves = 3
	_smoke = _texture(s)


static func _texture(n: FastNoiseLite) -> NoiseTexture2D:
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = n
	return t


func _ready() -> void:
	prepare()
	global_position = p.global_position
	var mi := MeshInstance3D.new()
	mi.mesh = _ground()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_m.shader = load("res://shaders/consecration.gdshader")
	_m.set_shader_parameter("cracks", _cracks)
	_m.set_shader_parameter("smoke", _smoke)
	_m.set_shader_parameter("radius", RADIUS)
	_m.set_shader_parameter("grow", 0.0)
	_m.set_shader_parameter("pull", 0.2 if World.dungeon else 0.08)
	_m.set_shader_parameter("layers", 5 if World.fog_end > 0.0 else 9)       # (Low quality)
	_m.render_priority = 1
	mi.material_override = _m
	add_child(mi)
	var pts := _points(mi.mesh as ArrayMesh, 512)
	var tongues := _from_ground(SpellFx.particles(28, 1.1, 0.2, Color(1.0, 0.85, 0.45, 0.28), Color(1.0, 0.6, 0.15), true, 4.0,
		Vector2(0.9, 1.8), Vector3(0, 0.5, 0)), pts)
	(tongues.draw_pass_1 as QuadMesh).size = Vector2(0.08, 0.6)
	var sparks := _from_ground(SpellFx.particles(26, 1.8, 0.06, Color(1.0, 0.96, 0.78, 0.7), GOLD, true, 18.0,
		Vector2(0.8, 1.9), Vector3(0, 0.3, 0)), pts)
	_rise = [tongues, sparks]
	_light.light_color = GOLD
	_light.omni_range = RADIUS * 1.1
	_light.light_energy = 0.0
	_light.position.y = 2.2
	add_child(_light)


func _process(dt: float) -> void:
	_t += dt
	_since += dt
	var fade := clampf((TIME + 0.7 - _t) / 0.7, 0.0, 1.0)
	_m.set_shader_parameter("grow", smoothstep(0.0, 0.6, _t))
	_m.set_shader_parameter("strength", fade * SHOW)
	_m.set_shader_parameter("since", _since)
	_light.light_energy = (0.4 + 0.25 * maxf(0.0, 1.0 - _since * 2.0)) * minf(_t * 3.0, 1.0) * fade
	if _t > TIME - 0.6:
		for r in _rise:
			r.emitting = false
	if not is_instance_valid(p):
		queue_free()
		return
	while _ticks < int(TIME) and _t >= _ticks + 1.0:
		_ticks += 1
		_tick()
	if _t > TIME + 1.5:
		queue_free()


func _on_it(at: Vector3, extra := 0.0) -> bool:
	return Vector2(at.x - global_position.x, at.z - global_position.z).length() <= RADIUS + extra and absf(at.y - global_position.y) < RADIUS


func _tick() -> void:
	_since = 0.0
	if p.stats.dead:
		return
	var hit := 0
	for e: Enemy in World.enemies.duplicate():
		if not is_instance_valid(e) or e.stats.dead or not e.visible or not _on_it(e.global_position, float(e.data.radius) * 0.5):
			continue
		if e.controller != null:
			if e.controller == p:
				e.stats.heal(p.stats.scaled(power))
			continue
		# (Peaceful beasts it doesn't rouse, a sheep stays one; nor through a wall.)
		if e.is_sheep() or (e.state != Enemy.State.CHASE and e.data.behavior == "defensive") or not p.in_sight(global_position, e):
			continue
		p.consecrated(e, power)
		hit += 1
	if hit > 0:
		Audio.sfx("holy_hit", -15.0, 0.75)
	if _on_it(p.global_position):
		var had := p.stats.hp
		p.stats.heal(p.stats.scaled(power))
		if p.stats.hp > had:
			World.float_text(p.global_position + Vector3(0, 2.2, 0), "+%d" % (p.stats.hp - had), Color(0.45, 1.0, 0.45), 30, p)
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("CONSECRATION tick %d at %.2f: %d hit, his health %d" % [_ticks, _t, hit, p.stats.hp])      # test


## The ground under it as a mesh round its own middle.
func _ground() -> ArrayMesh:
	var at := global_position
	var built := World.dungeon == null and at.y - World.height_at(at.x, at.z) > BUILT
	var cell := CAVE_CELL if World.dungeon else (0.5 if built else Terrain.STEP)
	var reach := RADIUS + MARGIN
	var i0 := floori((at.x - reach) / cell)
	var j0 := floori((at.z - reach) / cell)
	var n := ceili(2.0 * reach / cell) + 1
	var space := get_world_3d().direct_space_state
	var ys := PackedFloat32Array()
	for j in n + 1:
		for i in n + 1:
			var x := (i0 + i) * cell
			var z := (j0 + j) * cell
			var y := World.height_at(x, z)
			var w := World.zones.water_level(x, z) if World.zones and World.dungeon == null else NAN
			if not is_nan(w) and w + 0.04 > y:
				y = w + 0.04
			if built:
				# (A bridge, a house's floor: whatever is under his height there.)
				var q := PhysicsRayQueryParameters3D.create(Vector3(x, at.y + 1.2, z), Vector3(x, at.y - 4.0, z), 1, [p.get_rid()])
				var got := space.intersect_ray(q)
				if not got.is_empty():
					y = maxf(y, got.position.y)
			ys.append(y + LIFT - at.y)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in n + 1:
		for i in n + 1:
			var k := j * (n + 1) + i
			verts.append(Vector3((i0 + i) * cell - at.x, ys[k], (j0 + j) * cell - at.z))
			var l := ys[k - 1] if i > 0 else ys[k]
			var r := ys[k + 1] if i < n else ys[k]
			var b := ys[k - n - 1] if j > 0 else ys[k]
			var f := ys[k + n + 1] if j < n else ys[k]
			norms.append(Vector3(l - r, 2.0 * cell, b - f).normalized())
	for j in n:
		for i in n:
			var a := j * (n + 1) + i                    # (the terrain's own diagonal)
			for tri: Array in [[a, a + 1, a + n + 1], [a + 1, a + n + 2, a + n + 1]]:
				var lo := minf(ys[tri[0]], minf(ys[tri[1]], ys[tri[2]]))
				var hi := maxf(ys[tri[0]], maxf(ys[tri[1]], ys[tri[2]]))
				if built and hi - lo > 0.7:
					continue                            # (nothing hangs down a bridge's side)
				idx.append_array(tri)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


## `count` points on the mesh within the rim, as the particles' emission texture.
func _points(am: ArrayMesh, count: int) -> ImageTexture:
	var tris := am.get_faces()
	var img := Image.create(count, 1, false, Image.FORMAT_RGBF)
	var k := 0
	for i in count * 12:
		if k >= count or tris.is_empty():
			break
		var t := (randi() % (tris.size() / 3)) * 3
		var u := randf()
		var v := randf()
		if u + v > 1.0:
			u = 1.0 - u
			v = 1.0 - v
		var at := tris[t] + (tris[t + 1] - tris[t]) * u + (tris[t + 2] - tris[t]) * v
		if Vector2(at.x, at.z).length() < RADIUS * 0.98:
			img.set_pixel(k, 0, Color(at.x, at.y + 0.1, at.z))
			k += 1
	return ImageTexture.create_from_image(img)


func _from_ground(e: GPUParticles3D, pts: ImageTexture) -> GPUParticles3D:
	var pm := e.process_material as ParticleProcessMaterial
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	pm.emission_point_texture = pts
	pm.emission_point_count = pts.get_width()
	e.visibility_aabb = AABB(Vector3(-RADIUS, -RADIUS, -RADIUS), Vector3.ONE * RADIUS * 2.0)
	add_child(e)
	return e
