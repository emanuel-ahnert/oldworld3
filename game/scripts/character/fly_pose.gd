class_name FlyPose
extends SkeletonModifier3D
## Flying (the warlock's Demonic Mastery, sprinting; Humanoid.set_fly): after the animation the
## whole body tips forward at the hips, the legs trailing back behind it, and the upper body
## leans forward over spine and chest on top (the head back up to look ahead); the legs hang
## loosely (`apart`: side by side), the knees well bent so the shins angle back; the
## forearms bent a little forward. Eased with `influence`.

const TILT := 16.0                  ## degrees the whole body tips forward at the hips (the legs back)
const LEAN := 22.0                  ## degrees the back leans forward on top, over spine and chest
const SPLAY := 13.0                 ## degrees each thigh turns in, under a robe
const APART := 0.0                  ## ... without a robe (`apart`): side by side (more: wider open)
const THIGH := 4.0                  ## degrees the thighs trail back further
const KNEE := 42.0                  ## degrees the knees bend (the shins angled back)
const ELBOW := 32.0                 ## degrees the forearms come forward

## Levitating (the priest's Levitate): upright and calm, the legs hanging nearly straight, toes
## down, the arms hanging at his sides (neutral: not bent forward, the weapon not held up).
var calm := false

## Without a robe over them (the paladin under Holy Wrath): the legs side by side. In the robed
## pose SPLAY turns the thighs inward, so that they cross; the warlock's robe hides it.
var apart := false

var _b := {}
var _left := Vector3.RIGHT          ## body directions in skeleton space (rest pose)
var _up := Vector3.UP
var _fwd := Vector3.FORWARD


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for n in ["Hips", "Spine", "Chest", "Neck", "Head", "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg",
			"LeftLowerArm", "RightLowerArm", "LeftUpperArm", "RightUpperArm", "LeftFoot", "RightFoot"]:
		_b[n] = sk.find_bone(n)
	var rest := func(n: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(n)).origin
	_left = (rest.call("LeftUpperArm") - rest.call("RightUpperArm")).normalized()
	_up = (rest.call("Head") - rest.call("Hips")).normalized()
	_fwd = _left.cross(_up).normalized()
	var toes: Vector3 = rest.call("LeftToes") - rest.call("LeftFoot")
	if _fwd.dot(toes) < 0.0:
		_fwd = -_fwd


func _turn(sk: Skeleton3D, n: String, axis: Vector3, deg: float) -> void:
	var i := int(_b.get(n, -1))
	if i < 0:
		return
	var p := sk.get_bone_global_pose(i)
	p.basis = Basis(axis, deg_to_rad(deg)) * p.basis
	sk.set_bone_global_pose(i, p)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _b.is_empty():
		return
	if calm:
		_turn(sk, "Hips", _left, 3.0)
		for side in [["Left", 1.0], ["Right", -1.0]]:
			_turn(sk, side[0] + "UpperLeg", _left, 4.0)
			_turn(sk, side[0] + "LowerLeg", _left, 14.0)
			_turn(sk, side[0] + "Foot", _left, 35.0)                     # toes pointing down
			_turn(sk, side[0] + "UpperArm", _fwd, -8.0 * float(side[1]))   # a little out from the body
		return
	# The whole body tips forward at the hips (the legs swing back with it), the back leans on
	# top (as SneakPose hunches it), the head comes back up to look ahead.
	_turn(sk, "Hips", _left, TILT)
	_turn(sk, "Spine", _left, LEAN * 0.5)
	_turn(sk, "Chest", _left, LEAN * 0.5)
	_turn(sk, "Neck", _left, -(TILT + LEAN) * 0.4)
	_turn(sk, "Head", _left, -(TILT + LEAN) * 0.3)
	# The legs: crossed under a robe or side by side, the thighs trailing back, the shins angled back.
	for side in [["Left", 1.0], ["Right", -1.0]]:
		_turn(sk, side[0] + "UpperLeg", _fwd, (APART if apart else -SPLAY) * float(side[1]))
		_turn(sk, side[0] + "UpperLeg", _left, THIGH)
		_turn(sk, side[0] + "LowerLeg", _left, KNEE)
	# The forearms a little forward (bent at the elbows).
	_turn(sk, "LeftLowerArm", _left, -ELBOW)
	_turn(sk, "RightLowerArm", _left, -ELBOW)
