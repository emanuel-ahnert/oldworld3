class_name DungeonEntrance
extends Node3D
## A dungeon's entrance in its zone (design/dungeons.md): for the Goblin Lair a pile of big
## boulders with a black opening between them, under a flat stone, and a tall torch stuck into
## the ground on each side. Walking into the opening (outside of combat) takes the hero inside
## (Dungeon.enter). Faces +Z (the settlement); built with the settlement, zone-local.

const ENTER_DIST := 1.7          ## m from the opening's middle
const PYRAMID_HALF := 19.0       ## m from the great pyramid's middle to the foot of its face (Settlement: 38 m)
const PYRAMID_FRONT := 24.0      ## m in front of the pyramid's middle where the hero comes out
const PALACE_FRONT := 7.0        ## m in front of the Sunken Palace's arch
const MAZE_FRONT := 7.5          ## m in front of the Labyrinth's porch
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
	if Dungeon.in_graveyard(String(zone.dungeons[index].kind)):
		# The mausoleum (the Necropolis's tomb-gate) in its big graveyard (Graveyard.build_big,
		# built by the settlement): the way in is its door.
		var gk := String(zone.dungeons[index].kind)
		var basis0 := Basis(Vector3.UP, yaw)
		var dz := Graveyard.door_z(gk)
		var dw := center + basis0 * Vector3(0, 0, dz)
		mouth = Vector3(0, terrain.height_at(dw.x, dw.z) - center.y + Graveyard.door_lift(gk), dz)
		# Tall torches with the crypt's green fire left and right of the steps (the
		# Necropolis's palace: of the foot of its broad steps).
		var kd: Dictionary = Dungeon.KINDS[gk]
		var palace := Graveyard.door_lift(gk) > 0.0
		var tx := Graveyard.STEPS_W * 0.5 + 1.3 if palace else Graveyard.TORCH_X
		var tz := Graveyard.NECRO_OUT_Z - 2.2 if palace else Graveyard.DOOR_Z + 0.3
		for x in [-tx, tx]:
			var lp := Vector3(x, 0, tz)
			var w := center + basis0 * lp
			var t := torch_post(2.6, kd.flame, kd.light)
			t.position = lp + Vector3(0, terrain.height_at(w.x, w.z) - center.y - 0.25, 0)
			add_child(t)
		return
	if String(zone.dungeons[index].kind) == "pyramid":
		_pyramid_gate(terrain, center, yaw)
		return
	if String(zone.dungeons[index].kind) == "sunken_palace":
		_palace_gate(terrain, center, yaw)
		return
	if String(zone.dungeons[index].kind) == "labyrinth":
		_maze_gate(terrain, center, seed)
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
	var frozen := String(zone.dungeons[index].kind) == "frozen_halls"
	if frozen:
		_frost(terrain, center, basis, rng)
	# Tall torches stuck into the ground left and right of it (the Frozen Halls': cold blue fire).
	var fk: Dictionary = Dungeon.KINDS.frozen_halls
	for x in [-2.05, 2.05]:
		var t := torch_post(2.3, fk.flame, fk.light) if frozen else torch_post(2.3)
		t.position = Vector3(x, g0 - 0.25, 1.5)
		t.rotation.z = -signf(x) * 0.05
		add_child(t)


