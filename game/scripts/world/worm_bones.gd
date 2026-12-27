class_name WormBones
extends Node3D
## The sandworm's hunting ground (Sandworm.ground): what it left of something large, half sunk in the
## open sand. A warning to who sees it: walking in brings the worm.

const RIBS := 8


## Built with the zone (a worker thread): the bones each set on the ground as it lies.
func build(terrain: Terrain, rng: RandomNumberGenerator) -> void:
	name = "WormBones"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := position
	var y_at := func(p: Vector3) -> float:
		var q := base + Basis(Vector3.UP, rotation.y) * p
		return terrain.height_at(q.x, q.z) - base.y
	for i in RIBS:
		var z := (i - (RIBS - 1) * 0.5) * 1.45
		var big := (1.0 - 0.55 * pow(absf(i - 2.6) / 5.4, 1.6))
		for s: float in [-1.0, 1.0]:
			if rng.randf() < 0.14:
				continue                      # (gone)
			var tall := 3.3 * big * rng.randf_range(0.85, 1.08)
			var cut := 1.0 if rng.randf() < 0.75 else rng.randf_range(0.45, 0.7)      # (broken off)
			var lean := rng.randf_range(-0.25, 0.25)
			var pts: Array = []
			for k in 11:
				var u := k / 10.0 * cut
				var a := u * 2.0
				pts.append([Vector3(s * (1.9 * big * cos(a * 0.92) * (1.0 + 0.2 * sin(a))), sin(a * 0.85) * tall, z + lean * u * 2.0 + 0.25 * sin(a)), 0.15 * big * (1.0 - 0.7 * u)])
			var g: float = y_at.call(Vector3(pts[0][0].x, 0, z))
			for q: Array in pts:
				q[0].y += g - 0.45
			_bone(st, pts, rng)
		# The backbone's lumps between them, sunk in the sand.
		var at := Vector3(rng.randf_range(-0.12, 0.12), 0, z + 0.3)
		at.y = float(y_at.call(at)) + 0.02
		_bone(st, [[at + Vector3(0, -0.1, -0.42), 0.16], [at + Vector3(0, 0.06, -0.25), 0.36 * big], [at + Vector3(0, 0.06, 0.2), 0.34 * big], [at + Vector3(0, -0.1, 0.4), 0.14]], rng)
	# Scattered pieces round it.
	for i in 9:
		var a := rng.randf() * TAU
		var d := rng.randf_range(4.0, 9.0)
		var at := Vector3(sin(a) * d, 0, cos(a) * d)
		at.y = float(y_at.call(at)) + 0.03
		var way := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.05, 0.3), rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.3, 0.8)
		_bone(st, [[at - way, 0.13], [at - way * 0.75, 0.08], [at + way * 0.75, 0.075], [at + way, 0.12]], rng)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.79, 0.65)
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.85
	mi.material_override = m
	mi.visibility_range_end = 260.0
	add_child(mi)


## A bone through `pts` ([place, radius]).
static func _bone(st: SurfaceTool, pts: Array, rng: RandomNumberGenerator) -> void:
	const S := 7
	var shade := rng.randf_range(0.82, 1.0)
	var rings: Array = []
	for i in pts.size():
		var d: Vector3 = ((pts[mini(i + 1, pts.size() - 1)][0] as Vector3) - (pts[maxi(i - 1, 0)][0] as Vector3)).normalized()
		var x := d.cross(Vector3(0.2, 0.31, 0.93)).normalized()
		var y := d.cross(x)
		var ring: Array = []
		for j in S:
			var a := TAU * j / S
			ring.append((pts[i][0] as Vector3) + (x * cos(a) + y * sin(a)) * float(pts[i][1]))
		rings.append(ring)
	for i in rings.size() - 1:
		for j in S:
			var j1 := (j + 1) % S
			for q: Vector3 in [rings[i][j], rings[i][j1], rings[i + 1][j], rings[i][j1], rings[i + 1][j1], rings[i + 1][j]]:
				st.set_color(Color(shade, shade * 0.98, shade * 0.94))
				st.add_vertex(q)
	for e: int in [0, rings.size() - 1]:
		for j in S:
			var tri := [pts[e][0], rings[e][(j + 1) % S], rings[e][j]]
			if e > 0:
				tri = [pts[e][0], rings[e][j], rings[e][(j + 1) % S]]
			for q: Vector3 in tri:
				st.set_color(Color(shade * 0.8, shade * 0.75, shade * 0.66))
				st.add_vertex(q)
