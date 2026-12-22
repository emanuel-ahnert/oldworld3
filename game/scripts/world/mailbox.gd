class_name Mailbox
extends Node3D
## The town's mailbox (Mail), by the notice board: a red letterbox with a rounded lid and a brass
## slot on an oak post, its little brass flag up while mail waits for the hero. Its front is +Z.

const POST := 0.95         ## m, the post's height
const W := 0.46            ## the box: across, high (to where the lid curves), deep
const H := 0.34
const D := 0.6
const RED := Color(0.55, 0.09, 0.07)

var _flag: Node3D


static func build(parent: Node3D, terrain: Terrain, pos: Vector3, yaw: float) -> Mailbox:
	var m := Mailbox.new()
	m.name = "Mailbox"
	parent.add_child(m)
	m.position = Vector3(pos.x, terrain.height_at(pos.x, pos.z), pos.z)
	m.rotation.y = yaw
	m._make()
	return m


func _make() -> void:
	var wood := ShaderMaterial.new()
	wood.shader = load("res://shaders/wood_weathered.gdshader")
	var wood_x := ShaderMaterial.new()
	wood_x.shader = wood.shader
	wood_x.set_shader_parameter("along_x", true)
	var red := _mat(RED, 0.55, 0.0)
	var dark := _mat(Color(0.03, 0.02, 0.02), 0.9, 0.0)
	var brass := _mat(Color(0.8, 0.58, 0.24), 0.35, 0.85)
	var iron := _mat(Color(0.13, 0.12, 0.12), 0.6, 0.6)
	_box(Vector3(0, POST * 0.5 - 0.2, 0), Vector3(0.14, POST + 0.4, 0.14), wood)
	_box(Vector3(0, POST - 0.02, 0), Vector3(W + 0.08, 0.05, D + 0.06), wood_x)            # the shelf it stands on
	for sz in [-1.0, 1.0]:                                                                 # its braces
		_box(Vector3(0, POST - 0.17, sz * 0.15), Vector3(0.07, 0.36, 0.06), wood).rotation.x = sz * deg_to_rad(45)
	for k in 3:                                                                            # a stone foot
		var a := TAU * k / 3.0 + 0.4
		var s := _box(Vector3(cos(a) * 0.12, 0.03, sin(a) * 0.12), Vector3(0.24, 0.16, 0.2), _mat(Color(0.4, 0.39, 0.37).darkened(0.08 * k), 0.95, 0.0))
		s.rotation = Vector3(0.1 * k, a * 1.7, 0.08)
	# The box, its lid half a barrel lying front to back, iron bands round both ends.
	_box(Vector3(0, POST + H * 0.5, 0), Vector3(W, H, D), red)
	_barrel(W * 0.5, D, 0.0, red)
	for sz in [-1.0, 1.0]:
		_barrel(W * 0.5 + 0.015, 0.045, sz * (D * 0.5 - 0.06), iron)
		for sx in [-1.0, 1.0]:
			_box(Vector3(sx * (W * 0.5 + 0.004), POST + H * 0.5, sz * (D * 0.5 - 0.06)), Vector3(0.022, H, 0.045), iron)
	# The front: a brass slot with its flap, an envelope of brass under it, a keyhole.
	var f := D * 0.5
	_box(Vector3(0, POST + H + 0.02, f + 0.006), Vector3(0.31, 0.085, 0.014), brass)
	_box(Vector3(0, POST + H + 0.012, f + 0.012), Vector3(0.25, 0.026, 0.01), dark)
	_box(Vector3(0, POST + H + 0.043, f + 0.026), Vector3(0.27, 0.036, 0.01), brass).rotation.x = deg_to_rad(-28)
	_box(Vector3(0, POST + 0.17, f + 0.005), Vector3(0.19, 0.125, 0.012), brass)
	for sx in [-1.0, 1.0]:                                                                 # (the envelope's flap)
		_box(Vector3(sx * 0.045, POST + 0.198, f + 0.013), Vector3(0.112, 0.01, 0.006), dark).rotation.z = sx * deg_to_rad(32)
	# The flag on its right side, turning on a pin: up while there is mail.
	_flag = Node3D.new()
	add_child(_flag)
	_flag.position = Vector3(W * 0.5 + 0.03, POST + H * 0.62, 0.02)
	_box(Vector3(0, 0.16, 0), Vector3(0.018, 0.34, 0.03), brass, _flag)
	_box(Vector3(0, 0.29, -0.075), Vector3(0.016, 0.1, 0.15), brass, _flag)
	_flag.rotation.x = PI / 2.0
	var l := Label3D.new()
	l.text = "Mailbox"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.font_size = 24
	l.outline_size = 8
	l.modulate = Color(1.0, 0.85, 0.4)
	l.visibility_range_end = 30.0
	add_child(l)
	l.position.y = POST + H + W * 0.5 + 0.3
	var body := StaticBody3D.new()
	add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(W, POST + H + W * 0.5, D)
	cs.shape = bs
	cs.position.y = bs.size.y * 0.5
	body.add_child(cs)


func _process(dt: float) -> void:
	if World.player == null:
		return
	var up := not Mail.waiting(World.player.cls).is_empty()
	_flag.rotation.x = move_toward(_flag.rotation.x, 0.0 if up else PI / 2.0, dt * 5.0)


func _mat(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _box(at: Vector3, size: Vector3, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = at
	return mi


## The lid: a cylinder lying along Z, its lower half inside the box.
func _barrel(r: float, length: float, z: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = length
	cm.radial_segments = 32
	mi.mesh = cm
	mi.material_override = mat
	add_child(mi)
	mi.rotation.x = PI / 2.0
	mi.position = Vector3(0, POST + H, z)
