class_name Placement
extends RefCounted
## Puts a generated model (about 1 unit, centered, Y up) into the world at a real size.


## Scales `n` so its largest horizontal side is `size` meters (or its height, when
## by_height), puts its bottom on the terrain at `pos` and turns it by `yaw`.
## Houses are sized by their footprint, so their doors came out at whatever size the model had
## (one stone house the hero barely fit through). DOOR: each model's front door height as a share
## of its footprint's longest side (measured on front views); door_fit scales a house so its door
## stands about DOOR_HEIGHT m, within DOOR_FIT. Models without a door to go by (open huts, the
## temple's columns) keep their size.
const DOOR_HEIGHT := 2.3
const DOOR_FIT := Vector2(0.65, 1.6)
const DOOR := {
	"adobe": 0.25, "apothecary": 0.5, "darkhouse": 0.18, "gableshouse": 0.24, "plaguecottage": 0.27, "plaguetimber": 0.2, "awninghouse": 0.19, "bonehouse": 0.25, "chapel": 0.42, "cottage": 0.3, "crooked": 0.22,
	"crypt": 0.52, "domehouse": 0.33, "egypthouse": 0.47, "egyptstone": 0.5, "farmtower": 0.19, "gothichouse": 0.19,
	"granary": 0.21, "house1": 0.23, "house2": 0.24, "inn": 0.18, "logcabin": 0.22, "longhouse": 0.24, "manor": 0.22,
	"mudhouse": 0.46, "necrotower": 0.42, "plaguechapel": 0.28, "plaguehouse": 0.26, "reedhut": 0.24, "roundhut": 0.36,
	"ruinhouse": 0.27, "sandhouse": 0.3, "sandinn": 0.21, "smithy": 0.15, "stonefarm": 0.17, "stonehut": 0.24,
	"towerhouse": 0.27, "townhouse": 0.16, "vikinghouse": 0.22, "villa": 0.22, "whitehouse": 0.28,
}


## The size (footprint, m) to give house `path` meant to be about `size`: its door a person's.
static func door_fit(path: String, size: float) -> float:
	var f := float(DOOR.get(path.get_file().get_basename(), 0.0))
	if f <= 0.0:
		return size
	return size * clampf(DOOR_HEIGHT / (f * size), DOOR_FIT.x, DOOR_FIT.y)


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


## Planks inside a generated house: its mesh has no floor and here and there an opening left
## open (a doorway with no door, a missing window, a torn bit of wall), through which the eye
## went into the empty house and saw only the grass. A wooden panel just behind each such
## opening (a door, a shutter, a boarded-up hole) and a plank floor inside the walls, from
## assets/buildings/planks.json (tools/pipeline/house_holes.py: where the grass shows, seen as
## the game's camera sees it). In the model's frame, so its scale and turn apply.
static func add_planks(n: Node3D, path: String) -> void:
	_footing_lock.lock()
	if not _planks.has(path):
		_planks[path] = _make_planks(path.get_file())
	var m: Mesh = _planks[path]
	_footing_lock.unlock()
	if m == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.name = "Planks"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)


static var _planks := {}
static var _plank_data = null
static var _plank_mat: StandardMaterial3D
const PLANK_TILE := 2.0             ## m of wall or floor one tile of the plank texture covers
const PLANK_HOUSE := 9.0            ## m: a house's breadth in the game (Settlement: 8.5–10)
const PLANK_THICK := 0.006          ## of the model's size: the panels' thickness


static func _make_planks(file: String) -> Mesh:
	if _plank_data == null:
		_plank_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/buildings/planks.json"))
		if _plank_data == null:
			_plank_data = {}
	var d: Dictionary = _plank_data.get(file, {})
	if d.is_empty() or (d.get("panels", []).is_empty() and not d.has("floor")):
		return null
	if _plank_mat == null:
		_plank_mat = StandardMaterial3D.new()
		_plank_mat.albedo_texture = load("res://assets/wood/planks.png")
		_plank_mat.albedo_color = Color(0.72, 0.58, 0.44)      # (the grey boards a warmer, older brown)
		_plank_mat.roughness = 0.95
		_plank_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var size := float(d.get("size", 1.0))
	var uv := PLANK_HOUSE / size / PLANK_TILE            # model units to texture tiles
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Dictionary in d.get("panels", []):
		var c := Vector3(p.c[0], p.c[1], p.c[2])
		var nrm := Vector3(p.n[0], 0, p.n[2]).normalized()
		var side := Vector3.UP.cross(nrm)
		var hw := float(p.w) / 2.0
		var hh := float(p.h) / 2.0
		var t := PLANK_THICK * size / 2.0
		# A thin box: its faces out and in, and the four edges (the boards upright, like a door).
		for f in [[nrm, side, Vector3.UP, hw, hh, t], [-nrm, -side, Vector3.UP, hw, hh, t],
				[side, -nrm, Vector3.UP, t, hh, hw], [-side, nrm, Vector3.UP, t, hh, hw],
				[Vector3.UP, side, nrm, hw, t, hh], [Vector3.DOWN, side, -nrm, hw, t, hh]]:
			var fn: Vector3 = f[0]
			var a: Vector3 = f[1] * float(f[3])
			var b: Vector3 = f[2] * float(f[4])
			var o: Vector3 = c + fn * float(f[5])
			_quad(st, fn, [o - a - b, o + a - b, o + a + b, o - a + b], uv, true)
	if d.has("floor"):
		var fl: Dictionary = d.floor
		var y := float(fl.y)
		var ring: Array = fl.xz
		var mid := Vector3.ZERO
		for q in ring:
			mid += Vector3(q[0], y, q[1])
		mid /= ring.size()
		for i in ring.size():
			var a := Vector3(ring[i][0], y, ring[i][1])
			var b := Vector3(ring[(i + 1) % ring.size()][0], y, ring[(i + 1) % ring.size()][1])
			for v in [mid, a, b]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v.x, v.z) * uv)
				st.add_vertex(v)
	st.set_material(_plank_mat)
	return st.commit()


static func _quad(st: SurfaceTool, nrm: Vector3, v: Array, uv: float, upright: bool) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		var p: Vector3 = v[i]
		st.set_normal(nrm)
		# (the texture's boards run across it: turned, they stand upright)
		var u := Vector2(p.y, p.x + p.z) if upright else Vector2(p.x + p.z, p.y)
		st.set_uv(u * uv)
		st.add_vertex(p)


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
