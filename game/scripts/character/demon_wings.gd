class_name DemonWings
extends Node3D
## Demonic Mastery (warlock perk, level 16): a pair of bat-like demon wings on the warlock's
## back, black with a deep purple membrane glowing faintly toward its edges. Each wing has a
## skeleton of its own: an upper arm, a forearm and four long fingers, every joint turning on its
## own, the membrane rebuilt every frame between them (a fine grid, bellying a little like
## stretched leather, scalloped between the finger tips, narrowing to a slim root at the shoulder
## blade). Folded, the elbow and the wrist bend and the fingers close together along the forearm
## like a shut umbrella, the wing lying back along the body; open, the fingers fan wide.
## Standing: folded, barely breathing; fighting or casting: now and then half opened a moment, at
## random; running: half open, beating slowly; sprinting: the same, faster (Player: speed,
## sprinting, in combat, casting). It follows the chest bone, turned with the
## hero (he faces -Z). Built in code: a generated model came as one rigid piece that could not
## fold.

const BONE := Color(0.03, 0.018, 0.035)
const SKIN_IN := Color(0.035, 0.015, 0.05)         ## the membrane near the bones: black
const SKIN_OUT := Color(0.17, 0.03, 0.15)          ## toward the free edge: a hint of purple
const L_UPPER := 0.46                              ## the long upper arm: the wing rises well over the shoulder
const L_FORE := 0.36
const ROOT_X := 0.07                               ## each wing's root that far out from the spine
const FINGERS := [0.62, 0.66, 0.58, 0.46]          ## finger lengths, the leading one first
const ROWS := 6                                    ## membrane grid along a finger
const COLS := 8                                    ## and across a gap (fine enough for the frayed edge)
const ARM_UV := 1.6                                ## texture units a metre on the arm's membrane and the knuckles

var owner_player: Player
var _mi: MeshInstance3D
var _mesh := ImmediateMesh.new()
var _phase := 0.0
var _spread := 0.0                   ## 0 folded .. 1 open (eased)
var _amp := 0.0                      ## the beat (deg, eased)
var _rate := 0.4                     ## beats a second (eased)
var _stir_next := 0.0                ## in a fight: when the wings next half open a moment
var _stir_until := 0.0
var _stir_size := 0.3


func _ready() -> void:
	# Scaly, gritty leather with a purple shimmer on the scales (shaders/wing_scales).
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/wing_scales.gdshader")
	_mi = MeshInstance3D.new()
	_mi.mesh = _mesh
	_mi.material_override = mat
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_mi)


## On the upper chest, turned with it: leaning forward in flight (FlyPose) the back tips over and
## the wings with it. Placed when the skeleton has been posed (its modifiers too: read in
## _process, the chest was where the animation alone put it, upright, and in flight the wings
## stood off behind his back).
var _skel: Skeleton3D


func _place() -> void:
	var p := owner_player
	if p == null or not is_instance_valid(p) or p.model == null or not p.model.is_inside_tree() or not is_inside_tree():
		return
	var chest := p.model.bone_global("UpperChest")
	var at: Vector3 = chest if chest != Vector3.INF else p.global_position + Vector3(0, 1.35, 0)
	var turn: Basis = p.model.bone_turn("UpperChest") if chest != Vector3.INF else Basis.IDENTITY
	# From the model's frame (strafing turns it toward the way he moves, TorsoTwist turns the chest
	# back): the chest's twist on the hero's own facing turned the wings the other way, across him.
	var frame := p.model.global_basis.orthonormalized()
	global_basis = turn * frame
	global_position = at + turn * (frame * Vector3(0, 0.41, 0.12))     # (high over the shoulder blades: 25 cm lower they sat too low on the back)


