class_name Graveyard
extends Node3D
## A graveyard in the Unholy lands (instead of gravestones scattered through the forest): a
## clearing with a wrought-iron fence, its gate toward the settlement, a crypt at the back, rows
## of gravestones on both sides of a path from the gate (some missing, some leaning or turned),
## two dead trees in the corners and a faint green light at the crypt. The fence is one mesh
## built here; its sides block walking (box colliders per section).

const W := 20.0              ## m across (along the gate side)
const D := 20.0              ## m deep
const GATE := 3.2            ## m wide opening in the middle of the front side
const CLEARING := 17.0       ## m around the middle kept free of trees (Scatter)
const FENCE_H := 1.45
const BAR := 0.22            ## m between the fence's bars
const STONE := "res://assets/props/gravestone.glb"
const CRYPT := "res://assets/buildings/crypt.glb"
const TREE := "res://assets/nature/deadtree.glb"

static var _iron: StandardMaterial3D


## Where a zone's graveyards go: `count` spots 60–200 m from the settlement on flat ground,
## clear of roads, lakes, shrines and each other. Zone-local, computed before the vegetation.
static func spots(terrain: Terrain, count: int, seed: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if count <= 0:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 130
	for tries in 800:
		var a := rng.randf() * TAU
		var d := rng.randf_range(60.0, Terrain.HALF - 80.0)
		var p := Vector3(sin(a) * d, 0, cos(a) * d)
		if terrain.road_distance(p.x, p.z) < 22.0 or terrain.lake_distance(p.x, p.z) < 22.0:
			continue
		var flat := true
		for k in 9:
			var q := p + (Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0)) * 11.0 if k < 8 else Vector3.ZERO)
			if terrain.normal_at(q.x, q.z).y < 0.94:
				flat = false
				break
		if not flat:
			continue
		if out.any(func(o): return o.distance_to(p) < 90.0):
			continue
		if Settlement.shrine_spots(terrain).any(func(s): return Vector2(s.x - p.x, s.z - p.z).length() < 35.0):
			continue
		p.y = terrain.height_at(p.x, p.z)
		out.append(p)
		if out.size() >= count:
			break
	return out


## Builds the graveyard at zone-local `center`, its gate facing the settlement (the origin).
## The node is added to `parent` (the settlement, at the zone's origin).
static func build(parent: Node3D, terrain: Terrain, center: Vector3, seed: int) -> Graveyard:
	var g := Graveyard.new()
	g.name = "Graveyard"
	parent.add_child(g)
	g._make(terrain, center, seed)
	return g


var _w := W
var _d := D

## The big graveyard far out in the Unholy lands (design/dungeons.md, the Mausoleum): BIG m
## square, the mausoleum (the dungeon's entrance, DungeonEntrance) at the back facing the gate,
## three crypts round it, rows of graves, dead trees, a cold green glow; zombies and ghouls
## roam it (Spawner). Local +Z (the gate) toward the settlement, as the small ones.
const BIG := 40.0
const MAUSOLEUM := "res://assets/buildings/mausoleum.glb"
const MAUSOLEUM_Z := -11.0           ## its middle, local
const MAUSOLEUM_SIZE := 12.0         ## its depth (the widest side); 11 m wide, 16 m tall
const TORCH_X := 2.9                 ## the entrance torches, left and right of the door
const DOOR_Z := MAUSOLEUM_Z + MAUSOLEUM_SIZE * 0.5 + 0.6    ## in front of its door, local


## The Necropolis's (the Undead lands; design/dungeons.md 10b): no churchyard but an older city
## of the dead round its great tomb-gate of black stone. A low wall of dark basalt with skulls on
## its pillars instead of the iron fence, an avenue of obelisks (runes glowing green) and green
## fires in bronze braziers from the gate to the tomb-gate, stepped tombs to the sides, rows of
## stone sarcophagi instead of gravestones (some heaped with skulls), bones in the grass.
const NECROPOLIS := "res://assets/buildings/necropolis.glb"      ## (the old tomb-gate: if the palace is missing)
## The Undead King's palace (game_src/batch26c.sh, finished by tools/pipeline/palace_fix.py:
## its front half mirrored as its back, its own steps dropped, three such one behind the
## other): NECRO_W m wide, its facade at NECRO_FACADE_Z, built into the city's back wall and
## reaching far out behind it (to NECRO_BACK_Z), on a podium of basalt PODIUM_H m high with a
## landing before its portal (the way in, NECRO_DOOR_Z) and broad steps up to it (_palace).
const NECRO_PALACE := "res://assets/buildings/necro_palace.glb"
const NECRO_W := 32.0
const NECRO_FACADE_Z := -6.06
const NECRO_DEPTH := 1.193 * NECRO_W     ## (the model's depth: its width 1)
const NECRO_BACK_Z := NECRO_FACADE_Z - NECRO_DEPTH
const PODIUM_H := 1.6
const THRESHOLD_H := 1.2                 ## m: the underside of the model's slab in its portal (at NECRO_W 32)
const THRESHOLD_W := 15.2                ## m: the slab's width, to the outer pillars' bases (at NECRO_W 32)
const THRESHOLD_STEPS := 5               ## rises up to it from the landing (its 2.2 m hold four treads)
const PODIUM_LANDING := 2.2              ## m of landing before the facade
const STEP_RISE := 0.2
const STEP_TREAD := 0.42
const STEPS_W := 12.0
const GUARD_PED := 1.4                   ## the pedestals of the king's statues beside the steps
const NECRO_DOOR_Z := NECRO_FACADE_Z + 1.0     ## on the landing, before the portal
const NECRO_OUT_Z := 2.4                 ## where the hero comes out: before the foot of the steps
const NECRO_TOMB := "res://assets/buildings/necro_tomb.glb"
const OBELISK := "res://assets/props/necropolis/obelisk.glb"
const SARCOPHAGUS := "res://assets/props/necropolis/sarcophagus.glb"
const SARCOPHAGUS_BONES := "res://assets/props/necropolis/sarcophagus_bones.glb"
const NECRO_GATE := 5.0              ## m: the wall's opening (the avenue's width)
const AVENUE_X := 3.4                ## the obelisks and braziers left and right of the way in
const WALL_H := 0.85
const PILLAR_H := 1.4

