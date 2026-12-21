class_name Workshop
extends Node3D
## A crafter's trade in front of a house of the town (Settlement): the house is one of the land's
## own, and what stands at its door says who works there: the blacksmith's forge with glowing
## coals, an anvil on a stump and a quench barrel; the leatherworker's drying rack of hides and a
## workbench with a rolled hide; the tailor's table of cloth bolts, a dress form and a line of
## hanging cloth. A sign on a post with the trade's name hangs by the door.
## The origin is on the ground in front of the door, +Z out from the house; the crafter stands at
## CRAFTER_AT, the trade's things on the other side of the door (+X), the sign on the crafter's.

const CRAFTER_AT := Vector3(-1.5, 0, 1.3)
const SIGNS := {"blacksmith": "Smithy", "leatherworker": "Leatherworks", "tailor": "Tailor"}
var trade := ""
var _terrain: Terrain


static func build(parent: Node3D, terrain: Terrain, pos: Vector3, yaw: float, p_trade: String) -> Workshop:
	var w := Workshop.new()
	w.name = "Workshop_" + p_trade
	w.trade = p_trade
	w._terrain = terrain
	parent.add_child(w)
	w.position = Vector3(pos.x, terrain.height_at(pos.x, pos.z), pos.z)
	w.rotation.y = yaw
	match p_trade:
		"blacksmith":
			w._smithy()
		"leatherworker":
			w._leatherworks()
		"tailor":
			w._tailor()
	w._sign(SIGNS.get(p_trade, ""))
	return w


## Where the crafter stands, zone-local (the parent's frame).
func crafter_pos() -> Vector3:
	return position + basis * CRAFTER_AT


## The ground's height at a local point, relative to the origin (each thing on its own ground).
func _g(x: float, z: float) -> float:
	var p := position + basis * Vector3(x, 0, z)
	return _terrain.height_at(p.x, p.z) - position.y


