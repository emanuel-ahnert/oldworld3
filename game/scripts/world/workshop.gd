class_name Workshop
extends Node3D
## A crafter's trade in front of a house of the town (Settlement): the house is one of the land's
## own, and what stands at its door says who works there (the blacksmith has his own open smithy
## instead: build_smithy); the leatherworker's drying rack of hides and a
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
		"leatherworker":
			w._leatherworks()
		"tailor":
			w._tailor()
	w._sign(SIGNS.get(p_trade, ""))
	return w


## The blacksmith's open smithy, its middle at `center` (zone-local), its front turned by `yaw`;
## on the highest ground under it (its floor slab reaches down over a slope).
static func build_smithy(parent: Node3D, terrain: Terrain, center: Vector3, yaw: float, grime: float) -> Workshop:
	var w := Workshop.new()
	w.name = "Workshop_blacksmith"
	w.trade = "blacksmith"
	w._terrain = terrain
	parent.add_child(w)
	var g := -INF
	var b := Basis(Vector3.UP, yaw)
	for x: float in [-3.2, 0.0, 3.2]:
		for z: float in [-2.3, 0.0, 2.3]:
			var q := center + b * Vector3(x, 0, z)
			g = maxf(g, terrain.height_at(q.x, q.z))
	w.position = Vector3(center.x, g - float(SMITHY.floor) + 0.02, center.z)
	w.rotation.y = yaw
	w._smithy(grime)
	w._sign(SIGNS.blacksmith, Vector3(float(SMITHY.w) / 2.0 + 0.6, 0, float(SMITHY.d) / 2.0 + 0.2))
	return w


## Where the crafter stands, zone-local (the parent's frame).
func crafter_pos() -> Vector3:
	return position + basis * (SMITH_AT + Vector3(0, float(SMITHY.floor), 0) if trade == "blacksmith" else CRAFTER_AT)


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


## A solid of any shape: the hull of `pts` (the smithy's roof and gables).
func _solid_hull(pts: PackedVector3Array) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	cs.shape = sh
	body.add_child(cs)
	add_child(body)


## A plain table: a top on four legs, `at` the middle of the floor under it.
func _table(at: Vector3, w: float, d: float, h: float) -> void:
	_box(at + Vector3(0, h - 0.03, 0), Vector3(w, 0.06, d), _wood(true))
	var leg := _wood()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(at + Vector3(sx * (w / 2.0 - 0.07), (h - 0.06) / 2.0, sz * (d / 2.0 - 0.07)), Vector3(0.07, h - 0.06, 0.07), leg)
	_solid(at + Vector3(0, h / 2.0, 0), Vector3(w, h, d))


## The blacksmith's: his own open smithy (assets/buildings/smithy_open.glb, tools/pipeline/smithy.py)
## in place of a house, walked into from the front: the forge (part of the building: a hearth
## under the chimney at the back left, its hood up into it, bellows beside it; its coals glowing,
## shaders/coals), the smith before it facing out, the anvil on its stump at his hand, a quench
## barrel, iron on a rack. The origin is the smithy's middle on
## its floor's foot; its front +Z. Its walls, roof and gables are solid (the camera keeps inside
## under the roof).
const SMITHY := {"w": 7.0, "d": 5.0, "eave": 2.9, "ridge": 4.5, "over": 0.45, "wall": 0.4, "floor": 0.12}
const SMITH_AT := Vector3(-0.55, 0, -0.45)
var _glow: OmniLight3D