static var _basalt: StandardMaterial3D
static var _bronze: StandardMaterial3D
static var _podium: StandardMaterial3D


static func build_big(parent: Node3D, terrain: Terrain, center: Vector3, seed: int, kind := "mausoleum") -> Graveyard:
	var g := Graveyard.new()
	g.name = "BigGraveyard"
	g._w = BIG
	g._d = BIG
	parent.add_child(g)
	g._make_big(terrain, center, seed, kind)
	return g


func _make_big(terrain: Terrain, center: Vector3, seed: int, kind := "mausoleum") -> void:
	var necro := kind == "necropolis"
	if necro and ResourceLoader.exists(NECROPOLIS):
		_make_necropolis(terrain, center, seed)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var yaw := atan2(-center.x, -center.z)
	var basis := Basis(Vector3.UP, yaw)
	var at := func(lx: float, lz: float) -> Vector3:
		return center + basis * Vector3(lx, 0, lz)
	var mpath := MAUSOLEUM if ResourceLoader.exists(MAUSOLEUM) else CRYPT
	var myaw := yaw
	if necro and ResourceLoader.exists(NECROPOLIS):
		mpath = NECROPOLIS
	_put(mpath, terrain, at.call(0.0, MAUSOLEUM_Z), MAUSOLEUM_SIZE, myaw, false, true)
	var k := 0
	for c: Vector2 in [Vector2(-13.5, -11.0), Vector2(13.5, -11.0), Vector2(-13.5, 7.0)]:
		var small := CRYPT if not necro or k == 1 else MAUSOLEUM      # (the Necropolis: small mausoleums too)
		_put(small, terrain, at.call(c.x, c.y), 7.5, yaw + (PI / 2 if c.x < 0 else -PI / 2) * (0.0 if c.y < 0 else 1.0), false, true)
		k += 1
	for gl in [Vector2(0.0, DOOR_Z + 1.0), Vector2(-10.0, 4.0), Vector2(10.0, -2.0)]:
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.75, 1.0, 0.4) if necro else Color(0.45, 1.0, 0.55)
		glow.light_energy = 0.7
		glow.omni_range = 10.0
		add_child(glow)
		var gp: Vector3 = at.call(gl.x, gl.y)
		glow.position = Vector3(gp.x, terrain.height_at(gp.x, gp.z) + 1.8, gp.z)
	# Graves in rows across the yard, clear of the path, the buildings and the gate.
	for z in range(-2, 18, 3):
		for x in range(-17, 18, 3):
			if absi(x) < 3 or (x < -8 and z > 3 and z < 11) or rng.randf() < 0.22:
				continue
			var p: Vector3 = at.call(float(x) + rng.randf_range(-0.35, 0.35), float(z) + rng.randf_range(-0.3, 0.3))
			var n := _put(STONE, terrain, p, rng.randf_range(0.85, 1.35), yaw + rng.randf_range(-0.2, 0.2), true, true)
			if n and rng.randf() < 0.3:
				n.rotate_object_local(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
				n.rotate_object_local(Vector3.FORWARD, rng.randf_range(-0.15, 0.15))
	if ResourceLoader.exists(TREE):
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1)]:
			_put(TREE, terrain, at.call(c.x * (BIG / 2 - 2.0), c.y * (BIG / 2 - 2.0)), rng.randf_range(7.0, 10.0), rng.randf() * TAU, true, false)
	_fence(terrain, center, basis)


