class_name SwimClips
extends RefCounted
## The swimming clips, made here for each body from its own rest pose (not in the exported
## bodies: those would all have to be rebuilt and baked again). Keyed the way
## tools/pipeline/skeleton.py keys its clips: per bone, rotations about the rest pose's axes
## (Blender's X, Y, Z: right, back, up), each turned into the bone's own frame, so the same
## numbers fit every body on the shared skeleton (the base body, the MakeHuman heroes).
##   swim:  breaststroke (loops, SWIM_LEN s), the body nearly level in the water, the head
##          tilted up out of it: arms sweep out, pull in under the chest, shoot forward with the frog kick.
##   tread: treading water upright (loops, TREAD_LEN s): hands sculling out at the sides, the
##          legs slowly pedalling in turn.

const SWIM_LEN := 1.3
const TREAD_LEN := 1.6
## Ground speed the swim clip covers at rate 1 (one stroke a glide of ~2.7 m).
const SWIM_SPEED := 2.1

# Blender's axes in Godot's (glTF: x, z, -y).
const BX := Vector3(1, 0, 0)
const BY := Vector3(0, 0, -1)
const BZ := Vector3(0, 1, 0)


## Adds "swim" and "tread" to the body's library (shared by every copy of that body: once).
static func add(lib: AnimationLibrary, skel: Skeleton3D, skel_path: String) -> void:
	if lib.has_animation("swim") or skel.find_bone("Hips") < 0:
		return
	var keys: Array = []
	var fr := [0.0, 0.18, 0.38, 0.52, 0.68, 0.84, 1.0]
	#            arms: forward, out (- spread), elbow   legs: thigh, knee, ankle, adduct (- apart)   chest up
	# (the body nearly level, tipped 80°, the back arched: an arm forward ~150° from hanging
	# reaches ahead just under the water, less dips deeper)
	var sk := [[152, 0, 4, -6, 6, -45, 3, 0.0], [146, -42, 8, -6, 6, -45, 3, 0.3], [100, -32, 80, 22, 55, 5, -8, 0.8],
		[80, -10, 120, 50, 105, 25, -18, 1.0], [132, -4, 45, 28, 42, -10, -32, 0.5], [148, 0, 8, -2, 8, -40, 2, 0.1],
		[152, 0, 4, -6, 6, -45, 3, 0.0]]
	for i in fr.size():
		var k: Array = sk[i]
		keys.append([fr[i] * SWIM_LEN, _stroke(k)])
	lib.add_animation("swim", _clip(skel, skel_path, keys, SWIM_LEN))
	keys = []
	for i in 9:
		keys.append([i / 8.0 * TREAD_LEN, _tread(i / 8.0)])
	lib.add_animation("tread", _clip(skel, skel_path, keys, TREAD_LEN))


static func _stroke(k: Array) -> Dictionary:
	var up: float = k[7]
	# Nearly level in the water, the chest lifting a little on the pull, the head tilted well up.
	var p := {"Hips": [[BX, 80.0 - 5.0 * up]], "Spine": [[BX, -6.0 - 6.0 * up]], "Chest": [[BX, -6.0 - 5.0 * up]],
		"Neck": [[BX, -20.0]], "Head": [[BX, -45.0 + 8.0 * up]]}
	p.merge(_arms(k[0], k[1], k[2]))
	p.merge(_leg("Left", k[3], k[4], k[5], k[6]))
	p.merge(_leg("Right", k[3], k[4], k[5], k[6]))
	return p


static func _tread(t: float) -> Dictionary:
	var s := sin(TAU * t)
	var p := {"Hips": [[BX, 6.0]], "Chest": [[BX, -2.0 * s]], "Head": [[BX, -4.0]]}
	var sc := 28.0 * s                      # (the hands' sweep, out and in)
	p["LeftUpperArm"] = [[BY, -48.0], [BX, -32.0], [BZ, sc]]
	p["RightUpperArm"] = [[BY, 48.0], [BX, -32.0], [BZ, -sc]]
	p["LeftLowerArm"] = [[BX, -55.0 - 10.0 * s]]
	p["RightLowerArm"] = [[BX, -55.0 - 10.0 * s]]
	p.merge(_leg("Left", 32.0 + 16.0 * s, 72.0 + 22.0 * sin(TAU * t + 1.0), 12.0, -10.0))
	p.merge(_leg("Right", 32.0 - 16.0 * s, 72.0 - 22.0 * sin(TAU * t + 1.0), 12.0, -10.0))
	return p


static func _arms(fwd: float, out: float, elbow: float) -> Dictionary:
	return {"LeftUpperArm": [[BY, out], [BX, -fwd]], "RightUpperArm": [[BY, -out], [BX, -fwd]],
		"LeftLowerArm": [[BX, -elbow]], "RightLowerArm": [[BX, -elbow]]}


## One leg (skeleton.py _leg_pose): thigh forward, knee bend, ankle up, thighs in by adduct.
static func _leg(side: String, thigh: float, knee: float, ankle: float, adduct: float, shin_out := -1.0) -> Dictionary:
	var sx := 1.0 if side == "Left" else -1.0
	var ad := deg_to_rad(adduct)
	var axis := BX * cos(ad) + BZ * (sx * sin(ad))
	return {side + "UpperLeg": [[BY, sx * adduct], [BX, -thigh]],
		side + "LowerLeg": [[BY, sx * shin_out], [axis, knee]],
		side + "Foot": [[BY, sx * (-adduct - shin_out)], [BX, -ankle]]}


## A looping clip from [time, pose] keys: a rotation track per bone any key moves (the others
## at rest in every key, as skeleton.py's keyframe_pose leaves them).
static func _clip(skel: Skeleton3D, skel_path: String, keys: Array, length: float) -> Animation:
	var bones := {}
	for key: Array in keys:
		for b: String in (key[1] as Dictionary):
			if skel.find_bone(b) >= 0:
				bones[b] = true
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR
	for b: String in bones:
		var bi := skel.find_bone(b)
		var tr := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(tr, NodePath(skel_path + ":" + b))
		anim.track_set_interpolation_type(tr, Animation.INTERPOLATION_CUBIC)
		anim.track_set_interpolation_loop_wrap(tr, true)
		var g := skel.get_bone_global_rest(bi).basis.orthonormalized()
		var rest := skel.get_bone_rest(bi).basis.get_rotation_quaternion()
		for key: Array in keys:
			if is_equal_approx(float(key[0]), length) and keys.size() > 1:
				continue                    # (the loop's last key is its first again)
			var q := Quaternion.IDENTITY
			for e: Array in (key[1] as Dictionary).get(b, []):
				var a := (g.inverse() * (e[0] as Vector3)).normalized()
				q = Quaternion(a, deg_to_rad(float(e[1]))) * q
			anim.rotation_track_insert_key(tr, float(key[0]), rest * q)
	return anim
