class_name RobeLegs
extends SkeletonModifier3D
## Under a long robe (a mage's, priest's...): the knees bend less after the animation, so a leg
## kicking back in the run stays inside the skirt (the boot and calf came out through its back).
## The lower legs' rotation eased toward their rest by KEEP, the thighs' swing by THIGH_KEEP (at
## 0.45 of the knees' bend the calf and boot still came out through the back on every stride).

const KEEP := 0.25                ## of the knee's bend that stays
const THIGH_KEEP := 0.75          ## of the thigh's swing that stays
const BONES := ["LeftLowerLeg", "RightLowerLeg"]
const THIGHS := ["LeftUpperLeg", "RightUpperLeg"]

var _bones: Array[int] = []
var _thighs: Array[int] = []
var anim: CharAnimator              ## whose state says when (Humanoid sets it)
var body: Node                      ## the Humanoid: its animator now (_anim)
var _amount := 0.0                  ## 0..1, eased: only walking and running (sitting at the fire
                                    ## the knees stayed bent: straightened, the feet rose in the air)


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for b in BONES:
		var i := sk.find_bone(b)
		if i >= 0:
			_bones.append(i)
	for b in THIGHS:
		var i := sk.find_bone(b)
		if i >= 0:
			_thighs.append(i)


## The body's animator as it is now (a rebuilt model gets a new one: one handed over once went
## stale, and its state stayed "idle" for good).
func _anim() -> CharAnimator:
	return body.anim if body and is_instance_valid(body) else anim


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var an := _anim()
	var moving := an != null and an._state in ["walk", "run"]
	_amount = move_toward(_amount, 1.0 if moving else 0.0, get_process_delta_time() * 4.0)
	if _amount <= 0.0:
		return
	for i in _bones + _thighs:
		var keep := KEEP if i in _bones else THIGH_KEEP
		var rest := sk.get_bone_rest(i).basis.get_rotation_quaternion()
		var now := sk.get_bone_pose_rotation(i)
		sk.set_bone_pose_rotation(i, now.slerp(rest.slerp(now, keep), _amount))