func _make_necropolis(terrain: Terrain, center: Vector3, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var yaw := atan2(-center.x, -center.z)
	var basis := Basis(Vector3.UP, yaw)
	var at := func(lx: float, lz: float) -> Vector3:
		return center + basis * Vector3(lx, 0, lz)
	var palace := ResourceLoader.exists(NECRO_PALACE)
	if palace:
		_palace(terrain, center, yaw, at)
	else:
		_put(NECROPOLIS, terrain, at.call(0.0, MAUSOLEUM_Z), MAUSOLEUM_SIZE, yaw, false, true)
	# Stepped tombs: two beside the palace's steps facing the way in (at the back corners
	# beside the old tomb-gate), one at the left side facing the avenue.
	var tombs := [[-17.0, 1.0, 6.5, 0.0], [17.0, 1.0, 6.5, 0.0]] if palace else [[-13.0, -11.0, 9.0, 0.0], [13.0, -11.0, 9.0, 0.0]]
	for t in tombs + [[-13.5, 7.0, 7.5, PI / 2]]:
		_put(NECRO_TOMB, terrain, at.call(t[0], t[1]), t[2], yaw + t[3], false, true)
	# The avenue: obelisks in pairs (twice a man's height and more: the way in made grand),
	# braziers between them.
	var flame: Array = Dungeon.KINDS.necropolis.flame
	for z in ([3.4, 9.6, 15.8] if palace else [0.5, 7.5, 14.5]):
		for sx in [-1.0, 1.0]:
			var n := _put(OBELISK, terrain, at.call(sx * AVENUE_X, z), rng.randf_range(7.2, 8.0), yaw + rng.randf_range(-0.06, 0.06), true, true)
			if n:
				n.rotate_object_local(Vector3.FORWARD, rng.randf_range(-0.02, 0.02))     # (settled a little)
	for z in ([6.5, 12.7] if palace else [4.0, 11.0]):
		for sx in [-1.0, 1.0]:
			_brazier(terrain, at.call(sx * AVENUE_X, z), flame)
	# Rows of sarcophagi, lengthwise to the way in, clear of the avenue, the tombs and where the
	# dead walk (big_haunts).
	var haunts := big_haunts()
	for z in [-1.5, 3.0, 7.5, 12.0, 16.5]:
		for x in [-17.0, -13.5, -10.0, -6.5, 6.5, 10.0, 13.5, 17.0]:
			var q := Vector2(x + rng.randf_range(-0.3, 0.3), z + rng.randf_range(-0.4, 0.4))
			if (x < -8.0 and z > 1.0 and z < 12.0) or (absf(x) > 8.0 and z < 0.0) or rng.randf() < 0.15 \
					or (palace and (absf(x) > 12.0 and z < 5.0 or z < 0.0)):        # (the tombs and the steps)
				continue
			var near := false
			for h in haunts:
				near = near or q.distance_to(h) < 2.0
			if near:
				continue
			var path := SARCOPHAGUS_BONES if rng.randf() < 0.22 else SARCOPHAGUS
			_put(path, terrain, at.call(q.x, q.y), rng.randf_range(1.9, 2.2), yaw + PI / 2 + rng.randf_range(-0.08, 0.08) + (PI if rng.randf() < 0.5 else 0.0), false, true)
	# Skulls and bones in the grass between them.
	var skulls: Array[Transform3D] = []
	var bones: Array[Transform3D] = []
	for k in 26:
		var q := Vector2(rng.randf_range(-18.0, 18.0), rng.randf_range(-4.0, 19.0))
		if absf(q.x) < 2.2:
			continue
		var w: Vector3 = at.call(q.x, q.y)
		var y := terrain.height_at(w.x, w.z)
		var lp := w
		if rng.randf() < 0.45:
			skulls.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.2), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))), Vector3(lp.x, y - 0.02, lp.z)))
		for b in rng.randi_range(1, 3):
			bones.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(lp.x + rng.randf_range(-0.4, 0.4), y + 0.01, lp.z + rng.randf_range(-0.4, 0.4))))
	if ResourceLoader.exists(TREE):
		for c in ([Vector2(1, 1), Vector2(-1, 0.3)] if palace else [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1)]):
			_put(TREE, terrain, at.call(c.x * (BIG / 2 - 2.0), c.y * (BIG / 2 - 2.0)), rng.randf_range(7.0, 10.0), rng.randf() * TAU, true, false)
	_wall(terrain, center, basis, skulls)
	_multimesh(skulls, CryptDecor.skull_mesh())
	_multimesh(bones, CryptDecor.bone_mesh())


