class_name SpiritLegs
extends SkeletonModifier3D
## A spirit from the waist down (the djinn: Enemy._djinn_body): after the animation both legs
## are shrunk into the hip joints, so nothing of them shows under the wisp of smoke that takes
## their place.

const SHRINK := 0.02

var _legs: Array[int] = []


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for n in ["LeftUpperLeg", "RightUpperLeg"]:
		var b := sk.find_bone(n)
		if b >= 0:
			_legs.append(b)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for b in _legs:
		sk.set_bone_pose_scale(b, Vector3.ONE * SHRINK)
