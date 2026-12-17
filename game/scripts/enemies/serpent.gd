class_name Serpent
extends Node3D
## A long snake built in code (the cobra and the sand snake: gen3d only ever made coiled ones,
## and a coil can't slither): a tube along a spine of points in scaled skin (shaders/serpent:
## keeled scales, belly plates, the pattern), and a head of its own: wide at the jaws, a flat
## crown, brows over slit-pupilled eyes, nostrils at the snout, a dark stripe back from the eye,
## a lower jaw that drops open on a strike (fangs) and a forked tongue flicking out now and then.
## Moving, the body lies out straight behind and a wave runs down it from the neck (it
## slithers); standing, it rears up and sways; striking, the head lunges. The spine is worked
## out and the tube rebuilt every frame (Enemy._animate calls animate()). Built facing +Z, like
## the generated creatures (Enemy turns it round).

const N := 44                      ## spine points, head to tail
const LENGTH := 2.8
const RADIUS := 0.12               ## the body at its thickest
const SIDES := 16
const BAND := Color(0.5, 0.38, 0.22)
const DARK := Color(0.2, 0.14, 0.08)
const BELLY := Color(0.74, 0.65, 0.46)
const ROWS := 20.0                 ## scales round the body (shaders/serpent)

## The head (m, its own frame: +Z forward from the neck, y 0 at the neck's middle).
const HEAD_BACK := -0.04           ## where it starts, inside the neck
const HEAD_LEN := 0.28
const MOUTH := -0.008              ## the line of the lips
const HEAD_RINGS := 30
const HEAD_SEGS := 14              ## per half (upper and jaw)

var dead := false
var _limp := 0.0          ## dying: 0 .. 1, the neck sinking until the head lies on the ground
## The look (set before it is added): the cobra's by default; the sand snake is pale and sandy
## with dark saddles (pattern 1) and slit pupils, without a hood, and rears only a little.
var band := BAND
var dark_band := DARK
var belly := BELLY
var hooded := true
var pattern := 0
var slit := false
var rear_height := 0.38            ## m the head rises over its body, reared up (cobra)
var _phase := 0.0
var _slither := 0.0                ## 0 still .. 1 moving (eased)
var _rear := 1.0                   ## 0 low .. 1 reared up (eased)
var _lunge := 0.0                  ## 0..1 strike in progress
var _mesh := ArrayMesh.new()
var _body: MeshInstance3D
var _head: Node3D
var _jaw: Node3D
var _fangs: Array[MeshInstance3D] = []
var _tongue: Node3D
var _tongue_next := 0.0
var _tongue_t := -1.0              ## s into a flick (-1: in)
var _hood: Array[MeshInstance3D] = []
var _mat: ShaderMaterial
var _spine := PackedVector3Array()
var _rows := PackedFloat32Array()  ## scale rows from the head at each spine point (fixed)
var _seed := randf() * 10.0


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/serpent.gdshader")
	_mat.set_shader_parameter("band_c", band)
	_mat.set_shader_parameter("dark_c", dark_band)
	_mat.set_shader_parameter("belly_c", belly)
	_mat.set_shader_parameter("pattern", pattern)
	_mat.set_shader_parameter("rows", ROWS)
	_body = MeshInstance3D.new()
	_body.mesh = _mesh
	_body.material_override = _mat
	add_child(_body)
	# Scale rows along the body: each as long as a scale is wide there (they shrink to the tail).
	_rows.resize(N)
	var acc := 0.0
	for i in N:
		_rows[i] = acc
		var s := (i + 0.5) / (N - 1)
		acc += (LENGTH / (N - 1)) / (TAU * RADIUS * _taper(s) / ROWS * 1.15)
	_build_head()
	# The hood: one upright fan behind the head, facing forward.
	var flap := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.5
	fm.height = 1.0
	flap.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = band
	flap.visible = hooded
	fmat.roughness = 0.6
	flap.material_override = fmat
	add_child(flap)
	_hood.append(flap)
	_spine.resize(N)
	_tongue_next = randf_range(1.0, 4.0)
	animate(0.0, 0.0, 0.0, 0.0)          # its shape from the start (before the first frame's)


## One frame: `speed` m/s on the ground, `lunge` 0..1 (a strike), `flinch` 0..1 (hit).
func animate(dt: float, speed: float, lunge: float, flinch: float) -> void:
	var moving := speed > 0.1 and not dead
	_slither = move_toward(_slither, 1.0 if moving else 0.0, dt * 3.0)
	_rear = move_toward(_rear, 0.0 if dead else (0.35 if moving else 1.0), dt * 2.0)
	_limp = move_toward(_limp, 1.0 if dead else 0.0, dt * 1.5)
	_lunge = lunge
	_phase += dt * (2.0 + speed * 2.4) if not dead else 0.0
	_build_spine(flinch)
	_build_mesh()
	_mouth(dt)