## The palace on its podium: the model (its footprint from NECRO_BACK_Z to the facade), a dark
## core inside it (its portal and the gaps between its towers showed through it), the podium
## and its steps of basalt, walkable (a slope over the steps' noses, the podium flat), and a
## cold green light in its portal.
func _palace(terrain: Terrain, center: Vector3, yaw: float, at: Callable) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var door: Vector3 = at.call(0.0, NECRO_DOOR_Z)
	var top := terrain.height_at(door.x, door.z) + PODIUM_H      # the podium's top
	var n: Node3D = load(NECRO_PALACE).instantiate()
	add_child(n)
	var bb := Placement._aabb(n)
	var s := NECRO_W / bb.size.x
	n.scale = Vector3.ONE * s
	n.rotation.y = yaw
	var mid: Vector3 = at.call(0.0, NECRO_BACK_Z + NECRO_DEPTH * 0.5)
	var c := bb.get_center()
	n.position = Vector3(mid.x, top - bb.position.y * s, mid.z) - basis * Vector3(c.x * s, 0, c.z * s)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	add_child(body)
	var box := func(size: Vector3, t: Transform3D) -> void:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = size
		cs.shape = b
		cs.transform = t
		body.add_child(cs)
	var local := func(lx: float, y: float, lz: float) -> Vector3:
		var w: Vector3 = at.call(lx, lz)
		return Vector3(w.x, y, w.z)
	# The core: 0.76 of its width, from near its back to a portal's depth behind the facade.
	var ch := bb.size.y * s * 0.62
	var cz0 := NECRO_BACK_Z + 0.6
	var cz1 := NECRO_FACADE_Z - 2.6
	_box(st, local.call(0.0, top + ch * 0.5, (cz0 + cz1) * 0.5), Vector3(NECRO_W * 0.76, ch, cz1 - cz0), yaw)
	# A base course the building's full width, just inside its walls: the model's sides have
	# no lower walls (one looked under them into the building, its walls hanging in the air).
	var bh := bb.size.y * s * 0.3
	_box(st, local.call(0.0, top + bh * 0.5, (cz0 + cz1) * 0.5), Vector3(NECRO_W - 0.8, bh, cz1 - cz0), yaw)
	# Its middle higher, under the towers' tops (their upper parts showed the sky under them
	# from the sides, as if hanging in the air); narrower, under the middle block's roof.
	var ch2 := bb.size.y * s * 0.86
	_box(st, local.call(0.0, top + ch2 * 0.5, (cz0 + cz1) * 0.5), Vector3(NECRO_W * 0.44, ch2, cz1 - cz0 - 1.0), yaw)
	# Under the threshold in the portal: the model's top step (a slab 1.15-1.28 m up, from the
	# facade 4 m in, ~11 m wide between the pillars' bases), its steps dropped (palace_fix),
	# hung in the air, no front under it. A block from the podium up to it.
	# As wide as the slab runs, to the outer pillars' bases (11.6 m left it hanging beside them).
	var th := THRESHOLD_H * NECRO_W / 32.0
	var tw := THRESHOLD_W * NECRO_W / 32.0
	_box(st, local.call(0.0, top + th * 0.5 - 0.05, NECRO_FACADE_Z - 2.0 + 0.02), Vector3(tw, th + 0.1, 4.0), yaw)
	box.call(Vector3(tw, th, 4.0), Transform3D(basis, local.call(0.0, top + th * 0.5, NECRO_FACADE_Z - 2.0)))
	# Steps up to it on the landing (a sheer 1.2 m looked no way in), the same width; a slope
	# over their noses to walk on.
	var trise := th / THRESHOLD_STEPS
	for j in THRESHOLD_STEPS - 1:
		var sh := th - (j + 1) * trise
		var zf := NECRO_FACADE_Z + (j + 1) * STEP_TREAD
		_box(st, local.call(0.0, top + sh * 0.5 - 0.05, (NECRO_FACADE_Z + zf) * 0.5 + 0.01), Vector3(tw, sh + 0.1, zf - NECRO_FACADE_Z), yaw)
	var t_run := (THRESHOLD_STEPS - 1) * STEP_TREAD + 0.1
	var t_top: Vector3 = local.call(0.0, top + th, NECRO_FACADE_Z)
	var t_foot: Vector3 = local.call(0.0, top, NECRO_FACADE_Z + t_run)
	var t_up := (t_top - t_foot).normalized()
	var t_side := basis * Vector3.RIGHT
	var t_n := t_side.cross(t_up).normalized()
	if t_n.y < 0.0:
		t_n = -t_n
	box.call(Vector3(tw, 0.5, t_top.distance_to(t_foot)), Transform3D(Basis(t_side, t_n, t_side.cross(t_n)), (t_top + t_foot) * 0.5 - t_n * 0.25))
	# The podium: under the whole building and the landing, down into the ground.
	var pz0 := NECRO_BACK_Z - 0.7
	var pz1 := NECRO_FACADE_Z + PODIUM_LANDING
	var pw := NECRO_W + 1.6
	# Down to below the lowest ground under it (it reaches far out behind the city, where the
	# ground may fall away).
	var low := top
	for gx in range(-2, 3):
		for gz in range(0, 9):
			var g: Vector3 = at.call(gx * pw * 0.25, lerpf(pz0, pz1, gz / 8.0))
			low = minf(low, terrain.height_at(g.x, g.z))
	var deep := maxf(4.0, top - PODIUM_H - low + 1.5)
	_box(st, local.call(0.0, top - (PODIUM_H + deep) * 0.5, (pz0 + pz1) * 0.5), Vector3(pw, PODIUM_H + deep, pz1 - pz0), yaw)
	_box(st, local.call(0.0, top - 0.12, (pz0 + pz1) * 0.5), Vector3(pw + 0.3, 0.24, pz1 - pz0 + 0.3), yaw)     # its cornice
	box.call(Vector3(pw, PODIUM_H + deep, pz1 - pz0), Transform3D(basis, local.call(0.0, top - 0.01 - (PODIUM_H + deep) * 0.5, (pz0 + pz1) * 0.5)))
	# The building itself (one up on the podium walks round it, not into its walls).
	box.call(Vector3(NECRO_W - 0.4, bh, cz1 - cz0 + 0.4), Transform3D(basis, local.call(0.0, top + bh * 0.5, (cz0 + cz1) * 0.5)))
	# The steps: as many as reach the ground before the podium.
	var foot0: Vector3 = at.call(0.0, pz1 + 8.0 * STEP_TREAD)
	var steps := clampi(ceili((top - terrain.height_at(foot0.x, foot0.z)) / STEP_RISE), 4, 12)
	for j in steps - 1:
		var sy := top - (j + 1) * STEP_RISE
		var zf := pz1 + (j + 1) * STEP_TREAD
		_box(st, local.call(0.0, sy - deep * 0.5, (pz1 + zf) * 0.5), Vector3(STEPS_W, deep, zf - pz1), yaw)
	# Low cheek walls either side of them.
	for sx in [-1.0, 1.0]:
		var run := steps * STEP_TREAD
		_box(st, local.call(sx * (STEPS_W * 0.5 + 0.45), top - PODIUM_H * 0.5 - deep * 0.5 + 0.35, pz1 + run * 0.5 - 0.1), Vector3(0.9, PODIUM_H + deep + 0.7, run + 0.2), yaw, 0.0)
	# The slope over the steps' noses, from the podium's edge to the ground at their foot; it
	# ends at the top flush with the podium, a hair over it (a lip either way stopped him).
	var ptop: Vector3 = local.call(0.0, top, pz1)
	var pfoot: Vector3 = local.call(0.0, top - steps * STEP_RISE, pz1 + steps * STEP_TREAD)
	var up := (ptop - pfoot).normalized()
	var side := basis * Vector3.RIGHT
	var nrm := side.cross(up).normalized()
	if nrm.y < 0.0:
		nrm = -nrm
	box.call(Vector3(STEPS_W, 0.5, ptop.distance_to(pfoot) + 0.4), Transform3D(Basis(side, nrm, side.cross(nrm)), (pfoot + ptop) * 0.5 - up * 0.2 - nrm * 0.25))
	for sx in [-1.0, 1.0]:
		box.call(Vector3(0.9, PODIUM_H + deep + 0.7, steps * STEP_TREAD), Transform3D(basis, local.call(sx * (STEPS_W * 0.5 + 0.45), top - PODIUM_H * 0.5 - deep * 0.5 + 0.35, pz1 + steps * STEP_TREAD * 0.5)))
	# Two colossal statues of the king on pedestals either side of the steps' foot, facing the
	# way in.
	for sx in [-1.0, 1.0]:
		var gz := pz1 + 1.6
		var gw: Vector3 = at.call(sx * (STEPS_W * 0.5 + 3.0), gz)
		var gy := terrain.height_at(gw.x, gw.z)
		_box(st, Vector3(gw.x, gy + GUARD_PED * 0.5 - 0.6, gw.z), Vector3(2.6, GUARD_PED + 1.2, 2.6), yaw)
		_box(st, Vector3(gw.x, gy + GUARD_PED - 0.1, gw.z), Vector3(2.9, 0.2, 2.9), yaw)
		box.call(Vector3(2.6, GUARD_PED + 1.2, 2.6), Transform3D(basis, Vector3(gw.x, gy + GUARD_PED * 0.5 - 0.6, gw.z)))
		var g := _put(NecroDecor.STATUE, terrain, gw, 5.6, yaw, true, false)
		if g:
			g.position.y += GUARD_PED - 0.08
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = podium_material()
	add_child(mi)
	if OS.get_cmdline_user_args().has("--pos-log"):
		print("PALACE top %.2f steps %d foot %s door %s" % [top, steps, pfoot, door])      # test
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.6, 1.0, 0.45)
	glow.light_energy = 2.4
	glow.omni_range = 11.0
	add_child(glow)
	glow.position = local.call(0.0, top + 2.6, NECRO_FACADE_Z - 0.6)
	add_child(_portal_dark(Transform3D(basis, local.call(0.0, top, NECRO_FACADE_Z - 2.2)), s))
	add_child(_portal_dark(Transform3D(basis, local.call(0.0, top, NECRO_BACK_Z + 2.2)), s))     # (its back the front mirrored)