func _smithy(grime: float) -> void:
	var w: float = SMITHY.w
	var d: float = SMITHY.d
	var eave: float = SMITHY.eave
	var wall: float = SMITHY.wall
	var fl: float = SMITHY.floor
	var path := "res://assets/buildings/smithy_open.glb"
	var house: Node3D = load(path).instantiate()
	add_child(house)
	Placement.weather(house, path, grime)
	# Walls and posts solid, the open front and the inside free.
	_solid(Vector3(0, eave / 2.0, -d / 2.0 + wall / 2.0), Vector3(w, eave, wall))
	for sx: float in [-1.0, 1.0]:
		_solid(Vector3(sx * (w / 2.0 - wall / 2.0), eave / 2.0, 0), Vector3(wall, eave, d))
	for x: float in [-w / 2.0 + 0.2, -1.35, 1.35, w / 2.0 - 0.2]:
		_solid(Vector3(x, eave / 2.0, d / 2.0 - 0.14), Vector3(0.3, eave, 0.3))
	# The roof and the gables over the side walls solid too, for the camera: inside, it stays
	# under the roof (none, it rose out through it and over the walls, and looked in through
	# the roof, or through a wall from outside).
	var ridge: float = SMITHY.ridge
	var over: float = SMITHY.over
	var hw := w / 2.0 + over
	var ze := eave - over * (ridge - eave) / (d / 2.0)
	for sz: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for x: float in [-hw, hw]:
			for k: float in [0.0, 0.14]:
				pts.append(Vector3(x, ridge + k, 0))
				pts.append(Vector3(x, ze + k, sz * (d / 2.0 + over)))
		_solid_hull(pts)
	for sx: float in [-1.0, 1.0]:
		var xi := sx * (w / 2.0 - wall / 2.0)
		var tri := PackedVector3Array()
		for x: float in [xi - wall / 2.0, xi + wall / 2.0]:
			tri.append_array([Vector3(x, eave - 0.05, -d / 2.0), Vector3(x, eave - 0.05, d / 2.0), Vector3(x, ridge, 0)])
		_solid_hull(tri)
	# The forge is the building's (under the chimney, its hood up into it): its coals glow
	# (shaders/coals), its fire lights the room; the hearth and the bellows solid.
	var coals := house.find_child("coals", true, false) as MeshInstance3D
	var heart := Vector3(-2.2, 0.8, -1.48)
	if coals:
		var cm := ShaderMaterial.new()
		cm.shader = load("res://shaders/coals.gdshader")
		cm.set_shader_parameter("heart", heart)
		coals.material_override = cm
	_solid(Vector3(-2.1, 0.5, -1.38), Vector3(2.0, 1.0, 1.45))
	_solid(Vector3(-0.66, 0.6, -1.75), Vector3(1.05, 1.2, 0.6))
	# The hood over it and the chimney up from it to the roof (the camera stuck in the hood).
	_solid_hull(PackedVector3Array([Vector3(-3.1, 1.54, -2.1), Vector3(-1.1, 1.54, -2.1), Vector3(-3.1, 1.54, -0.65), Vector3(-1.1, 1.54, -0.65),
		Vector3(-2.75, 2.35, -2.1), Vector3(-1.35, 2.35, -2.1), Vector3(-2.75, 2.35, -1.6), Vector3(-1.35, 2.35, -1.6)]))
	_solid(Vector3(-2.05, 3.4, -1.85), Vector3(1.4, 2.2, 0.5))
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.5, 0.2)
	_glow.light_energy = 1.8
	_glow.omni_range = 5.0
	_glow.position = heart + Vector3(0, 0.45, 0.5)
	_glow.distance_fade_enabled = true
	_glow.distance_fade_begin = 40.0
	_glow.distance_fade_length = 10.0
	add_child(_glow)
	_anvil(Vector3(0.45, fl, -0.75), 0.5)          # (at his hand: the fire, him, the anvil)
	_barrel(Vector3(0.35, fl, -d / 2.0 + wall + 0.4), Color(0.12, 0.16, 0.17))
	# Iron stock and finished pieces along the right wall: a rack of bars, a stack of blades.
	var iron := _mat(Color(0.2, 0.2, 0.21), 0.45, 0.8)
	var r := Vector3(w / 2.0 - wall - 0.35, fl, -0.6)
	_box(r + Vector3(0, 0.45, 0), Vector3(0.5, 0.9, 1.6), _wood())
	for k in 6:
		_box(r + Vector3(-0.05 + 0.02 * k, 0.95 + 0.02 * k, -0.6 + 0.24 * k), Vector3(0.04, 0.04, 1.3), iron, Vector3(PI / 2.0 - 0.2, 0, 0))
	_solid(r + Vector3(0, 0.6, 0), Vector3(0.6, 1.2, 1.7))


func _process(_dt: float) -> void:
	if _glow:
		var t := Time.get_ticks_msec() / 1000.0
		_glow.light_energy = 1.7 + 0.25 * sin(t * 1.3) + 0.12 * sin(t * 4.7 + 1.0)    # (the coals breathing)


## An anvil on a stump: a face with a horn, a waist, a foot; a hammer and tongs on it.
func _anvil(a: Vector3, turn := 0.0) -> void:
	var iron := _mat(Color(0.17, 0.17, 0.18), 0.45, 0.8)
	var n := Node3D.new()
	n.position = a
	n.rotation.y = turn
	add_child(n)
	var parts := [
		[Vector3(0, 0.5, 0), Vector3(0.36, 0.08, 0.24)], [Vector3(0, 0.6, 0), Vector3(0.2, 0.14, 0.14)],
		[Vector3(0, 0.73, 0), Vector3(0.5, 0.13, 0.2)]]
	var stump := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.27
	cm.bottom_radius = 0.3
	cm.height = 0.46
	stump.mesh = cm
	stump.material_override = _wood()
	stump.position = Vector3(0, 0.23, 0)
	n.add_child(stump)
	for pt: Array in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = pt[1]
		mi.mesh = bm
		mi.material_override = iron
		mi.position = pt[0]
		n.add_child(mi)
	var horn := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.0
	hm.bottom_radius = 0.085
	hm.height = 0.28
	horn.mesh = hm
	horn.material_override = iron
	horn.position = Vector3(0.38, 0.75, 0)
	horn.rotation = Vector3(0, 0, -PI / 2.0)
	n.add_child(horn)
	for t: Array in [[Vector3(-0.05, 0.815, 0.03), Vector3(0.05, 0.03, 0.3), _wood()], [Vector3(-0.1, 0.83, -0.08), Vector3(0.12, 0.05, 0.05), iron]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = t[1]
		mi.mesh = bm
		mi.material_override = t[2]
		mi.position = t[0]
		mi.rotation.y = 0.4
		n.add_child(mi)
	_solid(a + Vector3(0, 0.4, 0), Vector3(0.6, 0.8, 0.6))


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
func _sign(text: String, at := Vector3(-2.7, 0, 0.4)) -> void:
	if text == "":
		return
	var s := Vector3(at.x, _g(at.x, at.z), at.z)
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
