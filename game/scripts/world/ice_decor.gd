class_name IceDecor
extends CryptDecor
## The Frozen Halls (Dungeon, kind "frozen_halls"; design/dungeons.md): what is in the glacier.
## Blocks of clear ice standing out of the walls with something frozen in each, seen dimly
## through it (a bear, wolves, a boar, a longship's prow), a mammoth in a great block in the
## hall; clusters of glowing ice crystals; icicles hanging from the vault; patches of glassy ice
## on the floor that the hero slides on (slippery()); in every chamber the jarl's ice throne.
##
## The ice is a translucent material over the models (themselves tinted cold); the crystals,
## the throne and the patches are built here, the icicles a multimesh.

const C := "res://assets/creatures/%s.glb"
const FROZEN := ["bear", "snowwolf", "direwolf", "wolf", "boar", "prow"]   ## (prow: game/assets/props/frozen)

static var _ice_mat: StandardMaterial3D
static var _frost_mat: StandardMaterial3D
static var _crystal_mat: StandardMaterial3D
static var _patch_mat: StandardMaterial3D

var _ice := SurfaceTool.new()          ## the clear ice (blocks, throne)
var _crystals := SurfaceTool.new()
var _patches := SurfaceTool.new()
var _icicles: Array[Transform3D] = []
var patches: Array = []                ## [Vector2 centre, radius]: slippery


func build(p_dg: Dungeon, rng: RandomNumberGenerator) -> void:
	dg = p_dg
	_rng = rng
	for st in [_stone, _props, _ice, _crystals, _patches]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in dg.torches:
		if not t is OmniLight3D:
			_taken.append([Vector2(t.position.x, t.position.z), 0.55])
	var hub: Vector2 = dg.plan.caves[0].c
	_taken.append([hub + Vector2(0, -2.8), 1.8])        # where the hall's monsters stand (Dungeon)
	_mammoth(hub)
	for bi in dg.plan.bosses.size():
		_throne(dg.plan.bosses[bi])
	# Frozen blocks round the caves and along the corridors.
	for ci in dg.plan.caves.size():
		var c: Dictionary = dg.plan.caves[ci]
		var a0 := _rng.randf() * TAU
		var got := 0
		for k in 14:
			if got >= (2 if ci == 0 else 1):
				break
			var a := a0 + TAU * k / 14.0
			if _try_block(c.c, Vector2(cos(a), sin(a)), float(c.r) + 2.0):
				got += 1
	for ti in dg.plan.tunnels.size():
		var pts: Array = Dungeon._densify(dg.plan.tunnels[ti].pts)
		for sgn in [1.0, -1.0]:
			var at := _rng.randf_range(5.0, 8.0) if ti == 0 else _rng.randf_range(3.0, 6.0)
			while at < pts.size() - 2:
				var q: Vector2 = pts[int(at)]
				var ahead: Vector2 = pts[mini(int(at) + 1, pts.size() - 1)] - q
				if _try_block(q, Vector2(-ahead.y, ahead.x).normalized() * sgn, 5.0):
					at += _rng.randf_range(6.0, 9.0)
				else:
					at += 1.0
	_crystal_clusters()
	_ice_patches()
	_icicle_field()
	_finish()
	for pair in [[_ice, ice_material()], [_crystals, crystal_material()], [_patches, patch_material()]]:
		var st: SurfaceTool = pair[0]
		st.set_material(pair[1])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	if not _icicles.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _icicle_mesh()
		mm.instance_count = _icicles.size()
		for i in _icicles.size():
			mm.set_instance_transform(i, _icicles[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func stone_material() -> Material:
	return Dungeon._material("wall", "ice")


## Whether the floor point q (dungeon-local) is on a patch of glassy ice.
func slippery(q: Vector2) -> bool:
	for pt in patches:
		if q.distance_to(pt[0]) < float(pt[1]):
			return true
	return false


# --- frozen things ---------------------------------------------------------------------------

## The hall's mammoth in a great block of ice against the wall, clear of the ways out.
func _mammoth(hub: Vector2) -> void:
	var a0 := _rng.randf() * TAU
	for k in 12:
		var a := a0 + TAU * k / 12.0
		var dir := Vector2(cos(a), sin(a))
		var p = _wall_at(hub, dir, Dungeon.HUB_R + 2.0)
		if p == null:
			continue
		var g: Vector2 = dg._grad(p)
		var c: Vector2 = p - g * 1.4
		if _on_a_way(c, 3.4) or _blocked(c, 2.2):
			continue
		var yaw := atan2(-g.x, -g.y)            # +Z out of the wall
		var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, 0, c.y))
		var path := "res://assets/props/frozen/mammoth.glb"
		_frozen_model(path if ResourceLoader.exists(path) else C % "bear", xf, 4.2, PI * 0.5 + _rng.randf_range(-0.3, 0.3), 0.15)
		_block(xf, 2.6, 1.5, 3.6, 7)
		_collide_box(c, yaw, Vector3(5.0, 3.6, 2.8))
		_taken.append([c, 2.8])
		spots.append(["mammoth", Vector3(c.x, 0, c.y) + Vector3(-g.x, 0, -g.y) * 2.0, yaw])
		facades += 1
		return


