class_name ArmClear
extends SkeletonModifier3D
## The hanging arms a little out from the body (Humanoid.set_dress sets `deg` by the armour's
## bulk): the clips hold the hands close at the thighs, and over a plate skirt or a coat they sank
## into it, a weapon in the fist through the fingers and the armour. Before every other change to
## the pose (the two-handed grip and the panic go after), so it turns only the clip's arms; it
## eases off in a swing (anim.swinging), where the arm is up and away anyway.

var deg := 8.0                     ## degrees each upper arm is turned out (about the body's forward axis)
var anim: CharAnimator
var body: Node                      ## the Humanoid: its animator now (_anim)

var _bones := {}
var _left := Vector3.RIGHT
var _up := Vector3.UP
var _fwd := Vector3.FORWARD
var _k := 1.0


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for b in ["LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm"]:
		_bones[b] = sk.find_bone(b)
	var rest := func(b: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(b)).origin
	_left = (rest.call("LeftUpperArm") - rest.call("RightUpperArm")).normalized()
	_up = (rest.call("Head") - rest.call("Hips")).normalized()
	_fwd = _left.cross(_up).normalized()


## The body's animator as it is now (a rebuilt model gets a new one: one handed over once went
## stale, and its state stayed "idle" for good).
func _anim() -> CharAnimator:
	return body.anim if body and is_instance_valid(body) else anim


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _bones.is_empty() or int(_bones.LeftUpperArm) < 0 or deg <= 0.0:
		return
	var an := _anim()
	var want := 0.0 if (an and an.swinging()) else 1.0
	_k = move_toward(_k, want, (get_process_delta_time() if is_inside_tree() else 0.016) * 5.0)
	if _k <= 0.0:
		return
	for side: float in [1.0, -1.0]:
		var pre := "Left" if side > 0.0 else "Right"
		var b := int(_bones[pre + "UpperArm"])
		var c := int(_bones[pre + "LowerArm"])
		var bp := sk.get_bone_global_pose(b)
		var dir := sk.get_bone_global_pose(c).origin - bp.origin
		if dir.length() < 1e-4:
			continue
		# Only a hanging arm (pointing down): one raised (a cast, a block) stays as it is.
		var down := clampf(-dir.normalized().dot(_up), 0.0, 1.0)
		if down < 0.3:
			continue
		var a := deg_to_rad(deg) * _k * minf(1.0, (down - 0.3) / 0.4)
		var q := Quaternion(_fwd, a)
		if (q * dir).dot(_left * side) < dir.dot(_left * side):
			q = Quaternion(_fwd, -a)
		sk.set_bone_global_pose(b, Transform3D(Basis(q) * bp.basis, bp.origin))