## The portal's darkness: black, unlit, the opening's shape (straight sides, a pointed arch; the
## model's at width 1: 0.27 wide, 0.335 to the arch's spring, 0.385 to its point) a little
## inside it, the facade framing it. `t` at the opening's foot facing out (+Z); `s` the
## model's scale.
static func _portal_dark(t: Transform3D, s: float) -> MeshInstance3D:
	var hw := 0.14 * s
	var spring := 0.34 * s
	var point := 0.4 * s
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(-hw, -0.3, 0), Vector3(-hw, spring, 0), Vector3(hw, spring, 0),
			Vector3(-hw, -0.3, 0), Vector3(hw, spring, 0), Vector3(hw, -0.3, 0),
			Vector3(-hw, spring, 0), Vector3(0, point, 0), Vector3(hw, spring, 0)]:
		st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color.BLACK
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = t
	return mi


## The landing's height over the ground before the portal (DungeonEntrance's way in).
static func door_lift(kind: String) -> float:
	return PODIUM_H if kind == "necropolis" and ResourceLoader.exists(NECRO_PALACE) else 0.0


## The way in's local z (DungeonEntrance's mouth).
static func door_z(kind: String) -> float:
	return NECRO_DOOR_Z if kind == "necropolis" and ResourceLoader.exists(NECRO_PALACE) else DOOR_Z