## The pyramid tomb's way in (the great pyramid itself is the Settlement's): a gateway of
## sandstone blocks built out from the foot of its face, two heavy jambs under a lintel with a
## cornice and the winged sun in gold, a dark passage going in; a torch on each side and a
## jackal shrine beyond it.
func _pyramid_gate(terrain: Terrain, center: Vector3, yaw: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var fw := center + basis * Vector3(0, 0, PYRAMID_HALF + 0.5)
	var g := terrain.height_at(fw.x, fw.z) - center.y
	var z0 := PYRAMID_HALF - 4.5          # the back, deep in the pyramid
	var z1 := PYRAMID_HALF + 1.0          # the front
	mouth = Vector3(0, g, PYRAMID_HALF - 2.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var i := Transform3D(Basis(), Vector3(0, g, 0))
	var zc := (z0 + z1) * 0.5
	var zd := z1 - z0
	var boxes := [
		[Vector3(-2.4, 2.1, zc), Vector3(1.4, 4.8, zd)], [Vector3(2.4, 2.1, zc), Vector3(1.4, 4.8, zd)],   # jambs (into the ground)
		[Vector3(0, 4.95, zc + 0.1), Vector3(6.2, 0.9, zd + 0.2)],                                       # lintel
		[Vector3(0, 5.55, zc + 0.25), Vector3(6.7, 0.3, zd + 0.5)],                                      # cornice
		[Vector3(0, -0.2, zc + 0.5), Vector3(3.4, 0.44, zd + 1.0)],                                      # threshold
	]
	for b in boxes:
		CryptDecor.box(st, i, b[0], b[1])
	st.set_material(Dungeon._material("wall", "tomb_out"))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	add_child(mi)
	# The passage's darkness, a little way in.
	var dark := MeshInstance3D.new()
	var dq := QuadMesh.new()
	dq.size = Vector2(3.4, 4.5)
	dark.mesh = dq
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.01, 0.008, 0.006)
	dm.disable_fog = true
	dark.material_override = dm
	dark.position = Vector3(0, g + 2.25, z0 + 1.6)
	add_child(dark)
	# The winged sun on the lintel, gold and lapis.
	var ps := SurfaceTool.new()
	ps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sx := Transform3D(Basis(), Vector3(0, g + 4.95, z1 + 0.21))
	CryptDecor.ellipsoid(ps, sx, Vector3.ZERO, Vector3(0.3, 0.3, 0.06), TombDecor.GOLD, 5, 12)
	for s in [-1.0, 1.0]:
		for k in 3:
			var l := 2.2 * (1.0 - k * 0.2)
			CryptDecor.box(ps, sx, Vector3(s * (0.33 + l * 0.5), 0.16 - k * 0.13, 0.0), Vector3(l, 0.1, 0.05), TombDecor.GOLD if k != 1 else TombDecor.LAPIS)
	ps.set_material(CryptDecor.prop_material())
	var pm := MeshInstance3D.new()
	pm.mesh = ps.commit()
	add_child(pm)
	var body := StaticBody3D.new()
	for b in boxes.slice(0, 2):
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[1]
		cs.shape = bs
		cs.position = b[0] + Vector3(0, g, 0)
		body.add_child(cs)
	add_child(body)
	for x in [-3.9, 3.9]:
		var lp := Vector3(x, 0, z1 + 0.9)
		var w := center + basis * lp
		var t := torch_post(2.4)
		t.position = lp + Vector3(0, terrain.height_at(w.x, w.z) - center.y - 0.25, 0)
		add_child(t)
	const JACKAL := "res://assets/props/tomb/jackal_statue.glb"
	if ResourceLoader.exists(JACKAL):
		for x in [-6.4, 6.4]:
			var lp := Vector3(x, 0, z1 + 1.2)
			var w := center + basis * lp
			var n: Node3D = load(JACKAL).instantiate()
			add_child(n)
			var box := Placement._aabb(n)
			var s := 3.2 / maxf(maxf(box.size.x, box.size.z), 0.001)
			n.scale = Vector3.ONE * s
			n.rotation.y = -TombDecor.JACKAL_FRONT          # facing out, toward the settlement
			var c := Basis(Vector3.UP, n.rotation.y) * box.get_center()
			n.position = lp + Vector3(-c.x * s, terrain.height_at(w.x, w.z) - center.y - box.position.y * s - 0.05, -c.z * s)
			Placement.add_box_collision(n)


## The Frozen Halls' mouth: the boulders rimed with frost, clusters of ice crystals between them.
func _frost(terrain: Terrain, center: Vector3, basis: Basis, rng: RandomNumberGenerator) -> void:
	for n in get_children():
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			mi.material_overlay = IceDecor.frost_material()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spot in [Vector3(-3.0, 0, 1.0), Vector3(3.2, 0, 0.9), Vector3(-5.2, 0, -1.0), Vector3(5.0, 0, -1.6), Vector3(1.0, 0, -6.2)]:
		var w: Vector3 = center + basis * spot
		var y := terrain.height_at(w.x, w.z) - center.y
		for k in rng.randi_range(5, 8):
			var o := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
			var tilt := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.0, 0.55))
			_crystal(st, Transform3D(tilt, spot + o + Vector3(0, y - 0.1, 0)), rng.randf_range(0.08, 0.18), rng.randf_range(0.6, 1.8))
	st.set_material(IceDecor.crystal_material())
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	add_child(mi)


