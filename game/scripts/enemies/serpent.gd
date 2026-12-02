class_name Serpent
extends Node3D
## A long snake built in code (the cobra: gen3d only ever made coiled ones, and a coil can't
## slither): a tube along a spine of points, tan and dark brown bands with a pale belly, a head
## with eyes and a spread hood. Moving, the body lies out straight behind and a wave runs down
## it from the neck (it slithers); standing, it rears up and sways like a cobra; striking, the
## head lunges. The spine is worked out and the tube rebuilt every frame (Enemy._animate calls
## animate()). Built facing +Z, like the generated creatures (Enemy turns it round).

const N := 26                      ## spine points, head to tail
const LENGTH := 2.8
const RADIUS := 0.12               ## the body at its thickest
const SIDES := 10
const BAND := Color(0.5, 0.38, 0.22)
const DARK := Color(0.2, 0.14, 0.08)
const BELLY := Color(0.74, 0.65, 0.46)

var dead := false
## The look (set before it is added): the cobra's by default; the sand snake is pale and sandy,
## without a hood, and rears only a little.
var band := BAND
var dark_band := DARK
var belly := BELLY
var hooded := true
var rear_height := 0.38            ## m the head rises over its body, reared up (cobra)
var _phase := 0.0
var _slither := 0.0                ## 0 still .. 1 moving (eased)
var _rear := 1.0                   ## 0 low .. 1 reared up (eased)
var _lunge := 0.0                  ## 0..1 strike in progress
var _mesh := ArrayMesh.new()
var _body: MeshInstance3D
var _head: Node3D
var _hood: Array[MeshInstance3D] = []
var _mat: StandardMaterial3D
var _spine := PackedVector3Array()
var _seed := randf() * 10.0


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.roughness = 0.9               # (at 0.6 the sand snake took on the sky's blue)
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_body = MeshInstance3D.new()
	_body.mesh = _mesh
	_body.material_override = _mat
	add_child(_body)
	_head = Node3D.new()
	add_child(_head)
	var skull := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.1
	sm.height = 0.14
	skull.mesh = sm
	skull.scale = Vector3(1.15, 0.8, 1.7)
	skull.position = Vector3(0, 0.01, 0.07)
	var hm := StandardMaterial3D.new()
	hm.albedo_color = band.darkened(0.15)
	hm.roughness = 0.5
	skull.material_override = hm
	_head.add_child(skull)
	for sx in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.022
		em.height = 0.044
		eye.mesh = em
		var emat := StandardMaterial3D.new()
		emat.albedo_color = Color(0.9, 0.7, 0.1)
		emat.emission_enabled = true
		emat.emission = Color(0.6, 0.4, 0.05)
		eye.material_override = emat
		eye.position = Vector3(sx * 0.075, 0.05, 0.1)
		_head.add_child(eye)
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
	animate(0.0, 0.0, 0.0, 0.0)          # its shape from the start (before the first frame's)


## One frame: `speed` m/s on the ground, `lunge` 0..1 (a strike), `flinch` 0..1 (hit).
func animate(dt: float, speed: float, lunge: float, flinch: float) -> void:
	var moving := speed > 0.1 and not dead
	_slither = move_toward(_slither, 1.0 if moving else 0.0, dt * 3.0)
	_rear = move_toward(_rear, 0.0 if dead else (0.35 if moving else 1.0), dt * 2.0)
	_lunge = lunge
	_phase += dt * (2.0 + speed * 2.4) if not dead else 0.0
	_build_spine(flinch)
	_build_mesh()


func _build_spine(flinch: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var rise := 0.22 + rear_height * _rear            # the head's height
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


## The body's thickness along it: a slim neck, thickest a third back, a fine tail.
func _taper(s: float) -> float:
	if s < 0.08:
		return lerpf(0.55, 0.7, s / 0.08)
	if s < 0.35:
		return lerpf(0.7, 1.0, (s - 0.08) / 0.27)
	return lerpf(1.0, 0.12, pow((s - 0.35) / 0.65, 1.4))


func _build_mesh() -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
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
		var dark := fmod(s * LENGTH / 0.19, 1.0) < 0.35
		for k in SIDES:
			var a := TAU * k / SIDES
			var n := (side * cos(a) + up * sin(a))
			n = Vector3(n.x, n.y * 0.85, n.z)        # a little flatter than round
			verts.append(p + n * r)
			norms.append(n.normalized())
			var bel := clampf(-n.normalized().y * 1.6, 0.0, 1.0)       # what faces down (a raised neck's front: banded)
			cols.append((dark_band if dark else band).lerp(belly, bel))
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
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# The head on the front of the neck, looking along it (a little down at the end of a strike).
	var fwd := (_spine[0] - _spine[2]).normalized()
	_head.position = _spine[0]
	_head.basis = Basis.looking_at(-fwd.slide(Vector3.UP).normalized() if absf(fwd.y) < 0.95 else Vector3.BACK, Vector3.UP)
	# The hood: an upright fan round the neck just behind the head, facing the way the head
	# looks (level), spread wider when reared up.
	var look := Vector3(fwd.x, 0, fwd.z)
	if look.length() < 0.1:
		look = Vector3(0, 0, 1)
	var flap := _hood[0]
	flap.position = _spine[2] + Vector3(0, 0.03, 0)
	flap.basis = Basis.looking_at(-look.normalized(), Vector3.UP)
	flap.scale = Vector3(0.2 + 0.14 * _rear, 0.26 + 0.12 * _rear, 0.05)