func _process(dt: float) -> void:
	var p := owner_player
	if p == null or not is_instance_valid(p) or p.model == null:
		return
	var sk: Skeleton3D = p.model._skel
	if sk != _skel:
		if _skel and is_instance_valid(_skel) and _skel.skeleton_updated.is_connected(_place):
			_skel.skeleton_updated.disconnect(_place)
		_skel = sk
		if _skel:
			_skel.skeleton_updated.connect(_place)
	if _skel == null:
		_place()
	visible = p.visible and not p.stats.dead
	if not visible:
		return
	var v := Vector2(p.velocity.x, p.velocity.z).length()
	var want_spread := 0.0
	var want_amp := 1.5
	var want_rate := 0.35
	var t := Time.get_ticks_msec() / 1000.0
	var falling := p.slow_falling()
	if falling:
		# Slow fall: open and flapping a little, braking the fall.
		want_spread = 0.75
		want_amp = 12.0
		want_rate = 1.8
	elif v > 0.5 and p.sprinting:
		# Sprinting: half open and beating (what running was; wide open it was over the top).
		want_spread = 0.55
		want_amp = 14.0
		want_rate = 1.5
	elif v > 0.5:
		# Running: the same, slower and calmer, and less open (halfway between folded and flying).
		want_spread = 0.25
		want_amp = 8.0
		want_rate = 0.85
	elif p.stats.in_combat() or not p.casting.is_empty():
		# Fighting or casting, standing: now and then the wings half open a moment and settle
		# again (at random, so it doesn't look mechanical), a little stirred between.
		want_spread = 0.08
		want_amp = 3.0
		want_rate = 0.5
		if t >= _stir_next:
			_stir_until = t + randf_range(0.8, 1.6)
			_stir_next = _stir_until + randf_range(2.5, 6.0)
			_stir_size = randf_range(0.25, 0.45)
		if t < _stir_until:
			want_spread = _stir_size
			want_amp = 6.0
	var k := 1.0 - exp((-8.0 if falling else -3.5) * dt)     # (falling: open at once)
	_spread = lerpf(_spread, want_spread, k)
	_amp = lerpf(_amp, want_amp, k)
	_rate = lerpf(_rate, want_rate, k)
	_phase += dt * _rate * TAU
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [1.0, -1.0]:
		_wing(side)
	_mesh.surface_end()


## Where the wings are in their beat (radians; sin > 0: up, the downstroke as it falls).
func beat_phase() -> float:
	return _phase