static func _crystal(st: SurfaceTool, xf: Transform3D, r: float, h: float) -> void:
	var tip := xf * Vector3(0, h, 0)
	for i in 6:
		var a := Vector3(cos(TAU * i / 6.0) * r, 0, sin(TAU * i / 6.0) * r)
		var b := Vector3(cos(TAU * (i + 1) / 6.0) * r, 0, sin(TAU * (i + 1) / 6.0) * r)
		var n := (xf.basis * ((a + b) * 0.5).normalized()).normalized()
		var a1 := a + Vector3(0, h * 0.75, 0)
		var b1 := b + Vector3(0, h * 0.75, 0)
		CryptDecor._tri(st, xf * a, xf * b, xf * b1, n, n, n, null)
		CryptDecor._tri(st, xf * a, xf * b1, xf * a1, n, n, n, null)
		CryptDecor._tri(st, xf * a1, xf * b1, tip, n, n, n, null)


## The Sunken Palace's way in: a gatehouse standing out of the dunes, a horseshoe arch in its
## front going dark inside; walls and a flat roof all round under a band of blue tiles and stepped
## merlons; a green-glazed onion dome on a drum over it with a golden finial; sand drifted high
## against its sides and back (a heightfield over the terrain, in the terrain's own material, so
## it runs into the ground without a seam, and solid: one walks up it); a torch either side.
func _palace_gate(terrain: Terrain, center: Vector3, yaw: float) -> void:
	var g := terrain.height_at(center.x, center.z) - center.y
	var stone := SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var props := SurfaceTool.new()
	props.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xf := Transform3D(Basis(), Vector3(0, g - 0.4, -0.6))
	var r := 1.55
	var top := g + 5.2
	var back := -8.8                 # the back wall's middle (the building: z 0 .. -9.2)
	var mid := -5.2
	PalaceDecor.arch(stone, props, xf, 6.0, r, 2.4, 5.6, 1.2)
	# The sides, the back and the roof (deep into the ground: the dunes run up against them).
	var o := Transform3D()
	for s in [-1.0, 1.0]:
		CryptDecor.box(stone, o, Vector3(s * 5.6, top - 3.3, mid), Vector3(0.8, 6.6, 8.0))
	CryptDecor.box(stone, o, Vector3(0, top - 3.3, back), Vector3(12.0, 6.6, 0.8))
	CryptDecor.box(stone, o, Vector3(0, top - 0.2, mid), Vector3(11.2, 0.4, 8.0))
	# A band of blue tiles all round the top, stepped merlons over it. (It stands 8 cm over the walls: flush
	# with them the two flickered through each other.)
	var blue := Color(0.12, 0.3, 0.55)
	var lime := Color(0.8, 0.72, 0.56)
	CryptDecor.box(props, o, Vector3(0, top - 0.11, -0.6), Vector3(12.12, 0.38, 1.32), blue)
	CryptDecor.box(props, o, Vector3(0, top - 0.11, back), Vector3(12.12, 0.38, 0.92), blue)
	for s in [-1.0, 1.0]:
		CryptDecor.box(props, o, Vector3(s * 5.6, top - 0.115, mid), Vector3(0.92, 0.37, 7.9), blue)
	var merlon := func(c: Vector3, along_x: bool) -> void:
		var big := Vector3(0.7, 0.5, 1.0) if along_x else Vector3(0.7, 0.5, 0.7)
		var cap := Vector3(0.36, 0.2, 0.8) if along_x else Vector3(0.36, 0.2, 0.36)
		CryptDecor.box(props, o, c + Vector3(0, 0.25, 0), big, lime)
		CryptDecor.box(props, o, c + Vector3(0, 0.6, 0), cap, lime)
	for k in 9:
		merlon.call(Vector3(-5.6 + k * 1.4, top, -0.6), true)
		merlon.call(Vector3(-5.6 + k * 1.4, top, back), false)
	for s in [-1.0, 1.0]:
		for k in 5:
			merlon.call(Vector3(s * 5.6, top, -2.0 - k * 1.4), false)
	# The dome: a drum, then an onion of green glaze in gores, smooth.
	var dc := Vector3(0, top, mid)
	_lathe(props, dc, [[0.0, 3.3], [1.1, 3.3]], 48, func(_i: int, _j: int) -> Color: return Color(0.86, 0.79, 0.64))
	_lathe(props, dc + Vector3(0, 0.85, 0), [[0.0, 3.4], [0.35, 3.4]], 48, func(_i: int, _j: int) -> Color: return blue)
	var onion := [[0.0, 3.1], [0.7, 3.55], [1.7, 3.85], [2.8, 3.6], [3.9, 2.7], [4.8, 1.55], [5.5, 0.6], [5.9, 0.12], [6.0, 0.0]]
	_lathe(props, dc + Vector3(0, 1.1, 0), _smooth_profile(onion, 5), 48, func(_i: int, j: int) -> Color:
		return Color(0.16, 0.48, 0.44) if (j / 2) % 2 == 0 else Color(0.2, 0.56, 0.5))
	CryptDecor.ellipsoid(props, o, dc + Vector3(0, 7.25, 0), Vector3(0.24, 0.36, 0.24), Color(0.85, 0.65, 0.2), 8, 12)
	CryptDecor.box(props, o, dc + Vector3(0, 7.9, 0), Vector3(0.06, 1.0, 0.06), Color(0.85, 0.65, 0.2))
	stone.set_material(Dungeon._material("wall", "palace_out"))
	props.set_material(CryptDecor.prop_material())
	for st in [stone, props]:
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		add_child(mi)
	_palace_dunes(terrain, center, yaw)
	var dark := MeshInstance3D.new()
	var dq := QuadMesh.new()
	dq.size = Vector2(2 * r + 0.2, 4.2)
	dark.mesh = dq
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.01, 0.008, 0.006)
	dm.disable_fog = true
	dark.material_override = dm
	dark.position = Vector3(0, g + 1.6, -1.1)
	add_child(dark)
	var body := StaticBody3D.new()
	var solid := func(c: Vector3, size: Vector3) -> void:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = c
		body.add_child(cs)
	var x0 := r * cos(deg_to_rad(25.0))
	for s in [-1.0, 1.0]:
		solid.call(Vector3(s * (6.0 + x0) * 0.5, g + 2.6, -0.6), Vector3(6.0 - x0, 6.0, 1.2))
		solid.call(Vector3(s * 5.6, top - 3.3, mid), Vector3(0.8, 6.6, 8.0))
	solid.call(Vector3(0, top - 3.3, back), Vector3(12.0, 6.6, 0.8))
	solid.call(Vector3(0, g + 2.0, -1.7), Vector3(2 * r + 0.4, 4.0, 0.4))      # behind the dark: no walking into the building
	add_child(body)
	mouth = Vector3(0, g, -0.4)
	for x in [-2.7, 2.7]:
		var t := torch_post(2.2)
		t.position = Vector3(x, g - 0.25, 1.1)
		add_child(t)


