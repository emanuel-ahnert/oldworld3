class_name SneakPose
extends SkeletonModifier3D
## Sneaking (a rogue in stealth; Humanoid.set_sneak): after the animation the hips go down
## CROUCH m with the feet kept where the animation put them (each leg's knee bent by two-bone
## IK, the knee forward), the back hunched forward LEAN degrees over spine and chest, the neck
## and head turned back up to look ahead. Eased with `influence`.
## Standing still in it, a stance ready to strike (eased in and out with `_stance`): the left
## foot a step forward and the right one back, the right shoulder turned back a little, the left
## arm reaching forward and only slightly bent, the right arm drawn back with the elbow bent hard,
## the main-hand weapon held ready at the hip.

const CROUCH := 0.13
const LEAN := 22.0
const STEP := 0.17                  ## m each foot forward (left) or back (right) in the stance
const TWIST := 14.0                 ## degrees the torso turns, the right shoulder back

var anim: CharAnimator              ## (Humanoid) whether he stands still
var body: Node                      ## the Humanoid: its animator now (_anim)
var _stance := 0.0

var _b := {}
var _left := Vector3.RIGHT          ## body directions in skeleton space (rest pose)
var _up := Vector3.UP
var _fwd := Vector3.FORWARD


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for n in ["Hips", "Spine", "Chest", "Neck", "Head", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
			"RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperArm", "RightUpperArm",
		"LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"]:
		_b[n] = sk.find_bone(n)
	var rest := func(n: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(n)).origin
	_left = (rest.call("LeftUpperArm") - rest.call("RightUpperArm")).normalized()
	_up = (rest.call("Head") - rest.call("Hips")).normalized()
	_fwd = _left.cross(_up).normalized()
	var toes: Vector3 = rest.call("LeftToes") - rest.call("LeftFoot")
	if _fwd.dot(toes) < 0.0:
		_fwd = -_fwd


## The body's animator as it is now (a rebuilt model gets a new one: one handed over once went
## stale, and its state stayed "idle" for good).
func _anim() -> CharAnimator:
	return body.anim if body and is_instance_valid(body) else anim


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _b.is_empty() or int(_b.Hips) < 0:
		return
	var an := _anim()
	var still := an != null and an.standing_still()
	_stance = move_toward(_stance, 1.0 if still else 0.0, get_process_delta_time() * (3.0 if still else 6.0))
	var st := _stance * _stance * (3.0 - 2.0 * _stance)       # (smoothstep)
	# The feet as animated (they stay there), with their turn; in the stance a step apart.
	var feet := {}
	for side in ["Left", "Right"]:
		feet[side] = sk.get_bone_global_pose(int(_b[side + "Foot"]))
		feet[side].origin += _fwd * STEP * st * (1.0 if side == "Left" else -1.0)
	# Hips down.
	var hp := sk.get_bone_global_pose(int(_b.Hips))
	hp.origin -= _up * CROUCH
	sk.set_bone_global_pose(int(_b.Hips), hp)
	# The back hunched forward (around the body's left axis), split over spine and chest.
	for n in ["Spine", "Chest"]:
		var i := int(_b[n])
		if i < 0:
			continue
		var p := sk.get_bone_global_pose(i)
		p.basis = Basis(_left, deg_to_rad(LEAN * 0.5)) * p.basis
		sk.set_bone_global_pose(i, p)
	if st > 0.0:
		# The stance: the torso turned (right shoulder back), split over spine and chest.
		for n in ["Spine", "Chest"]:
			var i := int(_b[n])
			if i >= 0:
				var p := sk.get_bone_global_pose(i)
				p.basis = Basis(_up, deg_to_rad(-TWIST * 0.5 * st)) * p.basis
				sk.set_bone_global_pose(i, p)
	# Neck and head back up, eyes ahead.
	for n in ["Neck", "Head"]:
		var i := int(_b[n])
		if i < 0:
			continue
		var p := sk.get_bone_global_pose(i)
		p.basis = Basis(_left, deg_to_rad(-LEAN * 0.45)) * p.basis
		if st > 0.0 and n == "Head":
			p.basis = Basis(_up, deg_to_rad(TWIST * st)) * p.basis       # (still looking ahead)
		sk.set_bone_global_pose(i, p)
	# The legs: each knee bent so the foot is back where it was.
	for side in ["Left", "Right"]:
		_leg(sk, int(_b[side + "UpperLeg"]), int(_b[side + "LowerLeg"]), int(_b[side + "Foot"]), feet[side])
	if st > 0.0:
		# The arms: the left reaching forward and down, the forearm on a little further (slightly
		# bent); the right drawn back and down, the forearm bent hard forward and up (the
		# weapon ready by the hip).
		_aim(sk, "LeftUpperArm", "LeftLowerArm", _fwd * 0.8 - _up * 0.5 + _left * 0.1, st)
		_aim(sk, "LeftLowerArm", "LeftHand", _fwd * 0.95 - _up * 0.12 - _left * 0.08, st)
		_aim(sk, "RightUpperArm", "RightLowerArm", -_fwd * 0.42 - _up * 0.88 - _left * 0.22, st)
		_aim(sk, "RightLowerArm", "RightHand", _fwd * 0.85 + _up * 0.3 - _left * 0.12, st)