## A block of ice against the wall met from c along dir, with something frozen in it. Never
## where it leaves the way past it narrow: BLOCK_CLEAR m at least from its face to the rock
## across, and no other block within BLOCK_APART m (two facing each other pinched a tunnel to
## under 2 m, and a Frost Jarl stuck there with the hero in sight).
const BLOCK_FACE := 1.15          ## m its face stands out of the wall
const BLOCK_CLEAR := 3.2
const BLOCK_APART := 4.6
var _blocks: Array[Vector2] = []


func _try_block(c: Vector2, dir: Vector2, reach: float) -> bool:
	var p = _wall_at(c, dir, reach)
	if p == null:
		return false
	var g: Vector2 = dg._grad(p)
	var t := Vector2(-g.y, g.x)
	for e in [-1.2, 1.2]:
		if absf(dg.sdf(p + t * e)) > 0.6:
			return false
	var front: Vector2 = p - g * 0.55
	if _blocked(front, 1.1):
		return false
	var face: Vector2 = p - g * BLOCK_FACE
	var across = _wall_at(face, -g, BLOCK_CLEAR + 0.3)
	if across != null and face.distance_to(across) < BLOCK_CLEAR:
		return false
	for b in _blocks:
		if front.distance_to(b) < BLOCK_APART:
			return false
	var yaw := atan2(-g.x, -g.y)
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(front.x, 0, front.y))
	var what: String = FROZEN[_rng.randi() % FROZEN.size()]
	var path: String = "res://assets/props/frozen/prow.glb" if what == "prow" else C % what
	if not ResourceLoader.exists(path):
		path = C % "wolf"
	var size := 2.0 if what == "prow" else (1.9 if what == "bear" else 1.5)
	# Turned along the wall, a little askew, its middle a little inside the wall's line.
	_frozen_model(path, xf * Transform3D(Basis(), Vector3(0, 0, -0.25)), size, PI * 0.5 + _rng.randf_range(-0.5, 0.5), _rng.randf_range(0.1, 0.4))
	var h := _rng.randf_range(1.7, 2.4)
	_block(xf * Transform3D(Basis(), Vector3(0, 0, -0.3)), 1.25, 0.85, h, 6)
	# Its collision the ice's own (from 0.6 m inside the wall to its face): it reached 0.35 m
	# past the ice, and the monsters walked into nothing in front of it.
	_collide_box(p - g * 0.25, yaw, Vector3(2.4, h, 1.7))
	_taken.append([front, 1.4])
	_blocks.append(front)
	spots.append(["block", Vector3(front.x, 0, front.y), yaw])
	facades += 1
	return true