## A surface of revolution round c: `prof` [height, radius] from the bottom up, n around; smooth
## normals (from the profile's slope); col(ring, segment) the colour of each quad.
static func _lathe(st: SurfaceTool, c: Vector3, prof: Array, n: int, col: Callable) -> void:
	var m := prof.size()
	var nrm := []                     # per profile point: (radial, up)
	for i in m:
		var a: Array = prof[maxi(i - 1, 0)]
		var b: Array = prof[mini(i + 1, m - 1)]
		var t := Vector2(float(b[1]) - float(a[1]), float(b[0]) - float(a[0]))
		nrm.append(Vector2(t.y, -t.x).normalized())
	for i in m - 1:
		for j in n:
			var q := []
			var qn := []
			for k in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var ang := TAU * float(k[1]) / n
				var d := Vector3(cos(ang), 0, sin(ang))
				var pr: Array = prof[int(k[0])]
				q.append(c + d * float(pr[1]) + Vector3(0, float(pr[0]), 0))
				var nn: Vector2 = nrm[int(k[0])]
				qn.append((d * nn.x + Vector3(0, nn.y, 0)).normalized())
			var cc: Color = col.call(i, j)
			if q[2].distance_to(q[3]) > 1e-4:
				CryptDecor._tri(st, q[0], q[1], q[2], qn[0], qn[1], qn[2], cc)
			CryptDecor._tri(st, q[0], q[2], q[3], qn[0], qn[2], qn[3], cc)


