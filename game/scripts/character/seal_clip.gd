class_name SealClip
extends RefCounted
## The paladin's two gestures with the weapon arm, both one-shots. "seal" (Holy Shield): the arm
## swings up in front of him and holds the weapon high, the chest opens and the head follows.
## "vow" (casting a seal): he brings the weapon up before his chest and bows his head over it,
## then straightens as the light rises round him. Keyed on each body's own rest pose like
## SwimClips; the shield arm and the legs keep what they are doing.

const LEN := 0.95
#               time  arm  out  elbow  trunk
const SEAL := [[0.0, 35.0, -30.0, 70.0, 4.0], [0.14, 90.0, -8.0, 60.0, 1.0], [0.3, 134.0, 14.0, 24.0, -5.0],
	[0.62, 137.0, 14.0, 20.0, -6.0], [0.8, 90.0, -8.0, 50.0, 0.0], [LEN, 40.0, -30.0, 65.0, 3.0]]
const VOW := [[0.0, 14.0, -12.0, 50.0, 3.0], [0.26, 24.0, 16.0, 88.0, 6.0], [0.48, 25.0, 18.0, 91.0, 6.0],
	[0.72, 22.0, 12.0, 80.0, -3.0], [LEN, 14.0, -10.0, 50.0, 1.0]]


static func add(lib: AnimationLibrary, skel: Skeleton3D, skel_path: String) -> void:
	_add(lib, skel, skel_path, "seal", SEAL)
	_add(lib, skel, skel_path, "vow", VOW)


static func _add(lib: AnimationLibrary, skel: Skeleton3D, skel_path: String, clip: String, poses: Array) -> void:
	if lib.has_animation(clip):
		return
	var keys := []
	for k: Array in poses:
		keys.append([k[0], _pose(k[1], k[2], k[3], k[4])])
	var last: Array = poses[-1]
	keys.append([LEN + 0.05, _pose(last[1], last[2], last[3], last[4])])      # (_clip leaves out a key at the very end)
	var anim := SwimClips._clip(skel, skel_path, keys, LEN + 0.1)
	for i in anim.get_track_count():
		anim.track_set_interpolation_loop_wrap(i, false)
	lib.add_animation(clip, anim)


static func _pose(arm: float, out: float, elbow: float, trunk: float) -> Dictionary:
	return {"Spine": [[SwimClips.BX, trunk * 0.5]], "Chest": [[SwimClips.BX, trunk]], "Head": [[SwimClips.BX, trunk * 2.0]],
		"RightUpperArm": [[SwimClips.BY, -out], [SwimClips.BX, -arm]], "RightLowerArm": [[SwimClips.BX, -elbow]],
		"RightHand": []}
