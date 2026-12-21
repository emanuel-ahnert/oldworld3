class_name HideRack
extends Node3D
## The tanner's corner (Settlement): a hide laced into a wooden frame, and three dye vats (red,
## blue, yellow) by it, so his trade reads from across the plaza.

const FRAME_W := 1.7
const FRAME_H := 1.9
const VAT_R := 0.33


static func build(parent: Node3D, terrain: Terrain, pos: Vector3, yaw: float) -> HideRack:
	var r := HideRack.new()
	r.name = "HideRack"
	parent.add_child(r)
	r.position = Vector3(pos.x, terrain.height_at(pos.x, pos.z), pos.z)
	r.rotation.y = yaw
	r._make()
	return r


func _make() -> void:
	var wood := ShaderMaterial.new()
	wood.shader = load("res://shaders/wood_weathered.gdshader")
	var wood_x := ShaderMaterial.new()
	wood_x.shader = wood.shader
	wood_x.set_shader_parameter("along_x", true)
	# The frame: two posts dug in, a beam on top, a rail low down.
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(sx * FRAME_W / 2.0, FRAME_H / 2.0 - 0.1, 0), Vector3(0.11, FRAME_H + 0.2, 0.11), wood)
	_box(Vector3(0, FRAME_H - 0.08, 0), Vector3(FRAME_W + 0.3, 0.1, 0.1), wood_x)
	_box(Vector3(0, 0.32, 0), Vector3(FRAME_W, 0.08, 0.08), wood_x)
	# The hide: a stretched skin (a lobe at each corner where the legs were), laced to the frame.
	var hide := ShaderMaterial.new()
	hide.shader = load("res://shaders/cloth.gdshader")
	hide.set_shader_parameter("kind", 1)
	hide.set_shader_parameter("tint", Color(0.5, 0.34, 0.2))
	var mi := MeshInstance3D.new()
	mi.mesh = hide_mesh(0.62, 0.66)
	mi.material_override = hide
	mi.position = Vector3(0, 1.08, 0)
	add_child(mi)
	var cord := StandardMaterial3D.new()
	cord.albedo_color = Color(0.3, 0.22, 0.14)
	cord.roughness = 0.9
	for k in 4:
		var y := 0.62 + 0.3 * k
		for sx: float in [-1.0, 1.0]:
			var x0: float = sx * 0.5 * (1.0 - 0.15 * absf(k - 1.5))
			_line(Vector3(x0, 1.08 + (y - 1.08) * 0.95, 0), Vector3(sx * FRAME_W / 2.0, y, 0), cord)
	_line(Vector3(0, 1.72, 0), Vector3(0, FRAME_H - 0.12, 0), cord)
	_line(Vector3(0, 0.44, 0), Vector3(0, 0.36, 0), cord)
	# Three dye vats beside it: staved tubs, the dye's surface inside.
	var stave := ShaderMaterial.new()
	stave.shader = wood.shader
	var dyes := [Color(0.42, 0.04, 0.03), Color(0.05, 0.09, 0.32), Color(0.62, 0.42, 0.05)]
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.16, 0.15, 0.14)
	iron.metallic = 0.6
	iron.roughness = 0.6
	for i in 3:
		var at := Vector3(FRAME_W / 2.0 + 0.75 + 0.85 * (i % 2), 0, 0.5 + 0.8 * i)
		var tub := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = VAT_R
		cm.bottom_radius = VAT_R * 0.88
		cm.height = 0.62
		cm.cap_top = false
		tub.mesh = cm
		tub.material_override = stave
		tub.position = at + Vector3(0, 0.31, 0)
		add_child(tub)
		var liquid := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = VAT_R - 0.03
		lm.bottom_radius = VAT_R - 0.03
		lm.height = 0.02
		liquid.mesh = lm
		var dm := StandardMaterial3D.new()
		dm.albedo_color = dyes[i]
		dm.roughness = 0.35
		dm.metallic_specular = 0.25         # (glossier, the sky washed the dye out to pastel)
		liquid.material_override = dm
		liquid.position = at + Vector3(0, 0.52, 0)
		add_child(liquid)
		for hy: float in [0.12, 0.48]:
			var hoop := MeshInstance3D.new()
			var tm := TorusMesh.new()
			var rr := lerpf(VAT_R * 0.88, VAT_R, hy / 0.62)
			tm.inner_radius = rr - 0.005
			tm.outer_radius = rr + 0.022
			hoop.mesh = tm
			hoop.material_override = iron
			hoop.position = at + Vector3(0, hy, 0)
			add_child(hoop)
		_solid(at + Vector3(0, 0.31, 0), Vector3(VAT_R * 1.8, 0.62, VAT_R * 1.8))
	_solid(Vector3(0, FRAME_H / 2.0, 0), Vector3(FRAME_W + 0.2, FRAME_H, 0.2))


## A hide's outline: an oval body pinched at the waist, a lobe at each corner (the legs).
static func hide_mesh(w: float, h: float) -> ArrayMesh:
	var pts := PackedVector2Array()
	var n := 48
	for k in n:
		var a := TAU * k / n
		# Legs out at the four diagonals, the flanks drawn in between, the neck a short lobe on top.
		var r := 0.86 + 0.42 * pow(absf(sin(2.0 * a)), 10.0) - 0.12 * pow(absf(cos(a)), 2.0) + 0.16 * pow(maxf(0.0, sin(a)), 30.0)
		pts.append(Vector2(cos(a) * w * r, sin(a) * h * r))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in n:
		var p0 := pts[k]
		var p1 := pts[(k + 1) % n]
		for p: Vector2 in [Vector2.ZERO, p1, p0]:
			st.set_normal(Vector3(0, 0, 1))
			st.set_uv(p * 0.12 + Vector2(0.43, 0.43))        # (small: the leather's panel seams stay off it)
			st.set_color(Color(clampf(1.0 - p.length() / (w * 1.1), 0.0, 1.0) * 3.0, 1.0, 0.0, 0.5))
			st.add_vertex(Vector3(p.x, p.y, 0))
	return st.commit()


func _box(at: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	add_child(mi)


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