## A brazier of old bronze on a block of basalt, the Necropolis's yellow-green fire in it.
func _brazier(terrain: Terrain, w: Vector3, flame: Array) -> void:
	var g := terrain.height_at(w.x, w.z)
	var block := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.75, 0.9, 0.75)
	block.mesh = bm
	block.material_override = basalt_material()
	add_child(block)
	block.position = Vector3(w.x, g + 0.4, w.z)
	var bowl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.48
	cm.bottom_radius = 0.22
	cm.height = 0.3
	cm.radial_segments = 12
	bowl.mesh = cm
	bowl.material_override = bronze_material()
	add_child(bowl)
	bowl.position = Vector3(w.x, g + 1.0, w.z)
	var f := DungeonEntrance.flames(1.0, flame)
	add_child(f)
	f.position = Vector3(w.x, g + 1.12, w.z)
	var light := OmniLight3D.new()
	light.light_color = Color(0.75, 1.0, 0.4)
	light.light_energy = 0.9
	light.omni_range = 8.0
	add_child(light)
	light.position = Vector3(w.x, g + 1.9, w.z)
	var body := StaticBody3D.new()
	body.collision_layer = Terrain.LOW_LAYER
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.8, 1.2, 0.8)
	cs.shape = bs
	body.add_child(cs)
	add_child(body)
	body.position = Vector3(w.x, g + 0.6, w.z)


## The low wall of dark basalt round the Necropolis: blocks between square pillars every
## ~5 m, a skull on each pillar (`skulls`: added to); the gate an opening NECRO_GATE wide
## between two taller pillars, the biggest skulls on them. One mesh following the ground, a
## collider per section (blocks the way, not the view: Terrain.LOW_LAYER).
func _wall(terrain: Terrain, center: Vector3, basis: Basis, skulls: Array[Transform3D]) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	body.collision_layer = Terrain.LOW_LAYER
	add_child(body)
	var hw := _w / 2.0
	var hd := _d / 2.0
	var corners := [Vector2(-hw, hd), Vector2(-hw, -hd), Vector2(hw, -hd), Vector2(hw, hd), Vector2(-hw, hd)]
	var pillar := func(lp: Vector2, h: float, wd: float, skull: float) -> void:
		var w := _ground(terrain, center, basis, lp)
		_box(st, w + Vector3(0, h * 0.5 - 0.1, 0), Vector3(wd, h + 0.2, wd), atan2(basis.z.x, basis.z.z))
		_box(st, w + Vector3(0, h + 0.06, 0), Vector3(wd + 0.14, 0.12, wd + 0.14), atan2(basis.z.x, basis.z.z))
		var face := basis * Vector3(lp.x, 0, lp.y)
		var out := atan2(face.x, face.z)
		skulls.append(Transform3D(Basis(Vector3.UP, out).scaled(Vector3.ONE * skull), w + Vector3(0, h + 0.12, 0)))
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[side + 1]
		var length := a.distance_to(b)
		var sections := ceili(length / 2.5)
		for i in sections:
			var p0 := a.lerp(b, float(i) / sections)
			var p1 := a.lerp(b, float(i + 1) / sections)
			# The back side (1, from left to right) meets the palace's podium, which goes through it.
			var through := (NECRO_W + 1.6) / 2.0 if side == 1 and ResourceLoader.exists(NECRO_PALACE) else 0.0
			if through > 0.0:
				var in0 := absf(p0.x) < through
				var in1 := absf(p1.x) < through
				if in0 and in1:
					continue
				if in0:
					p0 = Vector2(signf(p1.x) * through, p0.y)
				elif in1:
					p1 = Vector2(signf(p0.x) * through, p1.y)
			if i % 2 == 0 and not (side == 3 and absf(p0.x) < NECRO_GATE / 2.0 + 0.1):
				pillar.call(p0, PILLAR_H, 0.6, 1.5)
			# The gate: the front side (side 3, from right to left) open in the middle.
			var mx := (p0.x + p1.x) / 2.0
			if side == 3 and absf(mx) < NECRO_GATE / 2.0 + 1.25:
				# The way in: the sections either side shortened to the gate's posts.
				if absf(mx) < NECRO_GATE / 2.0:
					continue
				var edge := Vector2(signf(mx) * NECRO_GATE / 2.0, p0.y)
				if absf(p0.x) < absf(p1.x):
					p0 = edge
				else:
					p1 = edge
			var w0 := _ground(terrain, center, basis, p0)
			var w1 := _ground(terrain, center, basis, p1)
			var dir := w1 - w0
			var flat := Vector2(dir.x, dir.z).length()
			var flat_yaw := atan2(dir.x, dir.z)
			var mid := (w0 + w1) / 2.0
			_box(st, mid + Vector3(0, WALL_H * 0.5 - 0.15, 0), Vector3(0.5, WALL_H + 0.3, flat + 0.02), flat_yaw, dir.y)
			_box(st, mid + Vector3(0, WALL_H + 0.04, 0), Vector3(0.68, 0.1, flat + 0.04), flat_yaw, dir.y)       # the coping
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(0.6, WALL_H + 0.2, flat)
			cs.shape = bs
			cs.position = mid + Vector3(0, WALL_H / 2.0, 0)
			cs.rotation.y = flat_yaw
			body.add_child(cs)
	for sx in [-1.0, 1.0]:
		pillar.call(Vector2(sx * (NECRO_GATE / 2.0 + 0.45), hd), 2.3, 0.9, 2.2)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = basalt_material()
	add_child(mi)


