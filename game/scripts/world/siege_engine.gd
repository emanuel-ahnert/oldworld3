class_name SiegeEngine
extends Node3D
## A siege engine of the baron's army (Stories "barons_war"; StoryWorks.Stores sets it alight): a
## catapult or a covered ram, by its seed. All of timber, its parts set together here.

var seed := 0
var _wood: StandardMaterial3D
var _dark: StandardMaterial3D
var _iron: StandardMaterial3D


func _ready() -> void:
	_wood = _timber(Color(0.62, 0.47, 0.33))
	_dark = _timber(Color(0.42, 0.31, 0.22))
	_iron = SideQuests.mat(Color(0.16, 0.16, 0.17), 0.6, 0.6)
	if seed % 2 == 0:
		_catapult()
	else:
		_ram()
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(2.6, 2.4, 4.4)
	cs.shape = b
	cs.position.y = 1.2
	body.add_child(cs)
	add_child(body)


static func _timber(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/wood/oak.png")
	m.albedo_color = c
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.7
	m.roughness = 0.95
	return m


func _beam(size: Vector3, at: Vector3, rot := Vector3.ZERO, mat: Material = null) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	SideQuests.part(self, bm, mat if mat else _wood, at, rot)


func _wheels(z: Array, r: float) -> void:
	for q: float in z:
		SideQuests.part(self, SideQuests.cyl(0.09, 0.09, 3.0, 8), _iron, Vector3(0, r, q), Vector3(0, 0, PI / 2))
		for s: float in [-1.0, 1.0]:
			SideQuests.part(self, SideQuests.cyl(r, r, 0.16, 20), _dark, Vector3(s * 1.4, r, q), Vector3(0, 0, PI / 2))
			SideQuests.part(self, SideQuests.cyl(r * 0.28, r * 0.28, 0.26, 12), _iron, Vector3(s * 1.4, r, q), Vector3(0, 0, PI / 2))
			for k in 3:
				_beam(Vector3(0.05, r * 1.9, 0.12), Vector3(s * 1.5, r, q), Vector3(TAU * k / 6.0, 0, 0))


func _catapult() -> void:
	_wheels([-1.5, 1.5], 0.55)
	for s: float in [-1.0, 1.0]:
		_beam(Vector3(0.28, 0.32, 4.4), Vector3(s * 1.05, 0.75, 0))
		_beam(Vector3(0.24, 2.3, 0.3), Vector3(s * 1.05, 1.95, 0.3))
		_beam(Vector3(0.18, 2.3, 0.2), Vector3(s * 1.05, 1.75, 1.05), Vector3(-0.68, 0, 0))
		_beam(Vector3(0.18, 2.0, 0.2), Vector3(s * 1.05, 1.65, -0.45), Vector3(0.68, 0, 0))
	for z: float in [-2.0, 0.0, 2.0]:
		_beam(Vector3(2.2, 0.26, 0.26), Vector3(0, 0.75, z))
	_beam(Vector3(2.5, 0.34, 0.34), Vector3(0, 3.05, 0.3))
	SideQuests.part(self, SideQuests.cyl(0.2, 0.2, 2.0, 12), SideQuests.mat(Color(0.5, 0.42, 0.28), 1.0), Vector3(0, 1.05, 0.3), Vector3(0, 0, PI / 2))
	# The arm drawn down, its bowl with a stone in it.
	var tilt := 0.32
	_beam(Vector3(0.22, 0.24, 3.9), Vector3(0, 1.05 + sin(tilt) * -0.9 + 0.55, -1.25), Vector3(-tilt, 0, 0), _dark)
	SideQuests.part(self, SideQuests.cyl(0.46, 0.26, 0.28, 14), _dark, Vector3(0, 0.95, -3.1), Vector3(-tilt, 0, 0))
	SideQuests.part(self, SideQuests.ball(0.36), SideQuests.mat(Color(0.45, 0.44, 0.42), 1.0), Vector3(0, 1.22, -3.1))
	for q in [Vector3(1.9, 0.3, -1.6), Vector3(2.4, 0.3, -1.0), Vector3(2.1, 0.75, -1.3)]:
		SideQuests.part(self, SideQuests.ball(0.33), SideQuests.mat(Color(0.45, 0.44, 0.42), 1.0), q)


func _ram() -> void:
	_wheels([-1.5, 1.5], 0.45)
	for s: float in [-1.0, 1.0]:
		_beam(Vector3(0.26, 0.3, 4.6), Vector3(s * 1.05, 0.7, 0))
		for z: float in [-2.0, 0.0, 2.0]:
			_beam(Vector3(0.2, 1.7, 0.2), Vector3(s * 1.05, 1.6, z))
		# The roof of planks under hides.
		_beam(Vector3(1.75, 0.1, 5.0), Vector3(s * 0.72, 2.85, 0), Vector3(0, 0, -s * 0.72), _dark)
		_beam(Vector3(0.9, 0.05, 2.2), Vector3(s * 0.85, 2.82, 0.7 * s), Vector3(0, 0, -s * 0.72), SideQuests.mat(Color(0.36, 0.25, 0.16), 1.0))
	_beam(Vector3(0.16, 0.2, 5.1), Vector3(0, 3.42, 0))
	SideQuests.part(self, SideQuests.cyl(0.27, 0.27, 5.4, 14), _wood, Vector3(0, 1.45, 0.4), Vector3(PI / 2, 0, 0))
	SideQuests.part(self, SideQuests.cyl(0.14, 0.34, 0.6, 14), _iron, Vector3(0, 1.45, 3.3), Vector3(PI / 2, 0, 0))
	for z: float in [-1.4, 1.6]:
		for s: float in [-1.0, 1.0]:
			_beam(Vector3(0.05, 1.7, 0.05), Vector3(s * 0.2, 2.35, z), Vector3(0, 0, -s * 0.12), _iron)