## A profile ([height, radius] points) made smooth: `sub` points per segment along a Catmull-Rom
## curve through them.
static func _smooth_profile(p: Array, sub: int) -> Array:
	var out := []
	var v := []
	for e in p:
		v.append(Vector2(float(e[0]), float(e[1])))
	for i in v.size() - 1:
		var p0: Vector2 = v[maxi(i - 1, 0)]
		var p1: Vector2 = v[i]
		var p2: Vector2 = v[i + 1]
		var p3: Vector2 = v[mini(i + 2, v.size() - 1)]
		for k in sub:
			var t := float(k) / sub
			var q := p1.cubic_interpolate(p2, p0, p3, t)
			out.append([q.x, maxf(q.y, 0.0)])
	out.append([v[-1].x, v[-1].y])
	return out


## The dunes drifted against the gatehouse: bell-shaped rises (local x, z, radius x, radius z,
## height) over the terrain, built as one heightfield 0.5 m apart where they stand out of it;
## the terrain's material (vertex colour black: plain sand), so the texture runs on across.
const PALACE_DUNES := [[0.0, -11.0, 13.0, 9.0, 3.5], [-9.0, -5.5, 7.0, 8.0, 3.0], [9.0, -5.5, 7.0, 8.0, 3.0],
	[-6.6, 0.4, 3.6, 3.6, 1.4], [6.6, 0.2, 3.6, 3.6, 1.3]]