func _build_spine(flinch: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var rise := (0.22 + rear_height * _rear) * (1.0 - _limp)            # the head's height (dead: on the ground)
	var neck := 0.24                           # the raised part (share of the length)
	var strike := sin(_lunge * PI)
	for i in N:
		var s := float(i) / (N - 1)            # 0 head .. 1 tail
		var z := LENGTH * (0.38 - s) + strike * 0.45 * maxf(0.0, 1.0 - s / neck) - flinch * 0.1
		# The wave: grows from the neck back, runs toward the tail; still, a slow sway of the
		# raised neck and a lazy S in the body.
		# (moving: a shallow wave, the tail lying out behind; a deep one read as a coil)
		var amp := lerpf(0.06, 0.11, _slither) * smoothstep(0.05, 0.45, s) * (1.0 - 0.4 * s * _slither)
		var x := amp * sin(_phase * 2.2 - s * 6.0)
		x += (1.0 - _slither) * 0.06 * sin(t * 1.3 + _seed) * (1.0 - s)
		if dead:
			x = 0.12 * sin(s * 7.0)
		var y := RADIUS * _taper(s)
		if s < neck:
			var k := 1.0 - s / neck
			y += rise * k * k * (3.0 - 2.0 * k) * (1.0 - strike * 0.3)
			z -= (1.0 - _slither) * 0.25 * k * _rear          # reared: the neck stands up over the coil
		_spine[i] = Vector3(x, y, z)


## The body's thickness along it: a slim neck (the head wider than it), thickest a third back,
## a fine tail.
func _taper(s: float) -> float:
	if s < 0.08:
		return lerpf(0.42, 0.7, smoothstep(0.0, 0.08, s))
	if s < 0.35:
		return lerpf(0.7, 1.0, (s - 0.08) / 0.27)
	return lerpf(1.0, 0.1, pow((s - 0.35) / 0.65, 1.4))


func _build_mesh() -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in N:
		var s := float(i) / (N - 1)
		var p := _spine[i]
		var tan := (_spine[maxi(i - 1, 0)] - _spine[mini(i + 1, N - 1)]).normalized()     # toward the head
		var side := Vector3.UP.cross(tan).normalized()
		if side.length() < 0.5:
			side = Vector3.RIGHT
		var up := tan.cross(side).normalized()
		var r := RADIUS * _taper(s)
		for k in SIDES:
			var a := TAU * k / SIDES
			var n := (side * cos(a) + up * sin(a))
			n = Vector3(n.x, n.y * 0.85, n.z)        # a little flatter than round
			# (and a flat belly: what faces down pressed in a little)
			var flat := 1.0 - 0.12 * maxf(0.0, -sin(a))
			verts.append(p + n * r * flat)
			norms.append(n.normalized())
			uvs.append(Vector2(sin(a), _rows[i]))
			uv2s.append(Vector2(cos(a), s * LENGTH))
			cols.append(Color(0, 0, 0, 0))
	for i in N - 1:
		for k in SIDES:
			var a := i * SIDES + k
			var b := i * SIDES + (k + 1) % SIDES
			var c := a + SIDES
			var d := b + SIDES
			idx.append_array([a, c, b, b, c, d])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_TEX_UV2] = uv2s
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# The head on the front of the neck, looking along it (level).
	var fwd := (_spine[0] - _spine[2]).normalized()
	_head.position = _spine[0]
	_head.basis = Basis.looking_at(-fwd.slide(Vector3.UP).normalized() if absf(fwd.y) < 0.95 else Vector3.BACK, Vector3.UP)
	# The hood: an upright fan round the neck just behind the head, facing the way the head
	# looks (level), spread wider when reared up.
	var look := Vector3(fwd.x, 0, fwd.z)
	if look.length() < 0.1:
		look = Vector3(0, 0, 1)
	var flap := _hood[0]
	flap.position = _spine[3] + Vector3(0, 0.03, 0)
	flap.basis = Basis.looking_at(-look.normalized(), Vector3.UP)
	flap.scale = Vector3(0.2 + 0.14 * _rear, (0.26 + 0.12 * _rear) * (1.0 - 0.85 * _limp), 0.05)     # (dead: folded down)


