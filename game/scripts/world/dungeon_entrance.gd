class_name DungeonEntrance
extends Node3D
## A dungeon's entrance in its zone (design/dungeons.md): for the Goblin Lair a pile of big
## boulders with a black opening between them, under a flat stone, and a tall torch stuck into
## the ground on each side. Walking into the opening (outside of combat) takes the hero inside
## (Dungeon.enter). Faces +Z (the settlement); built with the settlement, zone-local.

const ENTER_DIST := 1.7          ## m from the opening's middle
const BOULDER := "res://assets/nature/boulder.glb"

var zone: Zone
var index := 0
var mouth := Vector3(0, 0, 0.4)  ## local: walking within ENTER_DIST of it goes in
var _hint_at := 0.0


static func build(parent: Node3D, terrain: Terrain, p_zone: Zone, i: int) -> DungeonEntrance:
	var spot: Dictionary = p_zone.dungeons[i]
	var e := DungeonEntrance.new()
	e.name = "DungeonEntrance%d" % i
	e.zone = p_zone
	e.index = i
	parent.add_child(e)
	e._make(terrain, spot.pos, float(spot.yaw), hash([p_zone.cell, i, 5]))
	return e


func _make(terrain: Terrain, center: Vector3, yaw: float, seed: int) -> void:
	position = center
	rotation.y = yaw
	if String(zone.dungeons[index].kind) == "mausoleum":
		# The mausoleum in its big graveyard (Graveyard.build_big, built by the settlement):
		# the way in is its door.
		mouth = Vector3(0, 0, Graveyard.DOOR_Z)
		# Tall torches with the crypt's green fire left and right of the steps.
		var kd: Dictionary = Dungeon.KINDS.mausoleum
		var basis0 := Basis(Vector3.UP, yaw)
		for x in [-Graveyard.TORCH_X, Graveyard.TORCH_X]:
			var lp := Vector3(x, 0, Graveyard.DOOR_Z + 0.3)
			var w := center + basis0 * lp
			var t := torch_post(2.6, kd.flame, kd.light)
			t.position = lp + Vector3(0, terrain.height_at(w.x, w.z) - center.y - 0.25, 0)
			add_child(t)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var basis := Basis(Vector3.UP, yaw)
	var g0 := terrain.height_at(center.x, center.z) - center.y
	# The boulders [x, z, size, lift, height]: one on each side of the opening, a flat one laid
	# over it, a big one behind and more round them. They overlap the hole's edges, so it reads
	# as a gap between the stones (a flat black shape on its own looked painted on).
	var rocks := [[-3.3, -0.7, 4.4, 0.0, 1.0], [3.3, -0.7, 4.4, 0.0, 1.0], [0.0, -1.7, 5.4, 2.55, 0.62],
		[0.0, -6.0, 7.5, 0.0, 1.0], [-6.0, -3.2, 5.4, 0.0, 0.9], [6.0, -3.2, 5.4, 0.0, 0.9],
		[-2.6, -4.6, 4.6, 1.8, 0.9], [2.8, -4.8, 4.8, 2.0, 0.9], [-3.6, 2.3, 1.5, 0.0, 0.8], [3.8, 2.1, 1.2, 0.0, 0.8]]
	for r in rocks:
		if not ResourceLoader.exists(BOULDER):
			break
		var n: Node3D = load(BOULDER).instantiate()
		add_child(n)
		var lp := Vector3(r[0], 0, r[1])
		var world := center + basis * lp
		var box := Placement._aabb(n)
		var s := float(r[2]) / maxf(maxf(box.size.x, box.size.z), 0.001)
		n.scale = Vector3(s, s * float(r[4]) * rng.randf_range(0.9, 1.0), s)
		n.rotation.y = rng.randf() * TAU
		var g := terrain.height_at(world.x, world.z) - center.y
		var c := box.get_center()
		var off := Basis(Vector3.UP, n.rotation.y) * Vector3(-c.x * s, 0, -c.z * s)
		n.position = lp + off + Vector3(0, g - box.position.y * n.scale.y - 0.4 + float(r[3]), 0)
		if float(r[3]) == 0.0:
			Placement.add_box_collision(n, 0.7)
	# The hole: black, its edges ragged and soft where the stones take over.
	var hole := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.2, 3.2)
	hole.mesh = q
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/cave_mouth.gdshader")
	hole.material_override = hm
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hole.position = Vector3(0, g0 + 1.45, -0.9)
	add_child(hole)
	# Tall torches stuck into the ground left and right of it.
	for x in [-2.05, 2.05]:
		var t := torch_post(2.3)
		t.position = Vector3(x, g0 - 0.25, 1.5)
		t.rotation.z = -signf(x) * 0.05
		add_child(t)


func _physics_process(_dt: float) -> void:
	var p := World.player
	if p == null or World.dungeon != null or p.stats.dead:
		return
	var m := to_global(mouth)
	var d := Vector2(p.global_position.x - m.x, p.global_position.z - m.z).length()
	if d > ENTER_DIST or absf(p.global_position.y - m.y) > 3.0:
		return
	if p.stats.in_combat():
		if Combatant.now() > _hint_at:
			_hint_at = Combatant.now() + 3.0
			p.message.emit("You can't enter while in combat")
		return
	Dungeon.enter(zone, index)