func _wood(along_x := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wood_weathered.gdshader")
	if along_x:
		m.set_shader_parameter("along_x", true)
	return m


func _mat(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _cloth(c: Color, leather := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cloth.gdshader")
	m.set_shader_parameter("kind", 1 if leather else 0)
	m.set_shader_parameter("tint", c)
	return m


func _box(at: Vector3, size: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.rotation = rot
	mi.position = at
	add_child(mi)
	return mi


func _cyl(at: Vector3, r_top: float, r_bot: float, h: float, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 20
	mi.mesh = cm
	mi.material_override = mat
	mi.rotation = rot
	mi.position = at
	add_child(mi)
	return mi


func _line(a: Vector3, b: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.015, 0.015, a.distance_to(b))
	mi.mesh = bm
	mi.material_override = mat
	mi.basis = Basis.looking_at(b - a, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	mi.position = (a + b) / 2.0
	add_child(mi)


func _solid(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	body.position = at
	add_child(body)


## A plain table: a top on four legs, `at` the middle of the floor under it.
func _table(at: Vector3, w: float, d: float, h: float) -> void:
	_box(at + Vector3(0, h - 0.03, 0), Vector3(w, 0.06, d), _wood(true))
	var leg := _wood()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(at + Vector3(sx * (w / 2.0 - 0.07), (h - 0.06) / 2.0, sz * (d / 2.0 - 0.07)), Vector3(0.07, h - 0.06, 0.07), leg)
	_solid(at + Vector3(0, h / 2.0, 0), Vector3(w, h, d))


## The blacksmith's: a stone forge with a bed of glowing coals under a hood, a bellows at its side,
## an anvil on a stump before it, a quench barrel.
func _smithy() -> void:
	var stone := _mat(Color(0.38, 0.36, 0.33), 0.95)
	var f := Vector3(2.9, _g(2.9, 0.6), 0.6)
	_box(f + Vector3(0, 0.42, 0), Vector3(1.4, 0.84, 1.0), stone)
	_box(f + Vector3(0, 0.88, 0), Vector3(1.5, 0.08, 1.1), _mat(Color(0.3, 0.29, 0.27), 0.95))
	var coals := StandardMaterial3D.new()
	coals.albedo_color = Color(0.12, 0.05, 0.03)
	coals.emission_enabled = true
	coals.emission = Color(1.0, 0.36, 0.08)
	coals.emission_energy_multiplier = 2.6
	_box(f + Vector3(0, 0.95, 0.05), Vector3(0.8, 0.06, 0.55), coals)
	# The hood over it, on two stone cheeks at the back, and its chimney up the house's front.
	for sx: float in [-1.0, 1.0]:
		_box(f + Vector3(sx * 0.62, 1.25, -0.38), Vector3(0.18, 0.7, 0.24), stone)
	_box(f + Vector3(0, 1.7, -0.25), Vector3(1.45, 0.2, 0.6), stone, Vector3(-0.35, 0, 0))
	_box(f + Vector3(0, 2.3, -0.38), Vector3(0.5, 1.2, 0.36), stone)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.5, 0.2)
	glow.light_energy = 1.4
	glow.omni_range = 3.2
	glow.position = f + Vector3(0, 1.2, 0.4)
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 40.0
	glow.distance_fade_length = 10.0
	add_child(glow)
	_solid(f + Vector3(0, 0.6, 0), Vector3(1.5, 1.2, 1.1))
	# The bellows on the forge's far side: two boards and leather between, the nozzle into it.
	var b := Vector3(f.x + 1.05, f.y, f.z + 0.05)
	_box(b + Vector3(0, 0.62, 0), Vector3(0.5, 0.04, 0.8), _wood(true), Vector3(0, 0, 0.1))
	_box(b + Vector3(0, 0.48, 0), Vector3(0.48, 0.2, 0.7), _cloth(Color(0.3, 0.19, 0.1), true))
	_box(b + Vector3(0, 0.36, 0), Vector3(0.5, 0.04, 0.8), _wood(true))
	_box(b + Vector3(0, 0.18, 0), Vector3(0.3, 0.36, 0.3), _wood())
	_cyl(b + Vector3(-0.34, 0.5, 0), 0.03, 0.05, 0.3, _mat(Color(0.2, 0.19, 0.18), 0.5, 0.7), Vector3(0, 0, PI / 2.0))
	# The anvil on its stump, before the forge: a face with a horn, a waist, a foot.
	var iron := _mat(Color(0.17, 0.17, 0.18), 0.45, 0.8)
	var a := Vector3(2.4, _g(2.4, 1.85), 1.85)
	_cyl(a + Vector3(0, 0.23, 0), 0.27, 0.3, 0.46, _wood())
	_box(a + Vector3(0, 0.5, 0), Vector3(0.36, 0.08, 0.24), iron)
	_box(a + Vector3(0, 0.6, 0), Vector3(0.2, 0.14, 0.14), iron)
	_box(a + Vector3(0, 0.73, 0), Vector3(0.5, 0.13, 0.2), iron)
	_cyl(a + Vector3(0.38, 0.75, 0), 0.0, 0.085, 0.28, iron, Vector3(0, 0, -PI / 2.0))
	# A hammer and tongs on it.
	_box(a + Vector3(-0.05, 0.815, 0.03), Vector3(0.05, 0.03, 0.3), _wood(), Vector3(0, 0.4, 0))
	_box(a + Vector3(-0.1, 0.83, -0.08), Vector3(0.12, 0.05, 0.05), iron, Vector3(0, 0.4, 0))
	_solid(a + Vector3(0, 0.4, 0), Vector3(0.6, 0.8, 0.6))
	# The quench barrel, water in it.
	var q := Vector3(4.35, _g(4.35, 1.7), 1.7)
	_barrel(q, Color(0.12, 0.16, 0.17))


## A staved barrel with a liquid's surface in it.
func _barrel(at: Vector3, liquid: Color) -> void:
	var tub := _cyl(at + Vector3(0, 0.35, 0), 0.32, 0.28, 0.7, _wood())
	(tub.mesh as CylinderMesh).cap_top = false
	var lm := _mat(liquid, 0.15)
	lm.metallic_specular = 0.6
	_cyl(at + Vector3(0, 0.62, 0), 0.3, 0.3, 0.02, lm)
	var iron := _mat(Color(0.16, 0.15, 0.14), 0.6, 0.6)
	for hy: float in [0.12, 0.56]:
		var hoop := MeshInstance3D.new()
		var tm := TorusMesh.new()
		var rr := lerpf(0.28, 0.32, hy / 0.7)
		tm.inner_radius = rr - 0.005
		tm.outer_radius = rr + 0.022
		hoop.mesh = tm
		hoop.material_override = iron
		hoop.position = at + Vector3(0, hy, 0)
		add_child(hoop)
	_solid(at + Vector3(0, 0.35, 0), Vector3(0.6, 0.7, 0.6))


## The leatherworker's: hides hung over a drying rack, a workbench with a rolled hide, straps and a
## knife, a stack of finished hides on a crate.
func _leatherworks() -> void:
	var r := Vector3(3.1, _g(3.1, 0.5), 0.5)
	var post := _wood()
	for sx: float in [-1.0, 1.0]:
		_box(r + Vector3(sx * 1.15, 0.85, 0), Vector3(0.1, 1.9, 0.1), post)
	_box(r + Vector3(0, 1.75, 0), Vector3(2.6, 0.09, 0.09), _wood(true))
	var tones := [Color(0.5, 0.33, 0.18), Color(0.36, 0.22, 0.12), Color(0.58, 0.42, 0.26)]
	for i in 3:
		var hide := MeshInstance3D.new()
		hide.mesh = HideRack.hide_mesh(0.32, 0.42)
		var hm := _cloth(tones[i], true)
		hide.material_override = hm
		hide.position = r + Vector3(-0.75 + 0.75 * i, 1.32, 0.05 if i != 1 else -0.05)
		hide.rotation.y = 0.0 if i != 1 else PI
		add_child(hide)
	_solid(r + Vector3(0, 0.95, 0), Vector3(2.4, 1.9, 0.25))
	# The workbench, out front.
	var t := Vector3(2.5, _g(2.5, 1.9), 1.9)
	_table(t, 1.5, 0.65, 0.85)
	_cyl(t + Vector3(-0.3, 0.97, 0), 0.1, 0.1, 0.62, _cloth(Color(0.42, 0.26, 0.14), true), Vector3(PI / 2.0, 0, 0))
	_box(t + Vector3(0.3, 0.86, 0.05), Vector3(0.6, 0.01, 0.42), _cloth(Color(0.55, 0.38, 0.22), true))
	for k in 3:
		_box(t + Vector3(0.15 + 0.12 * k, 0.875, -0.18), Vector3(0.04, 0.012, 0.5), _cloth(Color(0.22, 0.13, 0.07), true), Vector3(0, 0.1 * k, 0))
	_box(t + Vector3(0.55, 0.875, 0.18), Vector3(0.16, 0.01, 0.03), _mat(Color(0.6, 0.6, 0.6), 0.3, 0.9), Vector3(0, 0.5, 0))
	# Finished hides, folded, on a crate.
	var c := Vector3(4.35, _g(4.35, 1.6), 1.6)
	_box(c + Vector3(0, 0.3, 0), Vector3(0.6, 0.6, 0.6), _wood(true))
	for k in 4:
		_box(c + Vector3(0, 0.62 + 0.04 * k, 0), Vector3(0.5 - 0.03 * k, 0.04, 0.42), _cloth(tones[k % 3].darkened(0.1 * k), true), Vector3(0, 0.15 * k, 0))
	_solid(c + Vector3(0, 0.38, 0), Vector3(0.6, 0.76, 0.6))


## The tailor's: a table of cloth bolts, a dress form in a half-made coat, a line of hanging cloth.
func _tailor() -> void:
	var t := Vector3(2.6, _g(2.6, 1.8), 1.8)
	_table(t, 1.6, 0.7, 0.85)
	var bolts := [Color(0.42, 0.07, 0.06), Color(0.1, 0.15, 0.4), Color(0.58, 0.44, 0.15), Color(0.2, 0.28, 0.13)]
	for i in bolts.size():
		_cyl(t + Vector3(-0.55 + 0.3 * i, 0.94, 0), 0.08, 0.08, 0.6, _cloth(bolts[i]), Vector3(PI / 2.0, 0, 0))
	# A length unrolled over the table's edge, shears on it.
	_box(t + Vector3(0.6, 0.86, 0.1), Vector3(0.35, 0.01, 0.5), _cloth(Color(0.8, 0.77, 0.68)))
	_box(t + Vector3(0.6, 0.7, 0.36), Vector3(0.35, 0.32, 0.01), _cloth(Color(0.8, 0.77, 0.68)))
	_box(t + Vector3(0.62, 0.875, 0.0), Vector3(0.03, 0.01, 0.18), _mat(Color(0.6, 0.6, 0.6), 0.3, 0.9), Vector3(0, 0.3, 0))
	# The dress form: a padded torso on a pole and three feet, a coat pinned on it.
	var d := Vector3(4.15, _g(4.15, 1.4), 1.4)
	var dark := _wood()
	_cyl(d + Vector3(0, 0.6, 0), 0.025, 0.025, 1.2, dark)
	for k in 3:
		_box(d + Vector3(0, 0.03, 0), Vector3(0.05, 0.05, 0.6), dark, Vector3(0, TAU * k / 3.0, 0))
	_cyl(d + Vector3(0, 1.35, 0), 0.2, 0.16, 0.5, _cloth(Color(0.3, 0.12, 0.22)))
	_cyl(d + Vector3(0, 1.62, 0), 0.07, 0.19, 0.06, _cloth(Color(0.3, 0.12, 0.22)))
	_cyl(d + Vector3(0, 1.15, 0), 0.165, 0.17, 0.08, _cloth(Color(0.62, 0.5, 0.25)))
	_cyl(d + Vector3(0, 1.7, 0), 0.03, 0.03, 0.1, dark)
	_solid(d + Vector3(0, 0.85, 0), Vector3(0.45, 1.7, 0.45))
	# A line between two posts along the house, lengths of dyed cloth drying on it.
	var l := Vector3(3.1, _g(3.1, 0.35), 0.35)
	for sx: float in [-1.0, 1.0]:
		_box(l + Vector3(sx * 1.2, 0.95, 0), Vector3(0.08, 1.9, 0.08), _wood())
	var cord := _mat(Color(0.55, 0.5, 0.4))
	_line(l + Vector3(-1.2, 1.82, 0), l + Vector3(1.2, 1.82, 0), cord)
	var hung := [Color(0.28, 0.14, 0.36), Color(0.78, 0.5, 0.1), Color(0.1, 0.3, 0.3)]
	for i in hung.size():
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.55, 0.9 - 0.15 * i)
		q.mesh = qm
		var cm := _cloth(hung[i])
		q.material_override = cm
		q.position = l + Vector3(-0.7 + 0.7 * i, 1.82 - qm.size.y / 2.0, 0)
		add_child(q)                           # (the cloth shader draws both sides)
	_solid(l + Vector3(0, 0.95, 0), Vector3(2.5, 1.9, 0.2))


## The sign: a post by the door, an arm out from it and a board hung under its end, facing out
## from the house, the trade's name painted on it.
func _sign(text: String) -> void:
	if text == "":
		return
	var s := Vector3(-2.7, _g(-2.7, 0.4), 0.4)
	_box(s + Vector3(0, 1.4, 0), Vector3(0.12, 2.8, 0.12), _wood())
	_box(s + Vector3(0, 2.65, 0.45), Vector3(0.07, 0.07, 1.0), _wood())
	var iron := _mat(Color(0.15, 0.14, 0.13), 0.6, 0.6)
	for dz: float in [0.62, 0.88]:
		_line(s + Vector3(0, 2.62, dz), s + Vector3(0, 2.38, dz), iron)
	_box(s + Vector3(0, 2.15, 0.75), Vector3(0.66, 0.48, 0.05), _wood(true))
	for side: float in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = text
		l.font_size = 64
		l.pixel_size = 0.0021 if text.length() < 8 else 0.0014
		l.modulate = Color(0.95, 0.82, 0.45)
		l.outline_size = 10
		l.outline_modulate = Color(0.12, 0.07, 0.03)
		l.double_sided = false
		l.shaded = true
		l.position = s + Vector3(0, 2.15, 0.75 + side * 0.03)
		l.rotation.y = 0.0 if side > 0.0 else PI
		l.visibility_range_end = 45.0
		add_child(l)
	_solid(s + Vector3(0, 1.4, 0), Vector3(0.2, 2.8, 0.2))
