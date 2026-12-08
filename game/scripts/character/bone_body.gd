class_name BoneBody
## A skeleton of bones for the base body's rig (the Skeleton Warrior): skull aside (worn as a
## head model), every bone built here from tubes and lumps in the body's rest space and skinned
## rigidly to its bone, so it walks and fights with the body's own animations. One mesh, built
## once and shared.

static var _mesh: ArrayMesh
static var _lock := Mutex.new()

const SIDES := 7
const IVORY := Color(0.8, 0.74, 0.6)


## The bone mesh for this skeleton and skin (the base body's), cached.
static func mesh_for(skel: Skeleton3D, skin: Skin) -> ArrayMesh:
	_lock.lock()
	if _mesh == null:
		_mesh = _build(skel, skin)
	_lock.unlock()
	return _mesh


static var _st: SurfaceTool
static var _bind := {}          ## bone name -> the skin's bind index
static var _rng := RandomNumberGenerator.new()


static func _build(skel: Skeleton3D, skin: Skin) -> ArrayMesh:
	_bind.clear()
	for i in skin.get_bind_count():
		var nm := String(skin.get_bind_name(i))
		if nm.is_empty() and skin.get_bind_bone(i) >= 0:
			nm = skel.get_bone_name(skin.get_bind_bone(i))
		_bind[nm] = i
	_rng.seed = 1234
	_st = SurfaceTool.new()
	_st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := func(b: String) -> Vector3: return skel.get_bone_global_rest(skel.find_bone(b)).origin
	# Spine: vertebrae up the back, the lumbar ones big, the neck's small.
	var spine := [["Hips", 0.95], ["Spine", 1.064], ["Chest", 1.212], ["UpperChest", 1.35], ["Neck", 1.535], ["Head", 1.6]]
	var y := 0.95
	while y < 1.59:
		var bone := "Hips"
		for s in spine:
			if y >= float(s[1]):
				bone = s[0]
		var t := inverse_lerp(0.95, 1.6, y)
		var z: float = lerpf(-0.045, -0.075, smoothstep(0.0, 0.35, t)) if t < 0.6 else lerpf(-0.075, -0.03, smoothstep(0.6, 1.0, t))
		var r := lerpf(0.026, 0.014, t)
		_lump(Vector3(0, y, z), Vector3(r, r * 0.55, r * 0.8), Basis(), bone)
		_lump(Vector3(0, y - 0.005, z - r * 1.1), Vector3(0.006, 0.01, r * 0.6), Basis(Vector3.RIGHT, 0.5), bone)
		y += lerpf(0.04, 0.026, t)
	# Ribcage: seven pairs curving round from the spine to the breastbone, sloping down to the
	# front, the lowest two floating.
	var widths := [0.075, 0.1, 0.118, 0.126, 0.128, 0.122, 0.11]
	for i in widths.size():
		var yb := 1.45 - i * 0.042
		var wx: float = widths[i]
		var zb := -0.068
		var zf := 0.075 + 0.012 * sin(PI * i / 7.0)
		var end := 0.88 if i < 5 else 0.62
		for sgn in [-1.0, 1.0]:
			var pts: Array[Vector3] = []
			var rad: Array[float] = []
			for k in 10:
				var th := lerpf(0.08, end, k / 9.0) * PI
				pts.append(Vector3(sgn * wx * sin(th), yb - 0.08 * (th / PI), lerpf(zb, zf, (1.0 - cos(th)) * 0.5)))
				rad.append(0.0085)
			_sweep(pts, rad, "UpperChest" if i < 4 else "Chest", Vector2(1.0, 0.55))
	_lump(Vector3(0, 1.33, 0.083), Vector3(0.02, 0.1, 0.01), Basis(Vector3.RIGHT, -0.12), "UpperChest")
	# Collarbones, shoulder blades.
	for sgn in [-1.0, 1.0]:
		var side := "Left" if sgn > 0 else "Right"
		var ua: Vector3 = p.call(side + "UpperArm")
		_sweep([Vector3(sgn * 0.02, 1.445, 0.07), Vector3(sgn * 0.09, 1.46, 0.045), ua + Vector3(0, 0.01, 0.0)] as Array[Vector3],
				[0.009, 0.008, 0.01] as Array[float], side + "Shoulder")
		_lump(Vector3(sgn * 0.1, 1.38, -0.088), Vector3(0.048, 0.062, 0.008), Basis(Vector3.UP, sgn * 0.35), side + "Shoulder")
	# Pelvis: the hip bones' wings, the sacrum, the ring in front.
	for sgn in [-1.0, 1.0]:
		var b := Basis(Vector3.UP, sgn * 0.9) * Basis(Vector3.FORWARD, sgn * 0.35)
		_lump(Vector3(sgn * 0.09, 0.975, -0.025), Vector3(0.007, 0.06, 0.042), b, "Hips")
		_sweep([Vector3(sgn * 0.1, 0.93, -0.03), Vector3(sgn * 0.085, 0.885, 0.02), Vector3(sgn * 0.02, 0.87, 0.055)] as Array[Vector3],
				[0.016, 0.013, 0.011] as Array[float], "Hips")
	_lump(Vector3(0, 0.935, -0.06), Vector3(0.036, 0.05, 0.014), Basis(Vector3.RIGHT, 0.3), "Hips")
	for sgn in [-1.0, 1.0]:
		var side := "Left" if sgn > 0 else "Right"
		# Legs: the thigh bone (its head in the hip socket), the shin's two, a kneecap.
		var hip: Vector3 = p.call(side + "UpperLeg")
		var knee: Vector3 = p.call(side + "LowerLeg")
		var ankle: Vector3 = p.call(side + "Foot")
		var toes: Vector3 = p.call(side + "Toes")
		_lump(Vector3(sgn * 0.08, 0.905, hip.z), Vector3.ONE * 0.024, Basis(), side + "UpperLeg")
		_bone([Vector3(sgn * 0.08, 0.905, hip.z), hip + Vector3(sgn * 0.035, -0.04, 0), knee + Vector3(0, 0.03, 0)] as Array[Vector3],
				0.019, 0.032, side + "UpperLeg")
		_lump(knee + Vector3(0, 0.0, 0.04), Vector3(0.02, 0.024, 0.01), Basis(), side + "LowerLeg")
		var out := Vector3(sgn, 0, 0)
		_bone([knee + Vector3(0, -0.02, 0.005), ankle + Vector3(0, 0.03, 0.005)] as Array[Vector3], 0.016, 0.028, side + "LowerLeg")
		_bone([knee + out * 0.03 + Vector3(0, -0.035, -0.01), ankle + out * 0.03 + Vector3(0, 0.02, -0.01)] as Array[Vector3], 0.008, 0.014, side + "LowerLeg")
		# Feet: the heel, five long bones fanning to the toes, the toes.
		_lump(Vector3(ankle.x, 0.045, ankle.z - 0.035), Vector3(0.022, 0.026, 0.04), Basis(), side + "Foot")
		_lump(Vector3(ankle.x, 0.075, ankle.z + 0.01), Vector3(0.026, 0.02, 0.03), Basis(), side + "Foot")
		for k in 5:
			var dx: float = (k - 2) * 0.011 * sgn
			var a := Vector3(ankle.x + dx * 0.8, 0.065, ankle.z + 0.035)
			var b := Vector3(toes.x + dx * 1.6, 0.022, toes.z + 0.005)
			_bone([a, b] as Array[Vector3], 0.0055 if k > 0 else 0.008, 0.009, side + "Foot")
			_bone([b + Vector3(0, 0, 0.012), b + Vector3(0, -0.006, 0.045 - abs(k - 1) * 0.004)] as Array[Vector3], 0.0045, 0.0065, side + "Toes")
		# Arms: the upper arm bone (its head under the shoulder), the forearm's two, the hand.
		var sh: Vector3 = p.call(side + "UpperArm")
		var el: Vector3 = p.call(side + "LowerArm")
		var wr: Vector3 = p.call(side + "Hand")
		_lump(sh + Vector3(sgn * 0.005, -0.005, 0), Vector3.ONE * 0.025, Basis(), side + "UpperArm")
		_bone([sh + (el - sh) * 0.06, el + (sh - el).normalized() * 0.015] as Array[Vector3], 0.015, 0.024, side + "UpperArm")
		var fd := (wr - el).normalized()
		var spread := (Vector3(0, 0, 1) - fd * fd.z).normalized()
		_bone([el + spread * 0.012, wr + spread * 0.014] as Array[Vector3], 0.0085, 0.016, side + "LowerArm")
		_bone([el - spread * 0.012 - fd * 0.015, wr - spread * 0.01] as Array[Vector3], 0.008, 0.013, side + "LowerArm")
		_lump(wr + fd * 0.015, Vector3(0.016, 0.014, 0.024), Basis(), side + "Hand")
		var inward := -out
		for k in 4:
			var off := spread * ((k - 1.5) * 0.013)
			var m0 := wr + fd * 0.025 + off * 0.8
			var m1 := wr + fd * 0.085 + off
			_bone([m0, m1] as Array[Vector3], 0.0055, 0.0075, side + "Hand")
			var flen: float = 0.07 - abs(k - 1.2) * 0.01
			var f1: Vector3 = m1 + fd * flen * 0.55 + inward * 0.008
			var f2: Vector3 = f1 + fd * flen * 0.4 + inward * 0.018
			_bone([m1 + fd * 0.006, f1, f2] as Array[Vector3], 0.0045, 0.0055, side + "Hand")
		var t0 := wr + fd * 0.025 + spread * 0.025
		var t1 := t0 + fd * 0.035 + spread * 0.02 + inward * 0.01
		_bone([t0, t1, t1 + fd * 0.035 + inward * 0.012] as Array[Vector3], 0.006, 0.007, side + "Hand")
	_st.index()
	_st.generate_normals()
	var m := _st.commit()
	_st = null
	return m