func _multimesh(xs: Array[Transform3D], mesh: Mesh) -> void:
	if xs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)


## The palace's podium: the basalt darker, as dark as the palace.
static func podium_material() -> StandardMaterial3D:
	if _podium == null:
		_podium = basalt_material().duplicate()
		_podium.albedo_color = Color(0.24, 0.245, 0.24)
	return _podium


static func basalt_material() -> StandardMaterial3D:
	if _basalt == null:
		_basalt = StandardMaterial3D.new()
		_basalt.albedo_texture = load("res://assets/terrain/cliff.png")
		_basalt.albedo_color = Color(0.42, 0.43, 0.42)
		_basalt.uv1_triplanar = true
		_basalt.uv1_scale = Vector3.ONE * 0.45
		_basalt.roughness = 0.95
	return _basalt


static func bronze_material() -> StandardMaterial3D:
	if _bronze == null:
		_bronze = StandardMaterial3D.new()
		_bronze.albedo_color = Color(0.22, 0.27, 0.17)
		_bronze.metallic = 0.5
		_bronze.roughness = 0.6
	return _bronze


## Where zombies and ghouls stand in a big graveyard (local): between the graves.
static func big_haunts() -> Array[Vector2]:
	return [Vector2(-7.0, 1.5), Vector2(8.0, 4.5), Vector2(-5.0, 13.0), Vector2(9.5, 14.0), Vector2(0.0, 8.0)]