func _palace_dunes(terrain: Terrain, center: Vector3, yaw: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var rise := func(x: float, z: float) -> float:
		var h := 0.0
		for d in PALACE_DUNES:
			var u := Vector2((x - d[0]) / d[2], (z - d[1]) / d[3]).length()
			h += float(d[4]) * PalaceDecor.bell(u)
		return h * (1.0 + 0.06 * sin(x * 0.55 + 1.3) * cos(z * 0.47))
	var height := func(x: float, z: float) -> float:
		var w := center + basis * Vector3(x, 0, z)
		return terrain.height_at(w.x, w.z) - center.y + float(rise.call(x, z)) - 0.06
	var step := 0.5
	var nx := 70
	var nz := 54
	var x0 := -17.5
	var z0 := -21.5
	var pts := []
	var nrm := []
	var on := []
	for i in nx + 1:
		for j in nz + 1:
			var x := x0 + i * step
			var z := z0 + j * step
			pts.append(Vector3(x, height.call(x, z), z))
			var e := 0.3
			var dx: float = height.call(x + e, z) - height.call(x - e, z)
			var dz: float = height.call(x, z + e) - height.call(x, z - e)
			nrm.append(Vector3(-dx, 2.0 * e, -dz).normalized())
			on.append(float(rise.call(x, z)) > 0.1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var black := Color(0, 0, 0, 0.5)          # (alpha: even ground, Terrain._lush)
	for i in nx:
		for j in nz:
			var a := i * (nz + 1) + j
			var b := a + nz + 1
			if not (on[a] or on[a + 1] or on[b] or on[b + 1]):
				continue
			CryptDecor._tri(st, pts[a], pts[b], pts[b + 1], nrm[a], nrm[b], nrm[b + 1], black)
			CryptDecor._tri(st, pts[a], pts[b + 1], pts[a + 1], nrm[a], nrm[b + 1], nrm[a + 1], black)
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = terrain.material if terrain.material else CryptDecor.prop_material()
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	add_child(body)


## The Labyrinth's way in: the ruin of a palace front. A stepped platform, a broken wall of
## limestone blocks with a dark doorway (stairs going down), a porch of two red Minoan columns
## under a beam with the horns of consecration on it; column drums fallen in the grass, a column
## standing alone, broken off; torches either side.
func _maze_gate(terrain: Terrain, center: Vector3, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var g := terrain.height_at(center.x, center.z) - center.y
	var stone := SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var props := SurfaceTool.new()
	props.begin(Mesh.PRIMITIVE_TRIANGLES)
	var o := Transform3D(Basis(), Vector3(0, g, 0))
	var body := StaticBody3D.new()
	var solid := func(c: Vector3, size: Vector3) -> void:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = c + Vector3(0, g, 0)
		body.add_child(cs)
	# The foundation: masonry under the whole ruin, deep into the ground (on uneven ground the
	# platform and the walls behind floated over the dips).
	CryptDecor.box(stone, o, Vector3(0, -1.6, -4.2), Vector3(13.0, 3.3, 13.6))
	solid.call(Vector3(0, -1.6, -4.2), Vector3(13.0, 3.3, 13.6))
	# The platform: two steps.
	CryptDecor.box(stone, o, Vector3(0, -0.1, -0.6), Vector3(13.0, 0.5, 6.4))
	CryptDecor.box(stone, o, Vector3(0, 0.12, -1.0), Vector3(11.6, 0.3, 5.0))
	# The wall, its top broken off unevenly: courses of blocks in columns of 1.2 m.
	var door := 1.6
	var x := -6.0
	while x < 5.99:
		var w := 1.2
		var mid := x + w * 0.5
		if absf(mid) < door:
			x += w
			continue
		var h := rng.randf_range(0.7, 3.6) if rng.randf() < 0.75 else rng.randf_range(3.6, 4.6)
		if absf(mid) < door + 1.3:
			h = 4.6                                # beside the door: whole, to carry the beam
		CryptDecor.box(stone, o, Vector3(mid, 0.27 + h * 0.5, -2.6), Vector3(w + 0.01, h, 1.2))
		if rng.randf() < 0.5 and h > 1.6:
			var b := rng.randf_range(0.35, 0.6)       # a block left on top, askew
			var bx := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)), Vector3(mid, g + 0.27 + h + b * 0.5 - 0.02, -2.6 + rng.randf_range(-0.2, 0.2)))
			CryptDecor.box(stone, bx, Vector3.ZERO, Vector3(w * 0.85, b, 1.0))
		solid.call(Vector3(mid, 0.27 + h * 0.5, -2.6), Vector3(w, h, 1.2))
		x += w
	# The palace's rooms behind, their walls broken down to stubs.
	for sx in [-1.0, 1.0]:
		var z := -3.8
		while z > -10.5:
			var h := rng.randf_range(0.5, 2.8)
			if rng.randf() < 0.8:
				CryptDecor.box(stone, o, Vector3(sx * 5.4, 0.27 + h * 0.5 - 0.3, z), Vector3(1.0, h, 1.21))
				solid.call(Vector3(sx * 5.4, h * 0.5, z), Vector3(1.0, h, 1.2))
			z -= 1.2
	var cz := -7.5
	for x2 in range(-4, 5):
		var h := rng.randf_range(0.4, 1.6)
		if absf(x2 * 1.2) < door + 1.2:
			continue                               # (the stairwell runs there)
		if rng.randf() < 0.6:
			CryptDecor.box(stone, o, Vector3(x2 * 1.2, h * 0.5 - 0.1, cz), Vector3(1.21, h, 1.0))
	# Blocks fallen from the walls, in the grass.
	for k in 7:
		var a := rng.randf_range(-PI * 0.45, PI * 0.45)
		var dd := rng.randf_range(6.5, 10.0)
		var bp := Vector3(sin(a) * dd, 0, cos(a) * dd * 0.6 + 0.5)
		var bh := rng.randf_range(0.35, 0.55)
		var bx := Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)), bp + Vector3(0, _ground(terrain, center, bp) + bh * 0.3, 0))
		CryptDecor.box(stone, bx, Vector3.ZERO, Vector3(rng.randf_range(0.8, 1.2), bh, rng.randf_range(0.5, 0.8)))
	# Over the door: the lintel and the wall over it.
	CryptDecor.box(stone, o, Vector3(0, 4.25, -2.6), Vector3(2 * door + 0.4, 0.5, 1.25))
	CryptDecor.box(props, o, Vector3(0, 3.95, -2.6), Vector3(2 * door + 0.3, 0.12, 1.3), MazeDecor.RED)
	# The porch: two columns, a beam over them (black and red bands), the horns on it.
	for sx in [-1.0, 1.0]:
		MazeDecor.column(props, Transform3D(Basis(), Vector3(sx * 2.5, g + 0.27, 0.2)), 4.3)
		solid.call(Vector3(sx * 2.5, 0.27 + 2.15, 0.2), Vector3(0.7, 4.3, 0.7))
	CryptDecor.box(props, o, Vector3(0, 4.57 + 0.27, -1.2), Vector3(6.4, 0.35, 3.6), MazeDecor.BLACK)
	CryptDecor.box(props, o, Vector3(0, 4.82 + 0.27, -1.2), Vector3(6.5, 0.16, 3.7), MazeDecor.RED)
	CryptDecor.box(stone, o, Vector3(0, 5.12 + 0.27, -1.2), Vector3(6.6, 0.45, 3.8))
	var horns := "res://assets/props/maze/horns.glb"
	if ResourceLoader.exists(horns):
		var hn: Node3D = load(horns).instantiate()
		add_child(hn)
		var box := Placement._aabb(hn)
		var sc := 1.6 / maxf(maxf(box.size.x, box.size.z), 0.001)
		hn.scale = Vector3.ONE * sc
		var c := box.get_center()
		hn.position = Vector3(-c.x * sc, g + 5.62 - box.position.y * sc, 0.0 - c.z * sc)
	else:
		MazeDecor._horns(props, Transform3D(Basis(), Vector3(0, g + 5.62, 0.0)), 1.5)
	# The way down: dark, the first steps showing.
	for k in 3:
		CryptDecor.box(stone, o, Vector3(0, 0.12 - 0.22 * k, -2.2 - 0.45 * k), Vector3(2 * door, 0.22, 0.45))
	# The stairwell behind the gate: the stairs go down under a stone roof sloping from the
	# lintel into the ground, walls either side stepping down with it (seen from behind, the way
	# down is housed; through the door there was sky).
	var well_end := -9.2
	var top := 4.3
	var slope_len := Vector2(well_end - (-3.2), top - 0.35).length()
	var ang := atan2(top - 0.35, -3.2 - well_end)
	var roof := Transform3D(Basis(Vector3.RIGHT, -ang), Vector3(0, g + 0.27 + (top + 0.35) * 0.5, (-3.2 + well_end) * 0.5))
	CryptDecor.box(stone, roof, Vector3.ZERO, Vector3(2 * door + 1.5, 0.45, slope_len + 0.4))
	for sx in [-1.0, 1.0]:
		var zz := -3.2
		while zz > well_end + 0.01:
			var f := (zz - 0.6 - (-3.2)) / (well_end - (-3.2))          # 0 at the gate, 1 at the end
			var hh := lerpf(top, 0.35, clampf(f, 0.0, 1.0))
			CryptDecor.box(stone, o, Vector3(sx * (door + 0.45), 0.27 + hh * 0.5, zz - 0.6), Vector3(0.7, hh, 1.21))
			solid.call(Vector3(sx * (door + 0.45), hh * 0.5, zz - 0.6), Vector3(0.7, hh, 1.2))
			zz -= 1.2
	CryptDecor.box(stone, o, Vector3(0, 0.27 + 0.25, well_end - 0.1), Vector3(2 * door + 1.5, 0.5, 0.5))
	solid.call(Vector3(0, top * 0.5, (-3.2 + well_end) * 0.5), Vector3(2 * door + 1.5, top, absf(well_end + 3.2)))     # (no walking in)
	var dark := MeshInstance3D.new()
	var dq := QuadMesh.new()
	dq.size = Vector2(2 * door, 3.8)
	dark.mesh = dq
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.01, 0.008, 0.006)
	dm.disable_fog = true
	dark.material_override = dm
	dark.position = Vector3(0, g + 2.0, -3.15)
	add_child(dark)
	# Ruin round about: a column standing alone, broken off; drums fallen in the grass.
	MazeDecor.frustum(props, Transform3D(Basis(), Vector3(-7.6, g - 0.05, 1.8)), 0.0, 0.14, 0.44, 0.42, MazeDecor.LIME.darkened(0.2))
	MazeDecor.frustum(props, Transform3D(Basis(), Vector3(-7.6, g - 0.05, 1.8)), 0.14, 2.1, 0.24, 0.29, MazeDecor.RED, 12)
	solid.call(Vector3(-7.6, 1.0, 1.8), Vector3(0.6, 2.1, 0.6))
	for d in [[Vector3(-6.6, 0.28, 3.4), 0.4], [Vector3(6.9, 0.28, 2.6), -0.9], [Vector3(8.2, 0.28, -1.2), 1.3]]:
		var dxf := Transform3D(Basis(Vector3.UP, float(d[1])) * Basis(Vector3.FORWARD, PI * 0.5), Vector3(d[0]) + Vector3(0, g, 0))
		MazeDecor.frustum(props, dxf, -0.55, 0.55, 0.27, 0.29, MazeDecor.RED, 12)
	stone.set_material(Dungeon._material("wall", "maze_out"))
	props.set_material(CryptDecor.prop_material())
	for st in [stone, props]:
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		add_child(mi)
	add_child(body)
	var jar := "res://assets/props/maze/pithos.glb"
	if ResourceLoader.exists(jar):
		for jp in [Vector3(5.2, 0, 1.4), Vector3(-5.0, 0, 0.9)]:
			var jn: Node3D = load(jar).instantiate()
			add_child(jn)
			var jb := Placement._aabb(jn)
			var js := 1.3 / maxf(jb.size.y, 0.001)
			jn.scale = Vector3.ONE * js
			jn.rotation.y = rng.randf() * TAU
			jn.position = jp + Vector3(0, g + 0.27 - jb.position.y * js, 0)
	mouth = Vector3(0, g, -2.0)
	for sx in [-3.6, 3.6]:
		var t := torch_post(2.3)
		t.position = Vector3(sx, g - 0.25, 1.6)
		add_child(t)


