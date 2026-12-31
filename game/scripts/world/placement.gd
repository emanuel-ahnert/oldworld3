class_name Placement
extends RefCounted
## Puts a generated model (about 1 unit, centered, Y up) into the world at a real size.


## Scales `n` so its largest horizontal side is `size` meters (or its height, when
## by_height), puts its bottom on the terrain at `pos` and turns it by `yaw`.


## The size (footprint, m) for model `path` meant to be about `size`: a town house has its own, real one.
static func door_fit(path: String, size: float) -> float:
	if TownHouse.is_one(path):
		return TownHouse.size_of(path)               # (built in real size)
	return size


static func put_on_ground(n: Node3D, terrain: Terrain, pos: Vector3, size: float, yaw: float, by_height := false, sink := 0.05) -> void:
	var aabb := _aabb(n)
	var ref := aabb.size.y if by_height else maxf(aabb.size.x, aabb.size.z)
	var s := size / maxf(ref, 0.001)
	n.scale = Vector3.ONE * s
	n.rotation.y = yaw
	var c := aabb.get_center()
	var off := Basis(Vector3.UP, yaw) * Vector3(-c.x * s, 0, -c.z * s)
	# Lowest terrain point under the footprint, so nothing floats on slopes.
	var r := maxf(aabb.size.x, aabb.size.z) * s * 0.5
	var g := terrain.height_at(pos.x, pos.z)
	for k in 8:
		var a := TAU * k / 8
		g = minf(g, terrain.height_at(pos.x + cos(a) * r, pos.z + sin(a) * r))
	# Zone-local: the parent (settlement, spawner) sits at the zone's origin.
	n.position = Vector3(pos.x + off.x, g - aabb.position.y * s - sink, pos.z + off.z)


## The same for something small and loose (a crate): laid along the slope instead of upright.
static func lay_on_ground(n: Node3D, terrain: Terrain, pos: Vector3, size: float, yaw: float) -> void:
	var aabb := _aabb(n)
	var s := size / maxf(maxf(aabb.size.x, aabb.size.z), 0.001)
	var r := size * 0.5
	var e := terrain.height_at(pos.x + r, pos.z)
	var w := terrain.height_at(pos.x - r, pos.z)
	var so := terrain.height_at(pos.x, pos.z + r)
	var no := terrain.height_at(pos.x, pos.z - r)
	var up := Vector3(w - e, 2.0 * r, no - so).normalized()
	var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw)
	var c := aabb.get_center()
	n.transform = Transform3D(b.scaled_local(Vector3.ONE * s), Vector3(pos.x, (e + w + so + no) * 0.25, pos.z) - up * 0.04 - b * Vector3(c.x, aabb.position.y, c.z) * s)