## The jaw drops open on a strike (and a little in death); now and then, alive, the tongue
## flicks out: three quick flicks in half a second.
func _mouth(dt: float) -> void:
	var open := sin(_lunge * PI) * 0.8 + (0.25 if dead else 0.0)
	_jaw.rotation.x = open
	for f in _fangs:
		f.visible = open > 0.12
	var t := Time.get_ticks_msec() / 1000.0
	if dead or _lunge > 0.0:
		_tongue_t = -1.0
	elif _tongue_t < 0.0 and t > _tongue_next:
		_tongue_t = 0.0
		_tongue_next = t + randf_range(2.0, 5.0)
	var out := 0.0
	if _tongue_t >= 0.0:
		_tongue_t += dt
		if _tongue_t > 0.6:
			_tongue_t = -1.0
		else:
			out = sin(_tongue_t / 0.6 * PI) * (0.6 + 0.4 * absf(sin(_tongue_t * 31.0)))
	_tongue.visible = out > 0.03
	_tongue.scale = Vector3(1.0, 1.0, maxf(out, 0.01))
	_tongue.rotation.x = 0.25 * sin(t * 40.0) * out          # (quivering up and down)


## The head's shape: its half-width, the crown's height over the lips and the jaw's depth under
## them, at `t` (0 its back .. 1 the snout's tip).
func _head_w(t: float) -> float:
	var w := lerpf(0.056, 0.098, smoothstep(0.0, 0.3, t)) if t < 0.3 else lerpf(0.098, 0.032, smoothstep(0.3, 1.0, t))
	return w * _tip(t)


func _head_top(t: float) -> float:
	return lerpf(lerpf(0.052, 0.054, smoothstep(0.0, 0.35, t)), 0.024, smoothstep(0.35, 1.0, t)) * _tip(t)


func _head_jaw(t: float) -> float:
	return lerpf(lerpf(0.046, 0.034, smoothstep(0.0, 0.3, t)), 0.011, smoothstep(0.3, 1.0, t)) * _tip(t)


## The snout rounded off at its tip.
func _tip(t: float) -> float:
	return sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, (t - 0.86) / 0.14), 2.0))) if t > 0.86 else 1.0


## The brows: a ridge over each eye, on the crown's edges.
func _brow(t: float, c: float) -> float:
	return 0.013 * exp(-pow((t - 0.56) / 0.1, 2.0)) * exp(-pow((absf(c) - 0.6) / 0.22, 2.0))


func _z_at(t: float) -> float:
	return HEAD_BACK + t * HEAD_LEN


## A point on the head: `upper` the crown (a 0..PI from the right lip over the top to the left),
## else the jaw (a PI..TAU under it).
func _head_point(t: float, a: float, upper: bool) -> Vector3:
	var c := cos(a)
	var sa := absf(sin(a))
	if upper:
		var x := _head_w(t) * signf(c) * pow(absf(c), 0.55)
		var y := MOUTH + (_head_top(t) + _brow(t, c)) * pow(sa, 0.45)
		return Vector3(x, y, _z_at(t))
	var xj := _head_w(t) * 0.95 * signf(c) * pow(absf(c), 0.7)
	var yj := MOUTH - _head_jaw(t) * pow(sa, 0.7)
	return Vector3(xj, yj, _z_at(t))


## The head's paint (sRGB, a 1): the crown in the body's colour, a dark stripe from the eye back
## to the corner of the mouth, pale lips and chin, dark nostrils; the sand viper a dark V on its
## crown, the cobra a darker crown.
func _head_paint(p: Vector3, t: float, upper: bool) -> Color:
	var col := band.darkened(0.08)
	var w := _head_w(t)
	var eye_y := MOUTH + _head_top(0.56) * 0.62
	if not upper or p.y < MOUTH + 0.009:
		col = belly
	if upper and t < 0.6 and absf(p.x) > w * 0.55:
		var line_y := lerpf(MOUTH + 0.006, eye_y, clampf((t - 0.05) / 0.51, 0.0, 1.0))
		if absf(p.y - line_y) < 0.011 * (0.6 + t):
			col = dark_band
	if upper and p.y > MOUTH + _head_top(t) * 0.55:
		if pattern == 1:
			if t < 0.52 and absf(absf(p.x) - (0.52 - t) * 0.17) < 0.009:
				col = dark_band
		else:
			col = band.darkened(0.25)
	var nose := Vector2(absf(p.x) - w * 0.62, p.y - (MOUTH + _head_top(0.93) * 0.55))
	if upper and absf(t - 0.93) < 0.03 and nose.length() < 0.007:
		col = Color(0.05, 0.03, 0.02)
	return Color(col.r, col.g, col.b, 1.0)


