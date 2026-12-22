class_name OffhandStab
extends SkeletonModifier3D
## The off hand's strike (dual wield; Humanoid.offhand_stab): the main hand's own swing clips
## (CharAnimator) mirrored to the left, after the animation: shoulder, arm and wrist, and the
## chest that carries the blow (the main hand's turn of the hips goes into the waist: the legs
## stay as they are). The right arm keeps its own pose and rides along on the chest.

const TORSO := ["Spine", "Chest", "UpperChest", "Neck", "Head"]
const ARM := ["Shoulder", "UpperArm", "LowerArm", "Hand"]
const EASE_IN := 0.1               ## s
const EASE_OUT := 0.3
const AFTER := 0.24                ## s from the blow landing until it eases out (the follow-through)
const TORSO_BUSY := 0.4            ## the chest's share while the main hand swings too (Stormstrike)

var torso_share := 1.0             ## eased by Humanoid's `busy`
var busy := Callable()             ## -> bool: the main hand is swinging
var _anim: Animation
var _tracks := {}                  ## clip -> {bone name: rotation track}
var _clip := ""
var _t := 0.0                      ## s since the strike began
var _rate := 1.0
var _from := 0.0                   ## where in the clip it starts
var _land := 0.35


## Strikes with `clip` of `lib`, so that its blow (at `hit` s of the clip) lands after `land` s.
func strike(lib: AnimationLibrary, clip: String, hit: float, rate: float, land: float) -> void:
	if not lib.has_animation(clip):
		return
	_anim = lib.get_animation(clip)
	_clip = clip
	if not _tracks.has(clip):
		var by := {}
		for i in _anim.get_track_count():
			if _anim.track_get_type(i) == Animation.TYPE_ROTATION_3D:
				by[String(_anim.track_get_path(i).get_concatenated_subnames())] = i
		_tracks[clip] = by
	_rate = rate
	_land = land
	_from = maxf(0.0, hit - land * rate)
	_t = 0.0
	active = true
	set_process(true)


func _process(dt: float) -> void:
	_t += dt
	torso_share = move_toward(torso_share, TORSO_BUSY if busy.is_valid() and busy.call() else 1.0, dt * 6.0)
	if _t > _land + AFTER + EASE_OUT:
		active = false
		set_process(false)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _anim == null:
		return
	var w := smoothstep(0.0, EASE_IN, _t) * (1.0 - smoothstep(_land + AFTER, _land + AFTER + EASE_OUT, _t))
	if w <= 0.0:
		return
	var at := minf(_from + _t * _rate, _anim.length)
	var hips := sk.find_bone("Hips")
	for b: String in TORSO:
		var q := _mirrored(b, at)
		if b == "Spine" and hips >= 0:
			q = sk.get_bone_rest(hips).basis.get_rotation_quaternion().inverse() * _mirrored("Hips", at) * q
		_turn(sk, b, q, w * torso_share)
	for b: String in ARM:
		_turn(sk, "Left" + b, _mirrored("Right" + b, at), w)


## The clip's rotation of `bone` at `at`, mirrored left to right (the skeleton's rest is symmetric).
func _mirrored(bone: String, at: float) -> Quaternion:
	var tr := int(_tracks[_clip].get(bone, -1))
	var sk := get_skeleton()
	var i := sk.find_bone(bone)
	var q := _anim.rotation_track_interpolate(tr, at) if tr >= 0 else (sk.get_bone_rest(i).basis.get_rotation_quaternion() if i >= 0 else Quaternion.IDENTITY)
	return Quaternion(q.x, -q.y, -q.z, q.w)


func _turn(sk: Skeleton3D, bone: String, q: Quaternion, w: float) -> void:
	var i := sk.find_bone(bone)
	if i >= 0:
		sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(q.normalized(), w))