## The ground's height at local point lp (the entrance turned to face the settlement), from its
## middle's.
func _ground(terrain: Terrain, center: Vector3, lp: Vector3) -> float:
	var w := center + Basis(Vector3.UP, rotation.y) * lp
	return terrain.height_at(w.x, w.z) - center.y


var sealed := false              ## fallen in, for good (a story's end: StoryWorks)


## The way in has come down: boulders and rubble where the opening was, the torches gone.
func seal() -> void:
	if sealed:
		return
	sealed = true
	for c in get_children():
		if c is Torch:
			c.queue_free()
	if not ResourceLoader.exists(BOULDER):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([zone.cell, index, "sealed"])
	for r in [[0.0, 0.5, 3.0, 0.0], [-1.3, 1.5, 1.9, 0.0], [1.5, 1.4, 2.1, 0.0], [0.2, 2.5, 1.3, 0.0], [0.1, 0.2, 2.4, 1.5], [-1.8, 3.1, 0.8, 0.0], [2.2, 3.0, 0.9, 0.0]]:
		var n: Node3D = load(BOULDER).instantiate()
		add_child(n)
		var box := Placement._aabb(n)
		var s := float(r[2]) / maxf(maxf(box.size.x, box.size.z), 0.001)
		n.scale = Vector3.ONE * s
		n.rotation.y = rng.randf() * TAU
		var at := Vector3(r[0], 0, r[1]) + Vector3(mouth.x, 0, mouth.z - 0.4)
		var g := zone.terrain.height_at(position.x + (basis * at).x, position.z + (basis * at).z) - position.y
		n.position = at + Vector3(0, g - box.position.y * s - 0.3 + float(r[3]), 0)
		Placement.add_box_collision(n, 0.7)


