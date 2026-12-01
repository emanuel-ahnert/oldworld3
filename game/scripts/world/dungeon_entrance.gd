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
	if String(zone.dungeons[index].kind) == "mausoleum":
		# The mausoleum in its big graveyard (Graveyard.build_big, built by the settlement):
		# the way in is its door.
		mouth = Vector3(0, 0, Graveyard.DOOR_Z)
		# Tall torches with the crypt's green fire left and right of the steps.
		var kd: Dictionary = Dungeon.KINDS.mausoleum
		var basis0 := Basis(Vector3.UP, yaw)
		for x in [-Graveyard.TORCH_X, Graveyard.TORCH_X]:
			var lp := Vector3(x, 0, Graveyard.DOOR_Z + 0.3)
			var w := center + basis0 * lp
			var t := torch_post(2.6, kd.flame, kd.light)
			t.position = lp + Vector3(0, terrain.height_at(w.x, w.z) - center.y - 0.25, 0)
			add_child(t)
		return
	if String(zone.dungeons[index].kind) == "pyramid":
		_pyramid_gate(terrain, center, yaw)
		return
	if String(zone.dungeons[index].kind) == "sunken_palace":
		_palace_gate(terrain, center)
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


## The Sunken Palace's way in: the top of a palace wall standing out of a dune, a horseshoe arch
## in it going dark inside, sand heaped against it; its onion dome rising behind, green-glazed
## with a golden finial; a torch either side.
func _palace_gate(terrain: Terrain, center: Vector3) -> void:
	var g := terrain.height_at(center.x, center.z) - center.y
	var stone := SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var props := SurfaceTool.new()
	props.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xf := Transform3D(Basis(), Vector3(0, g - 0.4, -0.6))
	var r := 1.55
	PalaceDecor.arch(stone, props, xf, 6.0, r, 2.4, 5.6, 1.2)
	# The dome behind: an onion of green glaze on a drum, half sunk in the sand.
	var prof := [[0.0, 4.2], [1.2, 4.4], [2.6, 4.9], [4.0, 4.2], [5.2, 2.6], [6.1, 1.0], [6.6, 0.15], [6.75, 0.0]]
	var dc := Vector3(0, g + 4.2, -6.5)
	var n := 20
	for i in prof.size() - 1:
		for j in n:
			var a0 := TAU * j / n
			var a1 := TAU * (j + 1) / n
			var p := []
			for q in [[i, a0], [i, a1], [i + 1, a1], [i + 1, a0]]:
				var rr: float = prof[q[0]][1]
				p.append(dc + Vector3(cos(q[1]) * rr, float(prof[q[0]][0]), sin(q[1]) * rr))
			var nn: Vector3 = ((p[0] + p[1] + p[2] + p[3]) * 0.25 - dc - Vector3(0, 2.0, 0)).normalized()
			var col := Color(0.16, 0.48, 0.44) if (i + j) % 2 == 0 else Color(0.2, 0.55, 0.5)
			CryptDecor._tri(props, p[0], p[1], p[2], nn, nn, nn, col)
			CryptDecor._tri(props, p[0], p[2], p[3], nn, nn, nn, col)
	CryptDecor.ellipsoid(props, Transform3D(), dc + Vector3(0, 7.0, 0), Vector3(0.22, 0.4, 0.22), Color(0.85, 0.65, 0.2), 4, 8)
	CryptDecor.box(props, Transform3D(), dc + Vector3(0, 7.6, 0), Vector3(0.06, 0.9, 0.06), Color(0.85, 0.65, 0.2))
	# A band of blue tiles along the wall's top, stepped merlons over it.
	CryptDecor.box(props, Transform3D(), Vector3(0, g + 5.05, -0.6), Vector3(12.1, 0.3, 1.26), Color(0.12, 0.3, 0.55))
	for k in 9:
		var mx := -5.6 + k * 1.4
		CryptDecor.box(props, Transform3D(), Vector3(mx, g + 5.45, -0.6), Vector3(0.7, 0.5, 1.0), Color(0.8, 0.72, 0.56))
		CryptDecor.box(props, Transform3D(), Vector3(mx, g + 5.8, -0.6), Vector3(0.36, 0.2, 0.8), Color(0.8, 0.72, 0.56))
	# Sand heaped against the wall either side and over its foot.
	for hp in [[Vector3(-4.6, 0, 0.6), 3.4, 2.2], [Vector3(4.8, 0, 0.4), 3.2, 2.0], [Vector3(-8.5, 0, -1.5), 3.6, 2.6], [Vector3(8.4, 0, -1.8), 3.4, 2.5]]:
		var b: Vector3 = hp[0]
		PalaceDecor.heap(props, b + Vector3(0, g - 0.3, 0), hp[1], hp[2])
	stone.set_material(Dungeon._material("wall", "palace_out"))
	props.set_material(CryptDecor.prop_material())
	for st in [stone, props]:
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		add_child(mi)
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
	var x0 := r * cos(deg_to_rad(25.0))
	for s in [-1.0, 1.0]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(6.0 - x0, 6.0, 1.2)
		cs.shape = bs
		cs.position = Vector3(s * (6.0 + x0) * 0.5, g + 2.6, -0.6)
		body.add_child(cs)
	add_child(body)
	mouth = Vector3(0, g, -0.4)
	for x in [-2.7, 2.7]:
		var t := torch_post(2.2)
		t.position = Vector3(x, g - 0.25, 1.1)
		add_child(t)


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


func _physics_process(_dt: float) -> void:
	var p := World.player
	if p == null or World.dungeon != null or p.stats.dead:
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