## One wing into the mesh. Local frame: X out to the side (side), Y up, Z back.
func _wing(side: float) -> void:
	var s := _spread
	var beat := sin(_phase + (0.0 if side > 0.0 else 0.15))
	var flap := _amp * (beat if beat > 0.0 else beat * 1.35)            # (the downstroke faster)
	# The wing's own plane: folded, swept back along the body and tipped down; open, out to the side.
	# (Folded: flat against the back, the elbows peaking over the shoulders, the closed fingers
	# and the membrane hanging down behind them; at 68 degrees they showed as a thin strip.)
	var sweep := deg_to_rad(lerpf(16.0, 26.0, s))                     # (open: a V, seen from behind)
	var tip := deg_to_rad(lerpf(-4.0, 12.0, s) + flap)
	var plane := Basis(Vector3.UP, -sweep * side) * Basis(Vector3.BACK, tip * side)
	# Joints in the plane (2D: x out, y up), then into the wing's frame.
	var a_up := deg_to_rad(lerpf(64.0, 45.0, s))                       # the upper arm, rising (folded: steeper, the wings close together)
	var a_fore := a_up + deg_to_rad(lerpf(-140.0, -12.0, s))           # folded: the forearm back down beside it
	var shoulder := Vector2(0.0, 0.0)
	var elbow := shoulder + Vector2(cos(a_up), sin(a_up)) * L_UPPER
	var wrist := elbow + Vector2(cos(a_fore), sin(a_fore)) * L_FORE
	# The fingers: folded, close together along the forearm (pointing down); open, fanned from out
	# and up to straight down (angles in the plane).
	var fold_off := [24.0, 12.0, 0.0, -12.0]                           # (a loose bundle, not a line)
	var open_abs := [38.0, 2.0, -34.0, -70.0]
	var tips: Array[Vector2] = []
	for i in FINGERS.size():
		var ang := deg_to_rad(lerpf(rad_to_deg(a_fore) + float(fold_off[i]), float(open_abs[i]), s))
		tips.append(wrist + Vector2(cos(ang), sin(ang)) * float(FINGERS[i]) * lerpf(0.9, 1.0, s))
	var root := Vector2(0.04, 0.02)                                    # the narrow root on the back (the lower edge curves up into the joint)
	var to3 := func(q: Vector2, bulge: float) -> Vector3:
		# Into the wing's frame, the membrane bellying back a little (out of its plane).
		var l := Vector3(q.x * side, q.y, bulge)
		return plane * l + Vector3(ROOT_X * side, 0, 0)
	var belly := lerpf(0.04, 0.1, s)
	# Membrane between neighbouring fingers: a grid from the wrist out to the scalloped edge.
	var chain: Array[Vector2] = [elbow]
	chain.append_array(tips)
	chain.append(root)
	for g in chain.size() - 1:
		var a: Vector2 = chain[g]
		var b: Vector2 = chain[g + 1]
		var base := wrist
		for r in ROWS:
			var t0 := float(r) / ROWS
			var t1 := float(r + 1) / ROWS
			for c in COLS:
				var u0 := float(c) / COLS
				var u1 := float(c + 1) / COLS
				var dent := 0.4 if g == chain.size() - 2 else 0.26     # (the bottom edge, down to the body, dented deeper)
				var q00 := _cell(base, a, b, t0, u0, dent, g)
				var q01 := _cell(base, a, b, t0, u1, dent, g)
				var q10 := _cell(base, a, b, t1, u0, dent, g)
				var q11 := _cell(base, a, b, t1, u1, dent, g)
				var c00 := SKIN_IN.lerp(SKIN_OUT, t0 * t0)
				var c10 := SKIN_IN.lerp(SKIN_OUT, t1 * t1)
				var p00: Vector3 = to3.call(q00, belly * sin(u0 * PI) * t0)
				var p01: Vector3 = to3.call(q01, belly * sin(u1 * PI) * t0)
				var p10: Vector3 = to3.call(q10, belly * sin(u0 * PI) * t1)
				var p11: Vector3 = to3.call(q11, belly * sin(u1 * PI) * t1)
				var uv := func(u: float, t: float) -> Vector2: return Vector2((float(g) + u) * 0.22, t * 0.9)
				_tri(p00, p10, p11, c00, c10, c10, uv.call(u0, t0), uv.call(u0, t1), uv.call(u1, t1))
				_tri(p00, p11, p01, c00, c10, c00, uv.call(u0, t0), uv.call(u1, t1), uv.call(u1, t0))
	# The arm's membrane: shoulder, elbow, wrist; and from the wrist down to the root. Its texture
	# laid on by its place in the wing (ARM_UV per metre, as fine as on the membrane between the
	# fingers; with one spot for all three corners the scales stretched into a smooth patch).
	var auv := func(q: Vector2) -> Vector2: return q * ARM_UV + Vector2(0.3, 0.1)
	_tri(to3.call(shoulder, 0.0), to3.call(elbow, 0.0), to3.call(wrist, 0.0), SKIN_IN, SKIN_IN, SKIN_IN,
			auv.call(shoulder), auv.call(elbow), auv.call(wrist))
	_tri(to3.call(shoulder, 0.0), to3.call(wrist, 0.0), to3.call(root, 0.0), SKIN_IN, SKIN_IN, SKIN_IN,
			auv.call(shoulder), auv.call(wrist), auv.call(root))
	# The bones: tapered ribs along arm and fingers (thick at the shoulder, fine at the tips),
	# knuckles at the elbow and the wrist (the wing's two parts, where it folds), a hooked claw at
	# the wrist.
	_rib(to3.call(shoulder, 0.0), to3.call(elbow, 0.0), 0.034, 0.024, plane)
	_rib(to3.call(elbow, 0.0), to3.call(wrist, 0.0), 0.024, 0.017, plane)
	_knuckle(to3.call(elbow, 0.0), 0.04, plane)
	_knuckle(to3.call(wrist, 0.0), 0.03, plane)
	# Where the wing grows from the back: a short tapered, scaled stalk from the root down and
	# forward into the body at the top of the shoulder blades (ending inside it, under the robe),
	# so no gap shows between wing and robe. (It ran down to the middle of the back: too long.)
	_stalk(Vector3(0.05 * side, -0.2, -0.08), to3.call(shoulder, 0.0), 0.055, 0.036)
	for tp in tips:
		_rib(to3.call(wrist, 0.0), to3.call(tp, 0.0), 0.012, 0.003, plane)
	var w3: Vector3 = to3.call(wrist, 0.0)
	var claw_dir: Vector3 = (to3.call(wrist, 0.0) - to3.call(elbow, 0.0)).normalized()
	var claw_up: Vector3 = plane * Vector3(0, 1, 0)
	_tri(w3 + claw_up * 0.01, w3 + claw_dir * 0.03 + claw_up * 0.09, w3 - claw_up * 0.01 + claw_dir * 0.02, BONE, BONE, BONE)