## A model frozen into the ice: `size` m long, turned `turn` about up, lifted `lift` m, its
## surfaces tinted cold and frosted.
func _frozen_model(path: String, xf: Transform3D, size: float, turn: float, lift: float) -> void:
	var n: Node3D = load(path).instantiate()
	add_child(n)
	var box := Placement._aabb(n)
	var s := size / maxf(maxf(box.size.x, box.size.z), 0.001)
	var b := Basis(Vector3.UP, turn).scaled(Vector3.ONE * s)
	var c := box.get_center()
	n.transform = xf * Transform3D(b, Vector3(0, lift - box.position.y * s, 0) - b * Vector3(c.x, 0, c.z))
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = frost_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A rough block of ice: an irregular n-sided outline (half sizes hx along the wall, hz out of
## it) from the floor to h, its top a little uneven (two layers).
func _block(xf: Transform3D, hx: float, hz: float, h: float, n: int) -> void:
	var outline: Array[Vector2] = []
	for i in n:
		var a := TAU * (i + 0.5) / n
		var r := _rng.randf_range(0.88, 1.08)
		outline.append(Vector2(cos(a) * hx * r, sin(a) * hz * r))
	prism(_ice, xf, outline, -0.05, h * 0.82, Color.WHITE, Color.WHITE)
	var top: Array[Vector2] = []
	for p in outline:
		top.append(p * 0.8)
	prism(_ice, xf * Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2)), Vector3(_rng.randf_range(-0.15, 0.15), 0, 0)), top, h * 0.82 - 0.02, h, Color.WHITE, Color.WHITE)


# --- the jarl's throne ------------------------------------------------------------------------

## The jarl's throne of ice in his chamber, beside his chest, facing the way in: a dais, a seat,
## a tall back with crystal spikes.
func _throne(c: Dictionary) -> void:
	var dir: Vector2 = c.dir
	var side := Vector2(-dir.y, dir.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var chest: Vector2 = c.c + dir * (Dungeon.BOSS_R - 2.3)
	_taken.append([chest, 1.3])
	var tp: Vector2 = c.c + dir * 2.4 + side * 2.6
	var yaw := atan2(-dir.x, -dir.y)                 # +Z toward the way in
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(tp.x, 0, tp.y))
	box(_ice, xf, Vector3(0, 0.15, 0), Vector3(2.4, 0.3, 2.0), Color.WHITE)
	box(_ice, xf, Vector3(0, 0.55, 0.05), Vector3(1.3, 0.5, 1.0), Color.WHITE)           # the seat
	box(_ice, xf, Vector3(0, 1.6, -0.55), Vector3(1.5, 2.6, 0.35), Color.WHITE)           # the back
	for sx in [-1.0, 1.0]:
		box(_ice, xf, Vector3(sx * 0.72, 0.95, 0.0), Vector3(0.22, 0.35, 1.0), Color.WHITE)   # the arms
	for k in 5:
		var x := -0.6 + k * 0.3
		var h := 0.6 + 0.5 * (1.0 - absf(x) / 0.6) + _rng.randf_range(0.0, 0.2)
		_crystal(xf * Transform3D(Basis(Vector3.FORWARD, x * 0.5), Vector3(x, 2.8, -0.55)), 0.09, h)
	_collide_box(tp, yaw, Vector3(2.4, 2.9, 2.0))
	_taken.append([tp, 1.8])
	spots.append(["throne", Vector3(tp.x, 0, tp.y), yaw])
	spots.append(["chest", Vector3(c.c.x, 0, c.c.y), yaw])
	# A cold light over the throne.
	var l := OmniLight3D.new()
	l.light_color = Color(0.55, 0.8, 1.0)
	l.light_energy = 1.6
	l.omni_range = 7.0
	l.position = Vector3(tp.x, 3.4, tp.y)
	dg.add_child(l)


# --- crystals, patches, icicles ---------------------------------------------------------------