static func _aabb(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var b := m.transform * m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Box collision over a placed model's footprint (a bit smaller than its bounds).
static func add_box_collision(n: Node3D, shrink := 0.8, layer := 1) -> void:
	var aabb := _aabb(n)
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(aabb.size.x * shrink, aabb.size.y, aabb.size.z * shrink) * n.scale.x
	cs.shape = box
	body.add_child(cs)
	n.add_child(body)
	body.position = aabb.get_center()
	body.scale = Vector3.ONE / n.scale.x


## One solid for things standing close together (a camp's two crates): the hull round all of them. (With a box
## each, the hero walked into the narrow gap between and hung there, wedged.) `ns` have the same parent.
static func add_joint_collision(ns: Array[Node3D], shrink := 0.8) -> void:
	if ns.is_empty():
		return
	var pts := PackedVector3Array()
	for n in ns:
		var aabb := _aabb(n)
		var c := aabb.get_center()
		var half := aabb.size * 0.5 * Vector3(shrink, 1.0, shrink)
		for k in 8:
			pts.append(n.transform * (c + half * Vector3(1 if k & 1 else -1, 1 if k & 2 else -1, 1 if k & 4 else -1)))
	var mid := Vector3.ZERO
	for q in pts:
		mid += q / pts.size()
	for i in pts.size():
		pts[i] -= mid
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	cs.shape = hull
	body.add_child(cs)
	body.position = mid
	ns[0].get_parent().add_child(body)


## Collision the shape of the model itself (its convex hull): for the pyramids, whose sloping
## sides a box inside the footprint left open at the foot (the hero walked in and saw inside).
## (Built on the zone builder's thread, outside the scene tree: no global transforms there, the
## shapes all landed at the model's origin. Each mesh's place relative to `n` from the local
## transforms of the nodes between.)
static func add_hull_collision(n: Node3D) -> void:
	var body := StaticBody3D.new()
	n.add_child(body)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_convex_shape(true, false)
		body.add_child(cs)
		var rel := Transform3D.IDENTITY
		var p: Node = mi
		while p != null and p != n:
			if p is Node3D:
				rel = (p as Node3D).transform * rel
			p = p.get_parent()
		cs.transform = rel                 # (the body sits at `n`'s origin, unturned)


static var _weathered := {}
static var _grime_shader: Shader


## Generated buildings and props look new and polished: their materials come with metallic
## 1.0 and a metal map (a sheen like painted metal) and clean, even colours. Made matte, with a
## weathering pass over them (shaders/grime.gdshader: dirt splashed up from the ground, rain
## streaks, mottled plaster), `strength` 0..1. Once per model (its materials are shared).
static func weather(n: Node, path: String, strength: float) -> void:
	var key := "%s@%.2f" % [path, strength]
	if _weathered.has(path):
		return
	_weathered[path] = true
	if _grime_shader == null:
		_grime_shader = load("res://shaders/grime.gdshader")
	var grime := ShaderMaterial.new()
	grime.shader = _grime_shader
	grime.set_shader_parameter("strength", strength)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if mat == null:
				continue
			mat.metallic = 0.0
			mat.metallic_texture = null
			mat.metallic_specular = 0.3
			mat.roughness = 0.95
			if strength > 0.0:
				mat.next_pass = grime


## A foundation under a generated house whose walls stop short of its lowest point (a step,
## a sloping base: put_on_ground sets that point on the ground and the walls floated above it,
## the grassland's red-roofed houses most of all): a plinth of the house's own colour, its
## footprint the hull of the walls' foot (drawn in a little), from that foot down into the
## ground. Worked out once per model (any thread: the zones are built off the main one).
static func add_footing(n: Node3D, path: String) -> void:
	_footing_lock.lock()
	if not _footings.has(path):
		_footings[path] = _make_footing(n)
	var f: Dictionary = _footings[path]
	_footing_lock.unlock()
	if f.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = f.mesh
	mi.name = "Footing"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	# (a unit prism, its top at 0: from the foot down to 3 m below the model's lowest point,
	# whatever its scale)
	mi.position.y = f.top
	mi.scale = Vector3(1, f.top - f.lo + 3.0 / maxf(n.scale.y, 0.001), 1)


static var _footings := {}
static var _footing_lock := Mutex.new()
## How far up (of the model's height) the foot is looked for; a base lower than 1% needs none.
const FOOT_MAX := 0.14
const FOOT_MIN := 0.012


static func _make_footing(n: Node3D) -> Dictionary:
	# Every vertex in the model's frame, with its surface's texture and UV.
	var pts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var texs: Array = []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var xf := m.transform
		var p := m.get_parent()
		while p != null and p != n:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		for s in m.mesh.get_surface_count():
			var arr := m.mesh.surface_get_arrays(s)
			var mat := m.mesh.surface_get_material(s) as BaseMaterial3D
			var tex: Texture2D = mat.albedo_texture if mat else null
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var us = arr[Mesh.ARRAY_TEX_UV]
			for i in vs.size():
				pts.append(xf * vs[i])
				uvs.append(us[i] if us != null and i < (us as PackedVector2Array).size() else Vector2(-1, -1))
				texs.append(tex)
	if pts.size() < 16:
		return {}
	var lo := INF
	var hi := -INF
	for v in pts:
		lo = minf(lo, v.y)
		hi = maxf(hi, v.y)
	var h := hi - lo
	# The foot: the lowest level whose vertices already span most of the footprint.
	var full := _hull_area(_below(pts, lo + FOOT_MAX * h))
	var foot := FOOT_MAX
	var fr := 0.005
	while fr < FOOT_MAX:
		if _hull_area(_below(pts, lo + fr * h)) >= 0.88 * full:
			foot = fr
			break
		fr += 0.005
	if foot < FOOT_MIN:
		return {}
	var top := lo + foot * h
	var hull := _below(pts, top)
	hull = Geometry2D.convex_hull(hull)
	if hull.size() < 4:
		return {}
	var c := Vector2.ZERO
	for i in hull.size() - 1:
		c += hull[i]
	c /= hull.size() - 1
	for i in hull.size():
		hull[i] = c + (hull[i] - c) * 0.96       # (inside the walls' foot)
	# Its colour: the model's own texture at the foot.
	var col := _foot_colour(pts, uvs, texs, top, lo)
	# A unit prism (top 0, bottom -1), stretched down into the ground by the instance.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in hull.size() - 1:
		var a := hull[i]
		var b := hull[i + 1]
		var nrm := Vector3(b.y - a.y, 0, -(b.x - a.x)).normalized()
		if nrm.dot(Vector3(a.x - c.x, 0, a.y - c.y)) < 0:
			nrm = -nrm
		var q := [Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, -1, b.y), Vector3(a.x, -1, a.y)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nrm)
			st.add_vertex(q[k])
	var mesh := st.commit()
	# Wound either way: both sides drawn. The stone in world space (the prism is stretched).
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.albedo_texture = load("res://assets/terrain/rock.png")
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.4
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	return {"mesh": mesh, "top": top + 0.004 * h, "lo": lo}