func _make(terrain: Terrain, center: Vector3, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var yaw := atan2(-center.x, -center.z)          # +Z (local front, the gate) toward the settlement
	var basis := Basis(Vector3.UP, yaw)
	var at := func(lx: float, lz: float) -> Vector3:
		return center + basis * Vector3(lx, 0, lz)
	# The crypt at the back, its door toward the gate.
	if ResourceLoader.exists(CRYPT):
		_put(CRYPT, terrain, at.call(0.0, -6.0), 7.5, yaw, false, true)
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.45, 1.0, 0.55)
		glow.light_energy = 0.6
		glow.omni_range = 8.0
		add_child(glow)
		var gp: Vector3 = at.call(0.0, 0.5)
		glow.position = Vector3(gp.x, terrain.height_at(gp.x, gp.z) + 1.6, gp.z)
	# Gravestone rows on both sides of the path from the gate; beside the crypt too.
	var places: Array = []
	for z in [-0.5, 2.5, 5.5, 8.3]:
		for x in [-8.3, -5.6, -2.9, 2.9, 5.6, 8.3]:
			places.append(Vector2(x, z))
	for z in [-4.0, -7.5]:
		for x in [-8.3, -6.0, 6.0, 8.3]:
			places.append(Vector2(x, z))
	for pl: Vector2 in places:
		if rng.randf() < 0.15:
			continue                                  # an empty grave
		var p: Vector3 = at.call(pl.x + rng.randf_range(-0.3, 0.3), pl.y + rng.randf_range(-0.25, 0.25))
		var n := _put(STONE, terrain, p, rng.randf_range(0.85, 1.3), yaw + rng.randf_range(-0.2, 0.2) + (PI if rng.randf() < 0.06 else 0.0), true, true)
		if n and rng.randf() < 0.3:
			# Leaning: tipped a little forward, back or to a side.
			n.rotate_object_local(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
			n.rotate_object_local(Vector3.FORWARD, rng.randf_range(-0.15, 0.15))
	# Dead trees in the back corners.
	if ResourceLoader.exists(TREE):
		for x in [-1.0, 1.0]:
			_put(TREE, terrain, at.call(x * (_w / 2 - 1.5), -_d / 2 + 1.5), rng.randf_range(6.5, 9.0), rng.randf() * TAU, true, false)
	_fence(terrain, center, basis)


func _put(path: String, terrain: Terrain, pos: Vector3, size: float, yaw: float, by_height: bool, collide: bool) -> Node3D:
	## (Gravestones block the way but not line of sight: Terrain.LOW_LAYER.)
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = load(path).instantiate()
	add_child(n)
	Placement.put_on_ground(n, terrain, pos, size, yaw, by_height, 0.08)
	if collide:
		Placement.add_box_collision(n, 0.8, Terrain.LOW_LAYER if path == STONE else 1)
	return n


## The wrought-iron fence: posts every 2 m, two rails, bars with spear tips between them, the
## gate open; one mesh following the ground, a collider per section.
func _fence(terrain: Terrain, center: Vector3, basis: Basis) -> void:
	if _iron == null:
		_iron = StandardMaterial3D.new()
		_iron.albedo_color = Color(0.07, 0.07, 0.08)
		_iron.metallic = 0.6
		_iron.roughness = 0.45
		_iron.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	body.collision_layer = Terrain.LOW_LAYER          # (iron bars: seen through, not walked through)
	add_child(body)
	var hw := _w / 2.0
	var hd := _d / 2.0
	var corners := [Vector2(-hw, hd), Vector2(-hw, -hd), Vector2(hw, -hd), Vector2(hw, hd), Vector2(-hw, hd)]
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[side + 1]
		var length := a.distance_to(b)
		var sections := ceili(length / 2.0)
		for i in sections:
			var p0 := a.lerp(b, float(i) / sections)
			var p1 := a.lerp(b, float(i + 1) / sections)
			# The gate: the front side (side 3, from right to left) is open in the middle.
			if side == 3 and absf((p0.x + p1.x) / 2.0) < GATE / 2.0:
				continue
			var w0 := _ground(terrain, center, basis, p0)
			var w1 := _ground(terrain, center, basis, p1)
			_box(st, w0 + Vector3(0, FENCE_H * 0.55, 0), Vector3(0.09, FENCE_H * 1.1, 0.09), 0.0)     # post
			_box(st, w0 + Vector3(0, FENCE_H * 1.12, 0), Vector3(0.14, 0.1, 0.14), PI / 4)            # post cap
			var dir := (w1 - w0)
			var flat_yaw := atan2(dir.x, dir.z)
			for h in [0.25, FENCE_H - 0.12]:
				var mid := (w0 + w1) / 2.0 + Vector3(0, h, 0)
				_box(st, mid, Vector3(0.04, 0.05, Vector2(dir.x, dir.z).length()), flat_yaw, dir.y)
			var bars := maxi(1, int(Vector2(dir.x, dir.z).length() / BAR))
			for k in range(1, bars):
				var bp := w0.lerp(w1, float(k) / bars)
				bp.y = _ground(terrain, center, basis, p0.lerp(p1, float(k) / bars)).y
				_box(st, bp + Vector3(0, FENCE_H * 0.5, 0), Vector3(0.025, FENCE_H, 0.025), 0.0)
				_box(st, bp + Vector3(0, FENCE_H + 0.05, 0), Vector3(0.05, 0.1, 0.05), PI / 4)   # spear tip
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(0.2, FENCE_H, Vector2(dir.x, dir.z).length())
			cs.shape = bs
			cs.position = (w0 + w1) / 2.0 + Vector3(0, FENCE_H / 2.0, 0)
			cs.rotation.y = flat_yaw
			body.add_child(cs)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _iron
	add_child(mi)


func _ground(terrain: Terrain, center: Vector3, basis: Basis, local: Vector2) -> Vector3:
	var p := center + basis * Vector3(local.x, 0, local.y)
	p.y = terrain.height_at(p.x, p.z) - 0.05
	return p


## An axis box of `size` at `pos`, turned by `yaw` and tilted along its length by `rise` m.
func _box(st: SurfaceTool, pos: Vector3, size: Vector3, yaw: float, rise := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	if rise != 0.0 and size.z > 0.001:
		b = b * Basis(Vector3.RIGHT, -atan2(rise, size.z))
	var h := size / 2.0
	var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	for i in 8:
		c[i] = pos + b * c[i]
	for f in [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]:
		st.add_vertex(c[f[0]])      # clockwise seen from outside: Godot's front (the other way
		st.add_vertex(c[f[1]])      # round every box was inside out, its near walls culled)
		st.add_vertex(c[f[2]])
		st.add_vertex(c[f[0]])
		st.add_vertex(c[f[2]])
		st.add_vertex(c[f[3]])
