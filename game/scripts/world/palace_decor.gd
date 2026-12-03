class_name PalaceDecor
extends CryptDecor
## The Sunken Palace (Dungeon, kind "sunken_palace"; design/dungeons.md): a djinn's palace under
## the dunes. Horseshoe arches across the corridors (red and cream voussoirs), brass lanterns
## hanging between them, sand pouring in through cracks in the vault onto heaps, glazed urns by
## the walls, a dry fountain in the hall. In every chamber three dark brass lamps on pedestals:
## walking up to one lights it, and each lit lamp binds the chamber's Efreet (Lamp-Bound: attack
## and defense lower), the gold hoard beside his chest.
##
## Arches, pedestals and heaps built here (the walls' own tiled stone for the piers); lamps,
## lanterns, urns, the fountain and the hoard are models (game_src/batch17.sh, batch18.sh).

const P := "palace/"
const RED := Color(0.62, 0.17, 0.1)
const CREAM := Color(0.88, 0.82, 0.68)
const SAND := Color(0.78, 0.63, 0.4)
const LAMPS := 3

var _body_lamps: Array = []
var _sand := SurfaceTool.new()      ## the sand heaps (their own material)


func build(p_dg: Dungeon, rng: RandomNumberGenerator) -> void:
	dg = p_dg
	_rng = rng
	_stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	_props.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sand.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in dg.torches:
		if not t is OmniLight3D:
			_taken.append([Vector2(t.position.x, t.position.z), 0.55])
	var hub: Vector2 = dg.plan.caves[0].c
	var f := dg._prop(P + "fountain", Vector3(hub.x, 0, hub.y), 3.0, _rng.randf() * TAU)
	if f == null:
		box(_stone, Transform3D(Basis(), Vector3(hub.x, 0, hub.y)), Vector3(0, 0.35, 0), Vector3(2.4, 0.7, 2.4))
	_collide_box(hub, 0.0, Vector3(2.4, 0.9, 2.4))
	_taken.append([hub, 1.7])
	spots.append(["fountain", Vector3(hub.x, 0, hub.y + 3.5), 0.0])
	facades += 1
	for bi in dg.plan.bosses.size():
		_chamber(bi, dg.plan.bosses[bi])
	for ti in dg.plan.tunnels.size():
		_corridor(ti)
	_heap_in_cave(hub, 0)
	_urns()
	_finish()
	if spots.any(func(sp): return sp[0] == "heap"):
		_sand.set_material(sand_material())
		var mi := MeshInstance3D.new()
		mi.mesh = _sand.commit()
		add_child(mi)


## The heaps' sand: the desert's ground texture laid on in world space (the terrain's scale), so
## they look like the dunes outside (a plain colour looked like clay).
static func sand_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/terrain/sand_ancient.png")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 2.2
	m.albedo_color = Color(1.3, 1.2, 1.05)    # (the texture is the dunes' in sunlight: under torches it read dark)
	m.roughness = 1.0
	m.metallic_specular = 0.2
	return m


func stone_material() -> Material:
	return Dungeon._material("wall", "palace")


# --- corridors ----------------------------------------------------------------------------------

## Arches across the corridor every 7-9 m, a lantern hanging between each two, a heap of sand
## under a crack in the vault somewhere along it.
func _corridor(ti: int) -> void:
	var pts: Array = Dungeon._densify(dg.plan.tunnels[ti].pts)
	var at := _rng.randf_range(4.0, 6.0) if ti == 0 else _rng.randf_range(3.0, 5.0)
	var last := -1.0
	var heap_at := _rng.randf_range(0.3, 0.75) * pts.size() if ti > 0 else -100.0
	while at < pts.size() - 3:
		var q: Vector2 = pts[int(at)]
		var ahead: Vector2 = (pts[mini(int(at) + 1, pts.size() - 1)] - q).normalized()
		if _arch_across(q, ahead):
			if last >= 0.0:
				var m: Vector2 = pts[int((last + at) * 0.5)]
				_lantern(m, int(at) % 2 == 0)
			last = at
		if absf(at - heap_at) < 4.0:
			var sd := Vector2(-ahead.y, ahead.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
			var hp: Vector2 = dg._near_wall(q + ahead * 3.5, sd, 1.1)
			if not _blocked(hp, 1.0):
				_sand_heap(hp, _rng.randf_range(1.1, 1.5))
			heap_at = -100.0
		at += _rng.randf_range(7.0, 9.0)


func _arch_across(q: Vector2, ahead: Vector2) -> bool:
	var across := Vector2(-ahead.y, ahead.x)
	var pl = _wall_at(q, across, 4.0)
	var pr = _wall_at(q, -across, 4.0)
	if pl == null or pr == null or _blocked(q, 1.5):
		return false
	var mid: Vector2 = (pl + pr) * 0.5
	var half: float = (pl as Vector2).distance_to(pr) * 0.5
	if half < 1.6 or half > 3.0:
		return false
	var yaw := atan2(ahead.x, ahead.y)                 # local +Z along the corridor
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, 0, mid.y))
	var r := half - 0.6
	arch(_stone, _props, xf, half + 0.4, r, 2.55, Dungeon.WALL_H + 1.4, 0.55)
	var y0 := 2.55 - r * sin(deg_to_rad(25.0))
	for s in [-1.0, 1.0]:
		var jx := (r * cos(deg_to_rad(25.0)) + half + 0.4) * 0.5
		var w3: Vector3 = xf * Vector3(s * jx, 0, 0)
		_collide_box(Vector2(w3.x, w3.z), yaw, Vector3(half + 0.4 - r * cos(deg_to_rad(25.0)), y0 + 0.5, 0.55))
	_taken.append([mid, 1.2])
	spots.append(["arch", Vector3(mid.x, 0, mid.y), yaw])
	facades += 1
	return true


