class_name DemonWings
extends Node3D
## Demonic Mastery (warlock perk, level 16): a pair of torn demon wings on the warlock's back:
## knobbly black bones with thorns at the joints, hooked claws and a great thumb at the wrist, blood-red
## hide with veins, holes and a ragged edge between them (modelled and painted by
## tools/pipeline/demon_wings.py, the hide's look in shaders/wing_skin). Each wing has a skeleton: an
## upper arm, a forearm rising from the elbow to the wrist, its highest point, and four fingers of three
## joints, every one turned here. Folded, the arm stands steep and the fingers hang closed together down
## his back, the hide slack between them; open, the arm reaches out and the fingers fan wide. In a
## beat the fingers trail behind the arm.
## Standing: folded, barely breathing; fighting or casting: now and then half opened a moment, at
## random; running: half open, beating slowly; sprinting: the same, faster (Player: speed,
## sprinting, in combat, casting). It follows the chest bone, turned with the hero (he faces -Z).

const MODEL := preload("res://assets/gear/demon_wings/demon_wings.glb")
const DIR := "res://assets/gear/demon_wings/"
const SEAT := Vector3(0, 0.27, 0.12)                ## their roots, from the chest bone: on the shoulder blades
const ROOT_X := 0.07                               ## each wing's root that far out from the spine
## The joints' angles in the wing's plane (deg; 0 straight out, 90 up): as modelled, folded, wide open.
const ARM := [[8.0, 26.0, 12.0], [64.0, 94.0, 52.0]]
const FINGERS := [[-4.0, -66.0, 14.0], [-34.0, -78.0, -18.0], [-62.0, -89.0, -50.0], [-90.0, -101.0, -84.0]]
const CURL := [-7.0, -5.0, -3.0, 2.0]              ## folded: how much each finger bends further at its two joints

var owner_player: Player
var _sk: Skeleton3D
var _mi: MeshInstance3D
var _skin: ShaderMaterial
var _horn: ShaderMaterial
var _solid := 1.0                    ## less: see-through with him (Humanoid.set_fade: the camera close up)
var _bones := {}                     ## bone name -> index
var _phase := 0.0
var _spread := 0.0                   ## 0 folded .. 1 open (eased)
var _amp := 0.0                      ## the beat (deg, eased)
var _rate := 0.4                     ## beats a second (eased)
var _stir_next := 0.0                ## in a fight: when the wings next half open a moment
var _stir_until := 0.0
var _stir_size := 0.3


func _ready() -> void:
	var m := MODEL.instantiate()
	add_child(m)
	_sk = m.find_children("*", "Skeleton3D", true, false)[0]
	for i in _sk.get_bone_count():
		_bones[_sk.get_bone_name(i)] = i
	_mi = m.find_children("*", "MeshInstance3D", true, false)[0]
	_skin = ShaderMaterial.new()
	_skin.shader = preload("res://shaders/wing_skin.gdshader")
	_skin.set_shader_parameter("skin", load(DIR + "demon_wings_skin.png"))
	_skin.set_shader_parameter("skin_normal", load(DIR + "demon_wings_skin_normal.png"))
	_horn = ShaderMaterial.new()
	_horn.shader = preload("res://shaders/wing_bone.gdshader")
	_horn.set_shader_parameter("horn", load(DIR + "demon_wings_bone.png"))
	_horn.set_shader_parameter("horn_normal", load(DIR + "demon_wings_bone_normal.png"))
	for i in _mi.mesh.get_surface_count():
		_mi.set_surface_override_material(i, _skin if _mi.mesh.surface_get_material(i).resource_name == "skin" else _horn)
	_mi.extra_cull_margin = 1.0
	_pose()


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
	global_position = at + turn * (frame * SEAT)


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
	if _solid != 1.0 - p.model._fade:
		_solid = 1.0 - p.model._fade
		_skin.set_shader_parameter("solid", _solid)
		_horn.set_shader_parameter("solid", _solid)
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _solid >= 1.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	_pose()