## A long bone along a polyline: a shaft of radius r with knobbed ends of radius knob.
static func _bone(pts: Array[Vector3], r: float, knob: float, bone: String) -> void:
	var a: Vector3 = pts[0]
	var b: Vector3 = pts[pts.size() - 1]
	var d0 := (pts[1] - a).normalized()
	var d1 := (b - pts[pts.size() - 2]).normalized()
	var line: Array[Vector3] = [a - d0 * knob * 0.9, a - d0 * knob * 0.55, a, a + d0 * knob * 0.7]
	var rad: Array[float] = [knob * 0.35, knob * 0.85, knob, r * 1.15]
	for i in range(1, pts.size() - 1):
		line.append(pts[i])
		rad.append(r)
	line.append_array([b - d1 * knob * 0.7, b, b + d1 * knob * 0.55, b + d1 * knob * 0.9])
	rad.append_array([r * 1.15, knob, knob * 0.85, knob * 0.35])
	_sweep(line, rad, bone)


## A tube along the points (radius per point; flat: its section's x and y scale), closed at
## the ends.
static func _sweep(pts: Array[Vector3], rad: Array[float], bone: String, flat := Vector2.ONE) -> void:
	var col := _shade()
	var rings := []
	var prev_n := Vector3.ZERO
	for i in pts.size():
		var t: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var n := prev_n
		if n == Vector3.ZERO or abs(n.dot(t)) > 0.95:
			n = Vector3.UP if abs(t.y) < 0.9 else Vector3.FORWARD
		n = (n - t * n.dot(t)).normalized()
		prev_n = n
		var bn := t.cross(n)
		var ring := []
		for k in SIDES:
			var ang := TAU * k / SIDES
			ring.append(pts[i] + (n * cos(ang) * flat.x + bn * sin(ang) * flat.y) * rad[i])
		rings.append(ring)
	for i in pts.size() - 1:
		for k in SIDES:
			var k2 := (k + 1) % SIDES
			_tri(rings[i][k], rings[i + 1][k], rings[i + 1][k2], bone, col)
			_tri(rings[i][k], rings[i + 1][k2], rings[i][k2], bone, col)
	for k in range(1, SIDES - 1):
		_tri(rings[0][0], rings[0][k + 1], rings[0][k], bone, col)
		var e: Array = rings[pts.size() - 1]
		_tri(e[0], e[k], e[k + 1], bone, col)