## Clusters of glowing crystals by the walls: three in the hall and each chamber, one now and
## then along the corridors; a cold light in a few.
func _crystal_clusters() -> void:
	var lit := 0
	for ci in dg.plan.caves.size():
		var c: Dictionary = dg.plan.caves[ci]
		for k in 3:
			var a := _rng.randf() * TAU
			var p: Vector2 = dg._near_wall(c.c, Vector2(cos(a), sin(a)), 0.5)
			if _blocked(p, 0.7):
				continue
			_cluster(p, k == 0)
			lit += 1 if k == 0 else 0
	for ti in range(1, dg.plan.tunnels.size()):
		var pts: Array = Dungeon._densify(dg.plan.tunnels[ti].pts)
		var at := _rng.randf_range(4.0, 7.0)
		while at < pts.size() - 3:
			var q: Vector2 = pts[int(at)]
			var ahead: Vector2 = (pts[mini(int(at) + 1, pts.size() - 1)] - q).normalized()
			var p: Vector2 = dg._near_wall(q, Vector2(-ahead.y, ahead.x) * (1.0 if _rng.randf() < 0.5 else -1.0), 0.4)
			if not _blocked(p, 0.7):
				_cluster(p, false)
			at += _rng.randf_range(7.0, 12.0)


func _cluster(p: Vector2, light: bool) -> void:
	var y: float = dg._floor_y(p, dg.sdf(p))
	for k in _rng.randi_range(4, 7):
		var o := Vector2(_rng.randf_range(-0.35, 0.35), _rng.randf_range(-0.35, 0.35))
		var tilt := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(0.0, 0.5))
		_crystal(Transform3D(tilt, Vector3(p.x + o.x, y - 0.05, p.y + o.y)), _rng.randf_range(0.06, 0.13), _rng.randf_range(0.4, 1.3))
	_taken.append([p, 0.6])
	spots.append(["crystal", Vector3(p.x, 0, p.y), 0.0])
	if light:
		var l := OmniLight3D.new()
		l.light_color = Color(0.45, 0.8, 1.0)
		l.light_energy = 1.4
		l.omni_range = 6.0
		l.position = Vector3(p.x, y + 0.9, p.y)
		dg.add_child(l)


## A crystal: a hexagonal prism r thick, h tall, pointed at the top.
func _crystal(xf: Transform3D, r: float, h: float) -> void:
	var ring: Array[Vector3] = []
	for i in 6:
		var a := TAU * i / 6.0
		ring.append(Vector3(cos(a) * r, 0, sin(a) * r))
	var tip := xf * Vector3(0, h, 0)
	for i in 6:
		var a := ring[i]
		var b := ring[(i + 1) % 6]
		var n := (xf.basis * ((a + b) * 0.5).normalized()).normalized()
		var a0 := xf * a
		var b0 := xf * b
		var a1 := xf * (a + Vector3(0, h * 0.75, 0))
		var b1 := xf * (b + Vector3(0, h * 0.75, 0))
		_tri(_crystals, a0, b0, b1, n, n, n, null)
		_tri(_crystals, a0, b1, a1, n, n, n, null)
		var nt := (n + (xf.basis * Vector3.UP).normalized()).normalized()
		_tri(_crystals, a1, b1, tip, nt, nt, nt, null)


## Glassy patches of ice on the floor: two in the hall, one or two along each corridor.
func _ice_patches() -> void:
	var spots_: Array = []
	var hub: Vector2 = dg.plan.caves[0].c
	for k in 2:
		var a := _rng.randf() * TAU
		spots_.append(hub + Vector2(cos(a), sin(a)) * _rng.randf_range(2.0, 4.0))
	for ti in range(1, dg.plan.tunnels.size()):
		var pts: Array = Dungeon._densify(dg.plan.tunnels[ti].pts)
		for k in _rng.randi_range(1, 2):
			spots_.append(pts[_rng.randi_range(3, maxi(3, pts.size() - 4))])
	for q: Vector2 in spots_:
		var r := _rng.randf_range(1.4, 2.2)
		patches.append([q, r])
		var y: float = dg._floor_y(q, dg.sdf(q)) + 0.035
		var n := 12
		var pts2: Array[Vector3] = []
		for i in n:
			var a := TAU * i / n
			var rr := r * _rng.randf_range(0.85, 1.1)
			var pq := q + Vector2(cos(a), sin(a)) * rr
			pts2.append(Vector3(pq.x, maxf(y, dg._floor_y(pq, dg.sdf(pq)) + 0.03), pq.y))
		var mid := Vector3(q.x, y, q.y)
		for i in n:
			_tri(_patches, mid, pts2[i], pts2[(i + 1) % n], Vector3.UP, Vector3.UP, Vector3.UP, null)