## Where the wings are in their beat (radians; sin > 0: up, the downstroke as it falls).
func beat_phase() -> float:
	return _phase


func _pose() -> void:
	for side: float in [1.0, -1.0]:
		_wing(side)
	_skin.set_shader_parameter("slack", 1.0 - smoothstep(0.0, 0.6, _spread))
	_skin.set_shader_parameter("stir", 0.004 + 0.0012 * _amp)
	_skin.set_shader_parameter("beat", _phase)


## An angle of ARM or FINGERS at spread s, from how it was modelled.
static func _turn(a: Array, s: float) -> float:
	return deg_to_rad(lerpf(a[1], a[2], s) - float(a[0]))


## One wing's bones. Local frame: X out to the side (side), Y up, Z back. Worked out for the right
## wing (side 1) in the whole skeleton's frame, mirrored for the left.
func _wing(side: float) -> void:
	var s := _spread
	var at := _phase + (0.0 if side > 0.0 else 0.15)
	var beat := sin(at)
	var flap := _amp * (beat if beat > 0.0 else beat * 1.35)            # (the downstroke faster)
	# The wing's own plane: folded, flat against the back; open, swept out to a V seen from above.
	var sweep := deg_to_rad(lerpf(14.0, 26.0, s))
	var tip := deg_to_rad(lerpf(-4.0, 8.0, s) + flap)
	var plane := Basis(Vector3.UP, -sweep) * Basis(Vector3.BACK, tip)
	var pre := "R_" if side > 0.0 else "L_"
	var base := Basis.IDENTITY
	_set_bone(pre + "base", base, base, side)
	_sk.set_bone_pose_position(_bones[pre + "base"], _sk.get_bone_rest(_bones[pre + "base"]).origin + Vector3(ROOT_X * side, 0, 0))
	# The elbow and the wrist give with the beat: bent on the way up, stretched on the way down.
	var give := deg_to_rad(_amp * 0.5 * maxf(cos(at), 0.0))
	var upper := plane * Basis(Vector3.BACK, _turn(ARM[0], s))
	_set_bone(pre + "upper", base, upper, side)
	var fore := plane * Basis(Vector3.BACK, _turn(ARM[1], s) + give)
	_set_bone(pre + "fore", upper, fore, side)
	# The fingers trail behind the beat (bending out of the plane, more toward their tips).
	var trail := deg_to_rad(_amp * 0.55 * cos(at - 0.5))
	for i in FINGERS.size():
		var a := _turn(FINGERS[i], s) - give * (1.0 - 0.3 * i)
		var dir := deg_to_rad(float(FINGERS[i][0]))
		var across := Vector3(-sin(dir), cos(dir), 0.0)                # (in the plane, square to the finger as modelled)
		var parent := fore
		for j in 3:
			var curl := deg_to_rad(float(CURL[i])) * (1.0 - s) * j
			var b := plane * Basis(Vector3.BACK, a + curl) * Basis(across, trail * (0.35 + 0.5 * j))
			_set_bone("%sf%d%s" % [pre, i, "abc"[j]], parent, b, side)
			parent = b


## Turns a bone so that in the skeleton's frame it is `turn` from how it was modelled, its parent `parent`.
func _set_bone(bone: String, parent: Basis, turn: Basis, side: float) -> void:
	var i: int = _bones[bone]
	var q := (parent.inverse() * turn).get_rotation_quaternion()
	if side < 0.0:
		q = Quaternion(q.x, -q.y, -q.z, q.w)
	# From the skeleton's frame into the parent bone's own.
	var up := _sk.get_bone_parent(i)
	var g := _sk.get_bone_global_rest(up).basis.get_rotation_quaternion() if up >= 0 else Quaternion.IDENTITY
	_sk.set_bone_pose_rotation(i, g.inverse() * q * g * _sk.get_bone_rest(i).basis.get_rotation_quaternion())
