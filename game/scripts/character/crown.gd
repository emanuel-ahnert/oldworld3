class_name Crown
extends RefCounted
## A king's crown (the dungeons' end bosses, Dungeon.KINDS "king"; enemy data "crown"): a band
## with `points` spikes round its top and a gem at each spike's foot, made here. Keys: metal,
## gem (colours), points, r (the band's radius, m in the body's space), h (its height), spike
## (the spikes' height), ice (clear glowing ice instead of metal), at (offset from the head
## bone, character space), tilt (degrees back).

static func make(c: Dictionary) -> Node3D:
	var n := int(c.get("points", 6))
	var r := float(c.get("r", 0.115))
	var h := float(c.get("h", 0.05))
	var spike := float(c.get("spike", 0.07))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := n * 4
	var thick := 0.012
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		for side in [r, r - thick]:
			var p00 := Vector3(cos(a0) * side, 0, sin(a0) * side)
			var p10 := Vector3(cos(a1) * side, 0, sin(a1) * side)
			var p01 := p00 + Vector3(0, h, 0)
			var p11 := p10 + Vector3(0, h, 0)
			_quad(st, p00, p10, p11, p01, side < r)
		# The rim on top and below.
		for y in [0.0, h]:
			var o0 := Vector3(cos(a0) * r, y, sin(a0) * r)
			var o1 := Vector3(cos(a1) * r, y, sin(a1) * r)
			var i0 := Vector3(cos(a0) * (r - thick), y, sin(a0) * (r - thick))
			var i1 := Vector3(cos(a1) * (r - thick), y, sin(a1) * (r - thick))
			_quad(st, o0, o1, i1, i0, y == 0.0)
	# The spikes: four-sided, leaning a little out.
	for i in n:
		var a := TAU * (i + 0.5) / n
		var out := Vector3(cos(a), 0, sin(a))
		var along := Vector3(-sin(a), 0, cos(a))
		var base := out * (r - thick * 0.5) + Vector3(0, h, 0)
		var w := r * TAU / n * 0.32
		var tip := base + Vector3(0, spike, 0) + out * spike * 0.12
		var q := [base - along * w + out * thick, base + along * w + out * thick, base + along * w - out * thick, base - along * w - out * thick]
		for k in 4:
			st.add_vertex(q[k])
			st.add_vertex(q[(k + 1) % 4])
			st.add_vertex(tip)
	st.generate_normals()
	var root := Node3D.new()
	root.name = "Crown"
	var band := MeshInstance3D.new()
	band.mesh = st.commit()
	band.material_override = _material(c)
	root.add_child(band)
	# The gems: one at each spike's foot, glowing faintly.
	if c.has("gem"):
		var gm := StandardMaterial3D.new()
		gm.albedo_color = c.gem
		gm.emission_enabled = true
		gm.emission = c.gem
		gm.emission_energy_multiplier = 0.8
		gm.roughness = 0.15
		var sm := SphereMesh.new()
		sm.radius = h * 0.28
		sm.height = h * 0.56
		sm.radial_segments = 8
		sm.rings = 4
		for i in n:
			var a := TAU * (i + 0.5) / n
			var g := MeshInstance3D.new()
			g.mesh = sm
			g.material_override = gm
			g.position = Vector3(cos(a) * (r + 0.003), h * 0.5, sin(a) * (r + 0.003))
			root.add_child(g)
	return root


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, flip: bool) -> void:
	var v := [a, b, c, a, c, d] if flip else [a, c, b, a, d, c]
	for p in v:
		st.add_vertex(p)


static func _material(c: Dictionary) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if c.get("ice", false):
		m.albedo_color = Color(0.75, 0.92, 1.0, 0.8)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = Color(0.45, 0.75, 1.0)
		m.emission_energy_multiplier = 0.5
		m.roughness = 0.08
		m.metallic_specular = 0.9
	else:
		m.albedo_color = c.get("metal", Color(0.85, 0.65, 0.25))
		m.metallic = 0.9
		m.roughness = float(c.get("rough", 0.32))
	return m
