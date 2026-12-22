class_name DanceClip
extends RefCounted
## The shaman's rain dance ("rain_dance", loops over LEN s), keyed here on each body's own rest
## pose like SwimClips (generated motions barely lifted their feet). Eight stamping steps, one a
## beat, the knees lifted high in turn: bent forward with the arms spread low for the first
## ones, then up, leaning back, both arms raised to the sky, and down again.

const BEATS := 8
const BEAT := 0.42
const LEN := BEATS * BEAT
const KEYS_PER_BEAT := 8


static func add(lib: AnimationLibrary, skel: Skeleton3D, skel_path: String) -> void:
	if lib.has_animation("rain_dance") or skel.find_bone("Hips") < 0:
		return
	var keys: Array = []
	var n := BEATS * KEYS_PER_BEAT
	for i in n + 1:
		keys.append([float(i) / n * LEN, _pose(float(i) / n)])
	var anim := SwimClips._clip(skel, skel_path, keys, LEN)
	_ground(anim, skel, skel_path, n)
	lib.add_animation("rain_dance", anim)


## The pose at `t` (0..1 of the dance).
static func _pose(t: float) -> Dictionary:
	var beat := fposmod(t * BEATS, BEATS)
	var u := beat - floorf(beat)
	var left := int(beat) % 2 == 0
	# A knee up, held a moment, and stamped down before the beat ends.
	var lift := smoothstep(0.0, 0.5, u) * (1.0 - smoothstep(0.68, 0.94, u))
	var up := smoothstep(0.15, 0.85, 0.5 - 0.5 * cos(TAU * t))      # 0 bent forward, 1 arms to the sky
	var bob := sin(TAU * u)
	var side := (1.0 if left else -1.0) * lift
	var turn := 14.0 * sin(TAU * t)
	var trunk := lerpf(15.0, -6.0, up) + 3.0 * lift
	var p := {"Hips": [[SwimClips.BX, lerpf(8.0, -2.0, up)], [SwimClips.BY, 3.0 * side], [SwimClips.BZ, turn]],
		"Spine": [[SwimClips.BX, trunk], [SwimClips.BY, -3.0 * side]],
		"Chest": [[SwimClips.BX, trunk], [SwimClips.BZ, 5.0 * side]],
		"Neck": [[SwimClips.BX, lerpf(4.0, -10.0, up)]],
		"Head": [[SwimClips.BX, lerpf(6.0 + 6.0 * bob, -22.0, up)]]}
	p.merge(SwimClips._arms(lerpf(34.0, 150.0, up) + 8.0 * bob, lerpf(-34.0, -24.0, up), lerpf(58.0, 22.0, up) - 8.0 * bob))
	for s in ["Left", "Right"]:
		var l := lift if (s == "Left") == left else 0.0
		p.merge(SwimClips._leg(s, 16.0 + 58.0 * l, 30.0 + 66.0 * l, 14.0 - 8.0 * l, -7.0))
	return p


## The hips' height at every key, so that the lowest foot stands on the ground.
static func _ground(anim: Animation, skel: Skeleton3D, skel_path: String, n: int) -> void:
	var feet: Array[int] = []
	for b in ["LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
		if skel.find_bone(b) >= 0:
			feet.append(skel.find_bone(b))
	var hips := skel.find_bone("Hips")
	var rot := {}
	for t in anim.get_track_count():
		rot[skel.find_bone(String(anim.track_get_path(t)).get_slice(":", 1))] = t
	var up_in := (skel.get_bone_global_rest(hips) * skel.get_bone_rest(hips).affine_inverse()).basis.inverse() * Vector3.UP
	var tr := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(tr, NodePath(skel_path + ":Hips"))
	anim.track_set_interpolation_type(tr, Animation.INTERPOLATION_LINEAR)
	anim.track_set_interpolation_loop_wrap(tr, true)
	for i in n:
		var time := float(i) / n * LEN
		var low := INF
		for f in feet:
			# (against that joint's own height at rest: ankle and ball don't lie equally high)
			var x := Transform3D.IDENTITY
			var b := f
			while b >= 0:
				var l := skel.get_bone_rest(b)
				if rot.has(b):
					l.basis = Basis(anim.rotation_track_interpolate(rot[b], time)).scaled_local(l.basis.get_scale())
				x = l * x
				b = skel.get_bone_parent(b)
			low = minf(low, x.origin.y - skel.get_bone_global_rest(f).origin.y)
		anim.position_track_insert_key(tr, time, skel.get_bone_rest(hips).origin - up_in * low)