## A horseshoe arch in a wall (local: x across, y up, z through it; the wall `depth` thick from
## -half_w to half_w and up to `top`): the opening a circle of r round (0, cy) carried on round
## below its middle (the horseshoe) and straight down from 25 degrees below it; piers of `stone`
## (the walls' tiles show on them), the voussoirs in red and cream, the plaster above.
static func arch(stone: SurfaceTool, props: SurfaceTool, xf: Transform3D, half_w: float, r: float, cy: float, top: float, depth: float) -> void:
	var a0 := deg_to_rad(-25.0)
	var y0 := cy + r * sin(a0)
	var x0 := r * cos(a0)
	var dz := depth * 0.5
	for s in [-1.0, 1.0]:
		box(stone, xf, Vector3(s * (x0 + half_w) * 0.5, y0 * 0.5, 0), Vector3(half_w - x0, y0, depth))
	var n := 24
	var band := 0.42
	var prev := []
	for i in n + 1:
		var a := lerpf(a0, PI - a0, float(i) / n)
		var d := Vector2(cos(a), sin(a))
		var pin := Vector2(0, cy) + d * r
		var pband := Vector2(0, cy) + d * (r + band)
		var tx := half_w / maxf(absf(d.x), 1e-4)
		var ty := (top - cy) / d.y if d.y > 1e-4 else 1e9
		var pout := Vector2(0, cy) + d * minf(tx, ty)
		var cur := [pin, pband, pout]
		if i > 0:
			var col := RED if i % 2 == 0 else CREAM
			for sz in [-1.0, 1.0]:
				var nz := (xf.basis * Vector3(0, 0, sz)).normalized()
				var v := func(p2: Vector2) -> Vector3: return xf * Vector3(p2.x, p2.y, sz * dz)
				_tri(props, v.call(prev[0]), v.call(cur[0]), v.call(cur[1]), nz, nz, nz, col)
				_tri(props, v.call(prev[0]), v.call(cur[1]), v.call(prev[1]), nz, nz, nz, col)
				_tri(stone, v.call(prev[1]), v.call(cur[1]), v.call(cur[2]), nz, nz, nz, null)
				_tri(stone, v.call(prev[1]), v.call(cur[2]), v.call(prev[2]), nz, nz, nz, null)
			# The soffit (the opening's underside), cream.
			var na := (xf.basis * Vector3(-(prev[0] as Vector2).x, cy - (prev[0] as Vector2).y, 0)).normalized()
			var p0f: Vector3 = xf * Vector3(prev[0].x, prev[0].y, dz)
			var p0b: Vector3 = xf * Vector3(prev[0].x, prev[0].y, -dz)
			var p1f: Vector3 = xf * Vector3(cur[0].x, cur[0].y, dz)
			var p1b: Vector3 = xf * Vector3(cur[0].x, cur[0].y, -dz)
			_tri(props, p0f, p1f, p1b, na, na, na, CREAM.darkened(0.15))
			_tri(props, p0f, p1b, p0b, na, na, na, CREAM.darkened(0.15))
		prev = cur


## A brass lantern hanging on a chain from the vault over q; `light`: with its own light.
func _lantern(q: Vector2, light: bool) -> void:
	var d: float = dg.sdf(q)
	var top: float = dg._ceil_y(q, d)
	var y := 3.1
	var n := dg._prop(P + "lantern", Vector3(q.x, y, q.y), 0.55, _rng.randf() * TAU, false, true)
	box(_props, Transform3D(Basis(), Vector3(q.x, 0, q.y)), Vector3(0, (y + 0.5 + top) * 0.5, 0), Vector3(0.025, top - y - 0.5, 0.025), Color(0.25, 0.2, 0.12))
	if n:
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.72, 0.4)
		glow.light_energy = 1.5 if light else 0.5
		glow.omni_range = 7.0 if light else 2.0
		glow.position = Vector3(q.x, y + 0.25, q.y)
		dg.add_child(glow)