## Turns bone `b` so it points from its joint towards `dir` (to child `c`), by the share `w`.
func _aim(sk: Skeleton3D, b_name: String, c_name: String, dir: Vector3, w: float) -> void:
	var b := int(_b.get(b_name, -1))
	var c := int(_b.get(c_name, -1))
	if b < 0 or c < 0:
		return
	var bp := sk.get_bone_global_pose(b)
	var now := sk.get_bone_global_pose(c).origin - bp.origin
	if now.length() < 1e-4:
		return
	var q := Quaternion.IDENTITY.slerp(Quaternion(now.normalized(), dir.normalized()), w)
	sk.set_bone_global_pose(b, Transform3D(Basis(q) * bp.basis, bp.origin))


## Two-bone IK: thigh and shin turned so the ankle reaches `foot`'s origin, the knee forward;
## the foot keeps its animated turn.
func _leg(sk: Skeleton3D, upper: int, lower: int, foot_i: int, foot: Transform3D) -> void:
	if upper < 0 or lower < 0 or foot_i < 0:
		return
	var up_pose := sk.get_bone_global_pose(upper)
	var lo_pose := sk.get_bone_global_pose(lower)
	var ft_pose := sk.get_bone_global_pose(foot_i)
	var s := up_pose.origin
	var a := s.distance_to(lo_pose.origin)
	var b := lo_pose.origin.distance_to(ft_pose.origin)
	var t := foot.origin
	var dv := t - s
	var d := clampf(dv.length(), 0.05, a + b - 0.001)
	var x := dv.normalized()
	var pole := _fwd - x * _fwd.dot(x)
	if pole.length() < 1e-4:
		pole = _fwd
	pole = pole.normalized()
	var cos_a := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var knee := s + x * a * cos_a + pole * a * sqrt(1.0 - cos_a * cos_a)
	var turn_u := Quaternion((lo_pose.origin - s).normalized(), (knee - s).normalized())
	sk.set_bone_global_pose(upper, Transform3D(Basis(turn_u) * up_pose.basis, s))
	lo_pose = sk.get_bone_global_pose(lower)
	ft_pose = sk.get_bone_global_pose(foot_i)
	var turn_l := Quaternion((ft_pose.origin - lo_pose.origin).normalized(), (s + x * d - lo_pose.origin).normalized())
	sk.set_bone_global_pose(lower, Transform3D(Basis(turn_l) * lo_pose.basis, lo_pose.origin))
	ft_pose = sk.get_bone_global_pose(foot_i)
	sk.set_bone_global_pose(foot_i, Transform3D(foot.basis, ft_pose.origin))
