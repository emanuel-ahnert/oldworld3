class_name HandHold
extends SkeletonModifier3D
## How a MakeHuman body holds things: the fingers closed round what is in the hand (the meshes'
## blend shapes "fist_r"/"fist_l": tools/pipeline/mh_hands.py), and the right arm with a weapon in
## it. The clips were made with empty hands hanging straight down; with a weapon the forearm comes
## a little forward, the wrist stays in line with it instead of drooping, and a staff or an upright
## spear is held out in front, its shaft across the palm. Gone in a swing, a cast, a jump.

const EASE := 5.0                  ## 1/s
const LIFT := 24.0                 ## degrees the forearm points forward from straight down, a weapon at rest
const LIFT_SHAFT := 58.0           ## the same with a staff or a spear held upright
const COCK := 14.0                 ## degrees the hand is tipped up from the forearm round a shaft
const STRAIGHT := 0.75             ## how much of the wrist's droop is taken out

var body: Humanoid

var _lower := -1
var _hand := -1
var _left := Vector3.RIGHT
var _up := Vector3.UP
var _fwd := Vector3.FORWARD
var _axis := Vector3.UP             ## along a handle, in the right hand
var _k := 0.0                       ## how much of all this
var _shaft := 0.0                   ## ... of the staff's hold
var _stand := 1.0                   ## standing or walking, not fighting
var _fist := [0.0, 0.0]
var _shown := [-1.0, -1.0]
var _meshes := 0


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_lower = sk.find_bone("RightLowerArm")
	_hand = sk.find_bone("RightHand")
	var rest := func(b: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(b)).origin
	_left = (rest.call("LeftUpperArm") - rest.call("RightUpperArm")).normalized()
	_up = (rest.call("Head") - rest.call("Hips")).normalized()
	_fwd = _left.cross(_up).normalized()
	_axis = (sk.get_bone_global_rest(_hand).basis.orthonormalized().inverse() * _fwd).normalized()


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or body == null or _hand < 0:
		return
	var dt := get_process_delta_time()
	var right := body.in_hand("weapon")
	var an := body.anim
	_close(0, right, dt)
	_close(1, body.in_hand("offhand") or body.in_hand("bow") or body.in_hand("shield") or (right and body.gripping_both()) or (an != null and an.left_fist()), dt)
	if an == null:
		return
	var free := right and an.arms_free() and not body.stowed
	_k = move_toward(_k, 1.0 if free else 0.0, dt * EASE)
	var up := body.shaft_up()
	_shaft = move_toward(_shaft, 1.0 if up else 0.0, dt * EASE)
	_stand = move_toward(_stand, 1.0 if an.at_rest() else 0.0, dt * EASE)
	if _k <= 0.0 or body.gripping_both():
		return
	var k := _k * _k * (3.0 - 2.0 * _k)
	var shaft := _shaft * _shaft * (3.0 - 2.0 * _shaft)
	if body.spear_out():
		# A spear levelled: whatever the arm does, its point at the foe.
		var hp := sk.get_bone_global_pose(_hand)
		var b := hp.basis.orthonormalized()
		var level := (_fwd + _up * 0.12).normalized()
		b = Basis(Quaternion().slerp(Quaternion((b * _axis).normalized(), level), k)) * b
		sk.set_bone_global_pose(_hand, Transform3D(b.scaled_local(hp.basis.get_scale()), hp.origin))
		return
	# The forearm: forward from hanging (a staff's: there whatever the gait does with it).
	var fore := sk.get_bone_global_pose(_lower)
	var wrist := sk.get_bone_global_pose(_hand)
	var dir := (wrist.origin - fore.origin).normalized()
	var a := deg_to_rad(lerpf(LIFT, LIFT_SHAFT, shaft))
	var out := dir.dot(_left) * (1.0 - 0.5 * shaft)
	var want := (_fwd * sin(a) - _up * cos(a) + _left * out).normalized()
	var share := k * maxf(shaft, _stand)
	# (Only ever forward: an arm the clip holds higher stays.)
	if dir.dot(_fwd) < want.dot(_fwd) or shaft > 0.0:
		dir = dir.slerp(want, share).normalized()
		_turn(sk, _lower, fore, (wrist.origin - fore.origin).normalized(), dir)
	# The hand in line with it.
	wrist = sk.get_bone_global_pose(_hand)
	var hb := wrist.basis.orthonormalized()
	var line := dir
	var side := dir.cross(_up)
	if shaft > 0.0 and side.length() > 0.05:
		line = dir.rotated(side.normalized(), deg_to_rad(COCK) * shaft)
	var aim := hb.y.slerp(line, k * lerpf(STRAIGHT, 1.0, shaft)).normalized()
	hb = Basis(Quaternion(hb.y, aim)) * hb
	if shaft > 0.0:
		# Rolled about its own length until the shaft stands up in it.
		var now := hb * _axis
		now = (now - aim * now.dot(aim)).normalized()
		var to := (_up - aim * _up.dot(aim))
		if to.length() > 0.1:
			hb = Basis(aim, now.signed_angle_to(to.normalized(), aim) * shaft * k) * hb
	sk.set_bone_global_pose(_hand, Transform3D(hb.scaled_local(wrist.basis.get_scale()), wrist.origin))


func _turn(sk: Skeleton3D, bone: int, pose: Transform3D, from: Vector3, to: Vector3) -> void:
	sk.set_bone_global_pose(bone, Transform3D(Basis(Quaternion(from, to)) * pose.basis, pose.origin))


## The fingers of hand `s` (0 right, 1 left), on the body and whatever glove is over it.
func _close(s: int, on: bool, dt: float) -> void:
	_fist[s] = move_toward(_fist[s], 1.0 if on else 0.0, dt * EASE * 1.6)
	var n := get_parent().get_child_count()
	if s == 0 and n != _meshes:
		_meshes = n
		_shown = [-1.0, -1.0]
	if _shown[s] == _fist[s]:
		return
	_shown[s] = _fist[s]
	body.show_fist(s, _fist[s])