## A heap of sand under a crack in the vault, sand still pouring onto it.
func _sand_heap(p: Vector2, r: float) -> void:
	var y: float = dg._floor_y(p, dg.sdf(p)) - 0.05
	var h := r * 0.55
	heap(_sand, Vector3(p.x, y, p.y), r, h)
	var top: float = dg._ceil_y(p, dg.sdf(p))
	var s := CPUParticles3D.new()
	s.amount = 60
	s.lifetime = (top - h) / 4.0
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	s.emission_sphere_radius = 0.08
	s.direction = Vector3.DOWN
	s.spread = 3.0
	s.initial_velocity_min = 2.5
	s.initial_velocity_max = 3.0
	s.gravity = Vector3(0, -2.0, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.35)
	var m := StandardMaterial3D.new()
	m.albedo_color = SAND
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.roughness = 1.0
	q.material = m
	s.mesh = q
	s.position = Vector3(p.x, top - 0.1, p.y)
	dg.add_child(s)
	_taken.append([p, r])
	spots.append(["heap", Vector3(p.x, 0, p.y), 0.0])
	facades += 1


## A smooth bell rising from 0 at u = 1 to 1 at u = 0, flat at both ends.
static func bell(u: float) -> float:
	if u >= 1.0:
		return 0.0
	var k := 1.0 - u * u
	return k * k


## A mound of sand (base centre, radius r, height h): a smooth bell, a little uneven, in SAND;
## 40 around, 12 rings, normals from its shape.
static func heap(st: SurfaceTool, base: Vector3, r: float, h: float) -> void:
	var n := 40
	var rings := 12
	var pt := func(t: float, a: float) -> Vector3:
		var rr := r * t * (1.0 + 0.08 * sin(a * 3.0 + base.x) + 0.04 * sin(a * 5.0 + base.z))
		return base + Vector3(cos(a) * rr, h * bell(t) * (1.0 + 0.05 * sin(a * 2.0 + base.z)), sin(a) * rr)
	var grid := []
	var nrm := []
	for ri in rings + 1:
		var t := float(ri) / rings
		var row := []
		var nrow := []
		for i in n:
			var a := TAU * i / n
			var p: Vector3 = pt.call(t, a)
			row.append(p)
			var dt: Vector3 = pt.call(minf(t + 0.02, 1.0), a) - pt.call(maxf(t - 0.02, 0.0), a)
			var da: Vector3 = pt.call(maxf(t, 0.05), a + 0.02) - pt.call(maxf(t, 0.05), a - 0.02)
			var nn := dt.cross(da).normalized()
			if nn.y < 0.0:
				nn = -nn
			nrow.append(Vector3.UP if ri == 0 else nn)
		grid.append(row)
		nrm.append(nrow)
	for ri in rings:
		for i in n:
			var k := (i + 1) % n
			var a0: Vector3 = grid[ri][i]
			var a1: Vector3 = grid[ri][k]
			var b0: Vector3 = grid[ri + 1][i]
			var b1: Vector3 = grid[ri + 1][k]
			if ri > 0:
				_tri(st, a0, a1, b1, nrm[ri][i], nrm[ri][k], nrm[ri + 1][k], SAND)
			_tri(st, a0, b1, b0, nrm[ri][i], nrm[ri + 1][k], nrm[ri + 1][i], SAND)


func _heap_in_cave(c: Vector2, ci: int) -> void:
	for k in 8:
		var a := _rng.randf() * TAU
		var p: Vector2 = dg._near_wall(c, Vector2(cos(a), sin(a)), 1.4)
		if not _blocked(p, 1.3):
			_sand_heap(p, _rng.randf_range(1.3, 1.7))
			return


## Glazed urns by the walls of the caves, now and then along the corridors.
func _urns() -> void:
	for ci in dg.plan.caves.size():
		var c: Dictionary = dg.plan.caves[ci]
		for k in 3:
			var a := _rng.randf() * TAU
			var p: Vector2 = dg._near_wall(c.c, Vector2(cos(a), sin(a)), 0.5)
			if not _blocked(p, 0.5):
				if dg._prop(P + "urn", Vector3(p.x, 0, p.y), _rng.randf_range(0.8, 1.1), _rng.randf() * TAU, false, true):
					_collide_box(p, 0.0, Vector3(0.5, 1.0, 0.5))
				_taken.append([p, 0.5])
	for ti in range(1, dg.plan.tunnels.size()):
		var pts: Array = Dungeon._densify(dg.plan.tunnels[ti].pts)
		var at := _rng.randf_range(5.0, 9.0)
		while at < pts.size() - 3:
			var q: Vector2 = pts[int(at)]
			var ahead: Vector2 = (pts[mini(int(at) + 1, pts.size() - 1)] - q).normalized()
			var p: Vector2 = dg._near_wall(q, Vector2(-ahead.y, ahead.x) * (1.0 if _rng.randf() < 0.5 else -1.0), 0.45)
			if not _blocked(p, 0.6):
				dg._prop(P + "urn", Vector3(p.x, 0, p.y), _rng.randf_range(0.7, 1.0), _rng.randf() * TAU, false, true)
				_taken.append([p, 0.5])
			at += _rng.randf_range(6.0, 10.0)