## A wall torch: a stick, a pitch-soaked head, flames and a flickering warm light. Its +Z
## points away from the wall (it leans out a little).
static func torch(light_range: float, light_color := Color(1.0, 0.72, 0.45), flame_colors := []) -> Node3D:
	var t := Torch.new()
	var stick := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.035
	cm.bottom_radius = 0.025
	cm.height = 0.6
	cm.radial_segments = 6
	cm.rings = 1
	stick.mesh = cm
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.28, 0.18, 0.1)
	wood.roughness = 0.95
	stick.material_override = wood
	stick.rotation.x = 0.35                 # top leaning out (+Z)
	stick.position = Vector3(0, 0, 0.05)
	t.add_child(stick)
	var head := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.055
	hm.bottom_radius = 0.045
	hm.height = 0.14
	hm.radial_segments = 6
	hm.rings = 1
	head.mesh = hm
	var pitch := StandardMaterial3D.new()
	pitch.albedo_color = Color(0.08, 0.06, 0.05)
	head.material_override = pitch
	var top := Vector3(0, 0.3 * cos(0.35), 0.05 + 0.3 * sin(0.35))
	head.position = top
	head.rotation.x = 0.35
	t.add_child(head)
	var f := flames(0.6, flame_colors)
	f.position = top + Vector3(0, 0.06, 0)
	t.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = light_color
	l.light_energy = 2.0
	l.omni_range = light_range
	l.omni_attenuation = 1.2
	l.position = top + Vector3(0, 0.25, 0.2)
	t.add_child(l)
	t.light = l
	return t


## A tall torch on a pole stuck into the ground (`height` m out of it): a thick pitch-soaked
## head, big flames, a strong flickering light.
## flame_colors, light_color: a crypt's green fire ([] and a default: the ordinary fire).
static func torch_post(height: float, flame_colors := [], light_color := Color(1.0, 0.72, 0.45)) -> Node3D:
	var t := Torch.new()
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.06
	cm.height = height + 0.3
	cm.radial_segments = 7
	cm.rings = 1
	pole.mesh = cm
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.2, 0.14, 0.09)
	wood.roughness = 0.95
	pole.material_override = wood
	pole.position.y = (height + 0.3) * 0.5
	t.add_child(pole)
	var head := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.1
	hm.bottom_radius = 0.075
	hm.height = 0.26
	hm.radial_segments = 7
	hm.rings = 1
	head.mesh = hm
	var pitch := StandardMaterial3D.new()
	pitch.albedo_color = Color(0.07, 0.05, 0.04)
	pitch.roughness = 0.8
	head.material_override = pitch
	head.position.y = height + 0.3 + 0.1
	t.add_child(head)
	var f := flames(1.4, flame_colors)
	f.position.y = height + 0.3 + 0.28
	t.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = light_color
	l.light_energy = 2.6
	l.omni_range = 11.0
	l.omni_attenuation = 1.2
	l.position = Vector3(0, height + 0.3 + 0.5, 0.25)
	t.add_child(l)
	t.light = l
	return t


## Flames (as the camp fire's, Player._flames), `size` times as big.
## colors: [core, fading] (a crypt's green fire); [] the ordinary fire's.
static func flames(size: float, colors := []) -> CPUParticles3D:
	var f := CPUParticles3D.new()
	f.amount = int(14 + 12 * size)
	f.lifetime = 0.55 + 0.15 * size
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 0.1 * size
	f.direction = Vector3.UP
	f.spread = 12.0
	f.gravity = Vector3(0, 1.2, 0)
	f.initial_velocity_min = 0.35 * size
	f.initial_velocity_max = 0.8 * size
	f.scale_amount_min = 0.7
	f.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(1, 0.1))
	f.scale_amount_curve = curve
	var grad := Gradient.new()
	var c0: Color = colors[0] if colors.size() > 0 else Color(1.0, 0.85, 0.35, 1.0)
	var c1: Color = colors[1] if colors.size() > 1 else Color(0.9, 0.2, 0.05, 0.0)
	grad.set_color(0, Color(c0, 1.0))
	grad.set_color(1, Color(c1, 0.0))
	f.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.3) * size
	q.material = _flame_material()
	f.mesh = q
	return f


static var _flame_mat: StandardMaterial3D


static func _flame_material() -> StandardMaterial3D:
	if _flame_mat:
		return _flame_mat
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2((x - 15.5) / 15.5, (y - 15.5) / 15.5 * 0.8).length()
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0)))
	m.albedo_texture = ImageTexture.create_from_image(img)
	_flame_mat = m
	return m


## The torch's light flickers.
class Torch extends Node3D:
	var light: OmniLight3D
	var _base := -1.0
	var _phase := randf() * 100.0

	func _process(_dt: float) -> void:
		if light == null:
			return
		if _base < 0.0:
			_base = light.light_energy
		var t := Time.get_ticks_msec() / 1000.0 + _phase
		light.light_energy = _base * (0.86 + 0.09 * sin(t * 9.1) + 0.06 * sin(t * 23.7 + 1.3))