## Icicles under the vault: a grid over the open space, jittered, most cells with one.
func _icicle_field() -> void:
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for c in dg.plan.caves:
		lo = lo.min(c.c - Vector2.ONE * (float(c.r) + 3.0))
		hi = hi.max(c.c + Vector2.ONE * (float(c.r) + 3.0))
	for t in dg.plan.tunnels:
		for q: Vector2 in t.pts:
			lo = lo.min(q - Vector2.ONE * 4.0)
			hi = hi.max(q + Vector2.ONE * 4.0)
	var step := 1.3
	var x := lo.x
	while x < hi.x:
		var z := lo.y
		while z < hi.y:
			var q := Vector2(x + _rng.randf_range(-0.5, 0.5), z + _rng.randf_range(-0.5, 0.5))
			var d: float = dg.sdf(q)
			if d < -0.4 and _rng.randf() < 0.55:
				var y: float = dg._ceil_y(q, d)
				var l := _rng.randf_range(0.25, 0.9) * (1.0 if d < -1.5 else 0.6)
				_icicles.append(Transform3D(Basis().scaled(Vector3(1, l, 1)), Vector3(q.x, y + 0.05, q.y)))
			z += step
		x += step


## An icicle 1 m long hanging down from the origin.
static func _icicle_mesh() -> ArrayMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.07
	cm.bottom_radius = 0.0
	cm.height = 1.0
	cm.radial_segments = 5
	cm.rings = 1
	var am := ArrayMesh.new()
	var arrays := cm.get_mesh_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i].y -= 0.5
	arrays[Mesh.ARRAY_VERTEX] = v
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	am.surface_set_material(0, crystal_material())
	return am


## Whether p lies on the way from the hall into a tunnel (the first 7 m of each), within r.
func _on_a_way(p: Vector2, r: float) -> bool:
	for t in dg.plan.tunnels:
		var pts: Array = Dungeon._densify(t.pts)
		var ends := [pts.slice(0, 8), pts.slice(maxi(0, pts.size() - 8))] if t == dg.plan.tunnels[0] else [pts.slice(0, 8)]
		for part in ends:
			for q: Vector2 in part:
				if p.distance_to(q) < r:
					return true
	return false


# --- materials ------------------------------------------------------------------------------

static func ice_material() -> StandardMaterial3D:
	if _ice_mat == null:
		_ice_mat = StandardMaterial3D.new()
		_ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ice_mat.albedo_color = Color(0.62, 0.84, 1.0, 0.42)
		_ice_mat.roughness = 0.05
		_ice_mat.metallic_specular = 0.9
		_ice_mat.rim_enabled = true
		_ice_mat.rim = 0.6
		_ice_mat.rim_tint = 0.3
		_ice_mat.emission_enabled = true
		_ice_mat.emission = Color(0.04, 0.09, 0.16)
	return _ice_mat


static func frost_material() -> StandardMaterial3D:
	if _frost_mat == null:
		_frost_mat = StandardMaterial3D.new()
		_frost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_frost_mat.albedo_color = Color(0.55, 0.75, 1.0, 0.32)
		_frost_mat.roughness = 0.3
	return _frost_mat


static func crystal_material() -> StandardMaterial3D:
	if _crystal_mat == null:
		_crystal_mat = StandardMaterial3D.new()
		_crystal_mat.albedo_color = Color(0.6, 0.85, 1.0)
		_crystal_mat.roughness = 0.08
		_crystal_mat.metallic_specular = 0.9
		_crystal_mat.emission_enabled = true
		_crystal_mat.emission = Color(0.25, 0.6, 0.9)
		_crystal_mat.emission_energy_multiplier = 1.4
	return _crystal_mat


static func patch_material() -> StandardMaterial3D:
	if _patch_mat == null:
		_patch_mat = StandardMaterial3D.new()
		_patch_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_patch_mat.albedo_color = Color(0.75, 0.88, 0.98, 0.4)
		_patch_mat.rim_enabled = true
		_patch_mat.rim = 0.8
		_patch_mat.roughness = 0.03
		_patch_mat.metallic_specular = 1.0
	return _patch_mat