# --- the Efreet's chamber ----------------------------------------------------------------------

## The chest at the far side (Dungeon), the hoard beside it, LAMPS dark lamps on pedestals round
## the chamber.
func _chamber(bi: int, c: Dictionary) -> void:
	var dir: Vector2 = c.dir
	var chest: Vector2 = c.c + dir * (Dungeon.BOSS_R - 2.3)
	_taken.append([chest, 1.3])
	spots.append(["chest", Vector3(c.c.x, 0, c.c.y), atan2(-dir.x, -dir.y)])
	var side := Vector2(-dir.y, dir.x)
	var hp: Vector2 = chest + side * 1.5 - dir * 0.6
	if dg._prop("tomb/hoard", Vector3(hp.x, 0, hp.y), 1.2, _rng.randf() * TAU):
		_taken.append([hp, 0.8])
	for k in LAMPS:
		var a := deg_to_rad([70.0, -70.0, 145.0][k])
		var d := dir.rotated(a)
		var p: Vector2 = c.c + d * (Dungeon.BOSS_R - 1.6)
		if dg.sdf(p) > -0.6:
			p = dg._near_wall(c.c, d, 0.9)
		var xf := Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), Vector3(p.x, 0, p.y))
		box(_stone, xf, Vector3(0, 0.45, 0), Vector3(0.55, 0.9, 0.55))
		box(_props, xf, Vector3(0, 0.92, 0), Vector3(0.65, 0.06, 0.65), Color(0.6, 0.46, 0.2))
		_collide_box(p, xf.basis.get_euler().y, Vector3(0.6, 1.0, 0.6))
		var lamp := PalaceLamp.new()
		lamp.dg = dg
		lamp.boss_index = bi
		dg.add_child(lamp)
		lamp.position = Vector3(p.x, 0.95, p.y)
		lamp.rotation.y = xf.basis.get_euler().y
		var m := dg._prop(P + "lamp", Vector3.ZERO, 0.45, 0.0)
		if m:
			m.get_parent().remove_child(m)
			lamp.add_child(m)
			var box2 := Placement._aabb(m)
			m.position = Vector3(-box2.get_center().x * m.scale.x, -box2.position.y * m.scale.y, -box2.get_center().z * m.scale.z)
			lamp.top = box2.end.y * m.scale.y - box2.position.y * m.scale.y
		_taken.append([p, 0.7])
		spots.append(["lamp", Vector3(p.x, 0, p.y), atan2(-d.x, -d.y)])


## A brass lamp in an Efreet's chamber: dark until the hero walks up to it; lit, it binds the
## chamber's Efreet a little more (Lamp-Bound).
class PalaceLamp extends Node3D:
	const REACH := 1.8
	var dg: Dungeon
	var boss_index := 0
	var lit := false
	var top := 0.25

	func _physics_process(_dt: float) -> void:
		if lit or dg == null or World.dungeon != dg:
			return
		var p := World.player
		if p == null or p.stats.dead:
			return
		var d := p.global_position - global_position
		if Vector2(d.x, d.z).length() > REACH or absf(d.y) > 2.5:
			return
		light()

	func light() -> void:
		lit = true
		var f := DungeonEntrance.flames(0.35)
		f.position = Vector3(0, top + 0.02, 0)
		add_child(f)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.35)
		l.light_energy = 1.6
		l.omni_range = 5.0
		l.position.y = top + 0.4
		add_child(l)
		Audio.sfx("crit", -10.0)
		var n := 0
		for c in dg.get_children():
			if c is PalaceLamp and c.boss_index == boss_index and c.lit:
				n += 1
		var boss: Enemy = dg.bosses[boss_index] if boss_index < dg.bosses.size() else null
		if boss and is_instance_valid(boss) and not boss.stats.dead:
			boss.stats.add_buff("lamp_bound", 3600.0, {"attack": pow(0.82, n), "defense": pow(0.85, n)})
			World.player.message.emit("A lamp flares up: %s is bound a little more (%d/%d)." % [boss.champion, n, PalaceDecor.LAMPS])
		else:
			World.player.message.emit("A lamp flares up (%d/%d)." % [n, PalaceDecor.LAMPS])