## An ellipsoid lump (radii along the basis' axes).
static func _lump(c: Vector3, r: Vector3, b: Basis, bone: String) -> void:
	var col := _shade()
	var la := 6
	var lo := 9
	var pt := func(i: int, j: int) -> Vector3:
		var th := PI * i / la
		var ph := TAU * j / lo
		return c + b * Vector3(sin(th) * cos(ph) * r.x, cos(th) * r.y, sin(th) * sin(ph) * r.z)
	for i in la:
		for j in lo:
			var a: Vector3 = pt.call(i, j)
			var bb: Vector3 = pt.call(i + 1, j)
			var cc: Vector3 = pt.call(i + 1, j + 1)
			var d: Vector3 = pt.call(i, j + 1)
			_tri(a, d, cc, bone, col)
			_tri(a, cc, bb, bone, col)


## Each piece a little lighter or darker, yellower or greyer: old bones, not one plastic white.
static func _shade() -> Color:
	var v := _rng.randf_range(0.78, 1.05)
	return Color(IVORY.r * v, IVORY.g * v * _rng.randf_range(0.97, 1.02), IVORY.b * v * _rng.randf_range(0.9, 1.04))


static func _tri(a: Vector3, b: Vector3, c: Vector3, bone: String, col: Color) -> void:
	var bi: int = _bind.get(bone, 0)
	for v in [a, b, c]:
		_st.set_color(col)
		_st.set_bones(PackedInt32Array([bi, 0, 0, 0]))
		_st.set_weights(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
		_st.add_vertex(v)