## One half of the head (the crown or the jaw), its inside closed flat (the palate, the mouth's
## floor: pink, seen when it opens).
func _head_half(upper: bool, origin: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := HEAD_SEGS + 1
	for j in HEAD_RINGS + 1:
		var t := float(j) / HEAD_RINGS
		for k in w:
			var a := PI * k / HEAD_SEGS + (0.0 if upper else PI)
			var p := _head_point(t, a, upper)
			st.set_color(_head_paint(p, t, upper).srgb_to_linear())
			st.set_uv(Vector2(sin(a), p.z / 0.016))
			st.set_uv2(Vector2(cos(a), -1.0))
			st.add_vertex(p - origin)
	for j in HEAD_RINGS:
		for k in HEAD_SEGS:
			var a := j * w + k
			var b := a + 1
			var c := a + w
			var d := c + 1
			if upper:
				st.add_index(a); st.add_index(b); st.add_index(c)
				st.add_index(b); st.add_index(d); st.add_index(c)
			else:
				st.add_index(a); st.add_index(c); st.add_index(b)
				st.add_index(b); st.add_index(c); st.add_index(d)
	# The inside of the mouth: a flat strip from lip to lip, a little in from them.
	var base := (HEAD_RINGS + 1) * w
	var pink := Color(0.55, 0.22, 0.24, 1.0).srgb_to_linear()
	for j in HEAD_RINGS + 1:
		var t := float(j) / HEAD_RINGS
		var hw := _head_w(t) * 0.9
		for sx in [-1.0, 1.0]:
			st.set_color(pink)
			st.set_uv(Vector2(-1.0, 0.0))
			st.set_uv2(Vector2(0.0, -1.0))
			st.add_vertex(Vector3(sx * hw, MOUTH + (0.002 if upper else -0.002), _z_at(t)) - origin)
	for j in HEAD_RINGS:
		var a := base + j * 2
		st.add_index(a); st.add_index(a + 1); st.add_index(a + 2)
		st.add_index(a + 1); st.add_index(a + 3); st.add_index(a + 2)
	st.generate_normals()
	return st.commit()


func _build_head() -> void:
	_head = Node3D.new()
	add_child(_head)
	var crown := MeshInstance3D.new()
	crown.mesh = _head_half(true, Vector3.ZERO)
	crown.material_override = _mat
	_head.add_child(crown)
	# The lower jaw on its hinge at the back of the mouth.
	var hinge := Vector3(0, MOUTH, _z_at(0.12))
	_jaw = Node3D.new()
	_jaw.position = hinge
	_head.add_child(_jaw)
	var jaw := MeshInstance3D.new()
	jaw.mesh = _head_half(false, hinge)
	jaw.material_override = _mat
	_jaw.add_child(jaw)
	# The eyes: set into the head's sides under the brows, looking out and a little forward.
	var em := ShaderMaterial.new()
	em.shader = preload("res://shaders/serpent_eye.gdshader")
	em.set_shader_parameter("slit", slit)
	em.set_shader_parameter("iris", Color(0.86, 0.62, 0.12) if slit else Color(0.75, 0.3, 0.08))
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.019
	eye_mesh.height = 0.038
	eye_mesh.radial_segments = 16
	eye_mesh.rings = 8
	var te := 0.56
	for sx in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.mesh = eye_mesh
		eye.material_override = em
		var out := Vector3(sx, 0.32, 0.3).normalized()
		var surf := Vector3(sx * _head_w(te) * 0.84, MOUTH + _head_top(te) * 0.62, _z_at(te))
		eye.position = surf - out * 0.006
		eye.basis = Basis.looking_at(-out, Vector3.UP)
		_head.add_child(eye)
	# The fangs, folded down from the front of the upper jaw (seen with the mouth open).
	var fm := CylinderMesh.new()
	fm.top_radius = 0.004
	fm.bottom_radius = 0.0005
	fm.height = 0.026
	fm.radial_segments = 6
	fm.rings = 1
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.95, 0.92, 0.82)
	fmat.roughness = 0.3
	for sx in [-1.0, 1.0]:
		var fang := MeshInstance3D.new()
		fang.mesh = fm
		fang.material_override = fmat
		fang.position = Vector3(sx * _head_w(0.8) * 0.6, MOUTH - 0.011, _z_at(0.8))
		fang.rotation.x = 0.35
		fang.visible = false
		_head.add_child(fang)
		_fangs.append(fang)
	# The tongue: forked, black-red, out from the front of the mouth along +Z (scaled out).
	_tongue = Node3D.new()
	_tongue.position = Vector3(0, MOUTH - 0.003, _z_at(0.9))
	_head.add_child(_tongue)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.22, 0.03, 0.05)
	tmat.roughness = 0.35
	var stem := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.006, 0.003, 0.075)
	stem.mesh = sb
	stem.material_override = tmat
	stem.position.z = 0.0375
	_tongue.add_child(stem)
	for sx in [-1.0, 1.0]:
		var fork := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.0035, 0.0025, 0.03)
		fork.mesh = fb
		fork.material_override = tmat
		fork.rotation.y = sx * 0.4
		fork.position = Vector3(sx * 0.006, 0, 0.087)
		_tongue.add_child(fork)
	_tongue.visible = false
