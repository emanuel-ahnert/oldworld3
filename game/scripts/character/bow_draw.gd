class_name BowDraw
extends SkeletonModifier3D
## Shooting a bow (Humanoid.bow_shot): after the animation, every frame, the bow arm reaches out
## toward the target at shoulder height and the string hand draws from the bow back to the cheek,
## then lets go. Two-bone IK by the law of cosines for each arm (as TwoHandGrip); the modifier's
## own `influence` eases it in and out over the clip below it.

const PALM := 0.07                 ## m from the wrist (the hand bone's origin) to the palm

## How far drawn (0: the string hand at the bow, 1: at the cheek); past 1 the release, the hand
## flicking back off the string.
var draw := 0.0
## How far the bow hand comes down from its usual aim (m per m of reach): a held shot (Aimed
## Shot) aims level; the quick shots' slight upward aim pointed it at the sky over a long cast.
var aim_drop := 0.0

var _bones := {}
var _right := Vector3.LEFT         ## body directions in skeleton space (from the rest pose)
var _up := Vector3.UP
var _fwd := Vector3.FORWARD


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for b in ["LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "Head", "Neck"]:
		_bones[b] = sk.find_bone(b)
	var rest := func(b: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(b)).origin
	_right = (rest.call("RightUpperArm") - rest.call("LeftUpperArm")).normalized()
	_up = (rest.call("Head") - rest.call("Hips")).normalized()
	_fwd = _up.cross(_right).normalized()
	var toes: Vector3 = rest.call("LeftToes") - rest.call("LeftFoot") if sk.find_bone("LeftToes") >= 0 else _fwd
	if _fwd.dot(toes) < 0.0:
		_fwd = -_fwd


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or int(_bones.get("RightHand", -1)) < 0 or int(_bones.get("LeftHand", -1)) < 0 or int(_bones.get("Head", -1)) < 0:
		return
	var ls := sk.get_bone_global_pose(_bones.LeftUpperArm).origin
	var rs := sk.get_bone_global_pose(_bones.RightUpperArm).origin
	var reach := _len(sk, "Left")
	# The bow hand: straight out ahead, a little across toward the middle, at shoulder height.
	var bow := ls + (_fwd * 0.97 - _right * 0.12 + _up * (0.06 - aim_drop)).normalized() * reach * 0.97
	_arm(sk, "Left", bow, ls - _right * 0.25 - _up * 0.45 + _fwd * 0.1)
	# The string hand: from the string at the bow to the cheek, then off it backward.
	var head := sk.get_bone_global_pose(_bones.Head).origin
	var cheek := head + _right * 0.07 - _up * 0.06 + _fwd * 0.06
	var nock := sk.get_bone_global_pose(_bones.LeftHand).origin - _fwd * 0.08 + _right * 0.04
	var k := clampf(draw, 0.0, 1.0)
	var hand := nock.lerp(cheek, k * k * (3.0 - 2.0 * k))
	if draw > 1.0:
		var r := clampf(draw - 1.0, 0.0, 1.0)
		hand = cheek - _fwd * 0.12 * r + _right * 0.08 * r
	_arm(sk, "Right", hand, rs + _right * 0.35 - _fwd * 0.3 + _up * 0.05)


func _len(sk: Skeleton3D, side: String) -> float:
	var s := sk.get_bone_global_pose(_bones[side + "UpperArm"]).origin
	var e := sk.get_bone_global_pose(_bones[side + "LowerArm"]).origin
	var w := sk.get_bone_global_pose(_bones[side + "Hand"]).origin
	return s.distance_to(e) + e.distance_to(w)


## One arm bent so its palm is at `target`, the elbow toward `pole` (skeleton space).
func _arm(sk: Skeleton3D, side: String, target: Vector3, pole: Vector3) -> void:
	var ub: int = _bones[side + "UpperArm"]
	var lb: int = _bones[side + "LowerArm"]
	var hb: int = _bones[side + "Hand"]
	var up_pose := sk.get_bone_global_pose(ub)
	var lo_pose := sk.get_bone_global_pose(lb)
	var hand_pose := sk.get_bone_global_pose(hb)
	var s := up_pose.origin
	var e0 := lo_pose.origin
	var w0 := hand_pose.origin
	var a := e0.distance_to(s)
	var b := w0.distance_to(e0)
	var wt := target - (target - s).normalized() * PALM
	var dv := wt - s
	var d := clampf(dv.length(), 0.05, a + b - 0.001)
	var x := dv.normalized()
	var p := pole - s
	var y := p - x * p.dot(x)
	if y.length() < 1e-4:
		y = -_up
	y = y.normalized()
	var cos_a := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var elbow := s + x * a * cos_a + y * a * sqrt(1.0 - cos_a * cos_a)
	var turn_u := Quaternion((e0 - s).normalized(), (elbow - s).normalized())
	sk.set_bone_global_pose(ub, Transform3D(Basis(turn_u) * up_pose.basis, s))
	lo_pose = sk.get_bone_global_pose(lb)
	hand_pose = sk.get_bone_global_pose(hb)
	var turn_l := Quaternion((hand_pose.origin - lo_pose.origin).normalized(), (wt - lo_pose.origin).normalized())
	sk.set_bone_global_pose(lb, Transform3D(Basis(turn_l) * lo_pose.basis, lo_pose.origin))