static func _below(pts: PackedVector3Array, y: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in pts:
		if v.y < y:
			out.append(Vector2(v.x, v.z))
	return out


static func _hull_area(p: PackedVector2Array) -> float:
	if p.size() < 3:
		return 0.0
	var hull := Geometry2D.convex_hull(p)
	var a := 0.0
	for i in hull.size() - 1:
		a += hull[i].cross(hull[i + 1])
	return absf(a) * 0.5


static func _foot_colour(pts: PackedVector3Array, uvs: PackedVector2Array, texs: Array, top: float, lo: float) -> Color:
	var imgs := {}
	var sum := Vector3.ZERO
	var count := 0
	var band := maxf(top - lo, 0.001)
	for i in range(0, pts.size(), maxi(1, pts.size() / 20000)):
		var v := pts[i]
		if v.y > top + band or texs[i] == null or uvs[i].x < 0:
			continue
		var tex: Texture2D = texs[i]
		if not imgs.has(tex):
			var img := tex.get_image()
			if img and img.is_compressed():
				img.decompress()
			imgs[tex] = img
		var img: Image = imgs[tex]
		if img == null:
			continue
		var u := uvs[i]
		var px := img.get_pixel(clampi(int(fposmod(u.x, 1.0) * img.get_width()), 0, img.get_width() - 1),
			clampi(int(fposmod(u.y, 1.0) * img.get_height()), 0, img.get_height() - 1))
		sum += Vector3(px.r, px.g, px.b)
		count += 1
	if count == 0:
		return Color(0.45, 0.42, 0.38)
	sum /= count
	# (rock.png is mid grey: brightened so the product keeps the house's own shade)
	return Color(minf(sum.x * 1.6, 1.0), minf(sum.y * 1.6, 1.0), minf(sum.z * 1.6, 1.0)).darkened(0.15)