func _physics_process(_dt: float) -> void:
	var p := World.player
	if p == null or World.dungeon != null or p.stats.dead or sealed:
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
	t.add_child(_bracket())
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
## The iron bracket holding a wall torch (it floated off the rock): a collar round the stick, an
## arm back to the wall (WALL_GAP behind the torch, where Dungeon._wall_torch puts the rock) and
## on into it (the rock is uneven), a plate on the wall with two rivets.
const WALL_GAP := 0.12
static var _iron: StandardMaterial3D


static func _bracket() -> Node3D:
	if _iron == null:
		_iron = StandardMaterial3D.new()
		_iron.albedo_color = Color(0.16, 0.15, 0.14)
		_iron.metallic = 0.6
		_iron.roughness = 0.55
	var b := Node3D.new()
	b.name = "Bracket"
	var collar := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.034
	tm.outer_radius = 0.052
	tm.rings = 10
	tm.ring_segments = 5
	collar.mesh = tm
	collar.material_override = _iron
	collar.position = Vector3(0, 0.02, 0.05 + 0.02 * sin(0.35))        # round the stick a little above its middle
	collar.rotation.x = 0.35
	b.add_child(collar)
	var arm := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var back := WALL_GAP + 0.2                                         # on into the rock
	bm.size = Vector3(0.022, 0.022, 0.05 + back)
	arm.mesh = bm
	arm.material_override = _iron
	arm.position = Vector3(0, 0.02, (0.012 - back) * 0.5)
	b.add_child(arm)
	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.1, 0.17, 0.02)
	plate.mesh = pm
	plate.material_override = _iron
	plate.position = Vector3(0, 0.02, -WALL_GAP + 0.01)
	b.add_child(plate)
	for y in [0.075, -0.035]:
		var rivet := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.013
		sm.height = 0.018
		sm.radial_segments = 6
		sm.rings = 3
		rivet.mesh = sm
		rivet.material_override = _iron
		rivet.position = Vector3(0, y, -WALL_GAP + 0.022)
		b.add_child(rivet)
	return b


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
	Wind.lean(f)                             # (leaning with the wind, outdoors)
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