## A point of the membrane between two finger tips a and b from the wrist: t from the wrist out,
## u across from a to b; the free edge (t = 1) scalloped (pulled in between the tips).
func _cell(wrist: Vector2, a: Vector2, b: Vector2, t: float, u: float, dent := 0.26, g := 0) -> Vector2:
	var edge := a.lerp(b, u)
	# Frayed: the edge torn in little notches (fixed per place, so it doesn't flicker), none at
	# the finger tips themselves.
	var fray := 0.06 * absf(sin(u * 23.0 + float(g) * 1.7)) * absf(sin(u * 9.0 + float(g) * 3.1)) * sin(u * PI)
	edge = edge.lerp(wrist, dent * sin(u * PI) + fray)
	return wrist.lerp(edge, t)


## A knuckle: a small double cone across the joint.
func _knuckle(p: Vector3, r: float, plane: Basis) -> void:
	var n := plane * Vector3(0, 0, 1)
	var x := plane * Vector3(1, 0, 0)
	var y := plane * Vector3(0, 1, 0)
	var ring := [x * r, y * r, -x * r, -y * r]
	var k := r * ARM_UV * 2.0            # (its texture over it at the wing's scale, not one stretched spot)
	for i in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		var ua := Vector2(float(i) * k, 0.0)
		var ub := Vector2(float(i + 1) * k, 0.0)
		var uc := Vector2((float(i) + 0.5) * k, k)
		_tri(p + a, p + b, p + n * r * 0.9, BONE, BONE, BONE, ua, ub, uc)
		_tri(p + a, p + b, p - n * r * 0.9, BONE, BONE, BONE, ua, ub, uc)


## A tapered tube of scaled leather from a (inside the body) to b (the wing's root).
func _stalk(a: Vector3, b: Vector3, ra: float, rb: float) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.UP).normalized()
	if x.length() < 0.5:
		x = d.cross(Vector3.RIGHT).normalized()
	var y := d.cross(x).normalized()
	var n := 8
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var o0 := x * cos(a0) + y * sin(a0)
		var o1 := x * cos(a1) + y * sin(a1)
		var u0 := float(i) / n * 0.35
		var u1 := float(i + 1) / n * 0.35
		_tri(a + o0 * ra, b + o0 * rb, b + o1 * rb, SKIN_IN, SKIN_IN, SKIN_IN, Vector2(u0, 0), Vector2(u0, 0.3), Vector2(u1, 0.3))
		_tri(a + o0 * ra, b + o1 * rb, a + o1 * ra, SKIN_IN, SKIN_IN, SKIN_IN, Vector2(u0, 0), Vector2(u1, 0.3), Vector2(u1, 0))


## A tapered rib from a to b (radius ra to rb), a flat strip turned to the wing's normal and one
## across it, so it reads from any side.
func _rib(a: Vector3, b: Vector3, ra: float, rb: float, plane: Basis) -> void:
	var d := (b - a).normalized()
	var n := plane * Vector3(0, 0, 1)
	var l := a.distance_to(b) * ARM_UV            # (the texture along it, at the wing's scale)
	var wa := ra * 2.0 * ARM_UV
	var wb := rb * 2.0 * ARM_UV
	for w: Vector3 in [d.cross(n).normalized(), n]:
		_tri(a - w * ra, b - w * rb, b + w * rb, BONE, BONE, BONE, Vector2(0, 0), Vector2(0, l), Vector2(wb, l))
		_tri(a - w * ra, b + w * rb, a + w * ra, BONE, BONE, BONE, Vector2(0, 0), Vector2(wb, l), Vector2(wa, 0))


func _tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color,
		ua := Vector2(0.5, 0.5), ub := Vector2(0.52, 0.5), uc := Vector2(0.5, 0.52)) -> void:
	var n := (b - a).cross(c - a).normalized()
	for pair in [[a, ca, ua], [b, cb, ub], [c, cc, uc]]:
		_mesh.surface_set_normal(n)
		_mesh.surface_set_color(pair[1])
		_mesh.surface_set_uv(pair[2])
		_mesh.surface_add_vertex(pair[0])
