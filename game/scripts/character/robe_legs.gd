class_name RobeLegs
extends SkeletonModifier3D
## Under a long robe (a mage's, priest's...): the knees bend less after the animation, so a leg
## kicking back in the run stays inside the skirt (the boot and calf came out through its back).
## The lower legs' and the thighs' rotation eased toward their rest by KEEP.

##
## The skirt itself moves like cloth: in each clip it takes its place from Blender's cloth simulation
## (tools/pipeline/robe_sim.py: a tile a frame, by the angle round the body and the height), which
## shaders/cloth lays over where the bones put it, in step with the clip. And it swings after the body
## when he sets off, stops or turns (_swing).

## What stays of [the knee's bend, the thigh's swing] in each clip, as in the simulation (robe_sim.py).
const KEEP := {"walk": [0.8, 1.0], "run": [0.36, 0.78], "jump": [0.32, 0.42]}
const SIM := {
	"idle": preload("res://assets/characters/mh/male/gear/robe_idle.exr"),
	"ready": preload("res://assets/characters/mh/male/gear/robe_ready.exr"),
	"walk": preload("res://assets/characters/mh/male/gear/robe_walk.exr"),
	"run": preload("res://assets/characters/mh/male/gear/robe_run.exr"),
	"jump": preload("res://assets/characters/mh/male/gear/robe_jump.exr"),
	"cast_loop": preload("res://assets/characters/mh/male/gear/robe_cast_loop.exr"),
	"cast": preload("res://assets/characters/mh/male/gear/robe_cast.exr"),
	"release": preload("res://assets/characters/mh/male/gear/robe_release.exr"),
	"attack1": preload("res://assets/characters/mh/male/gear/robe_attack1.exr"),
	"attack2": preload("res://assets/characters/mh/male/gear/robe_attack2.exr"),
	"attack3": preload("res://assets/characters/mh/male/gear/robe_attack3.exr"),
	"strike": preload("res://assets/characters/mh/male/gear/robe_strike.exr"),
}
const STATES := ["idle", "ready", "walk", "run", "jump"]
const ROWS := 28                  ## a tile's (ROBE_ROWS in shaders/cloth)
const PARTS := ["gear/cloth_robe", "gear/ornate_robe"]
const FAR := 45.0                 ## m from the camera: standing there, the bones alone do
const SWING := 0.03               ## m the hem lags for each m/s gained or lost, at most SWING_MAX
const SWING_MAX := 0.13
const TURN := 0.05                ## radians it lags for each radian/s, at most TURN_MAX
const TURN_MAX := 0.25
const HIPS := 1.008               ## the simulated body's hips (m up); a woman's or a child's skirt is scaled to theirs
const EASE := 5.0                 ## a second: as fast as the animator goes from one gait into the next
const BONES := ["LeftLowerLeg", "RightLowerLeg"]
const THIGHS := ["LeftUpperLeg", "RightUpperLeg"]

var _bones: Array[int] = []
var _thighs: Array[int] = []
var anim: CharAnimator              ## whose state says when (Humanoid sets it)
var body: Node                      ## the Humanoid: its animator now (_anim)
var _amount := {"idle": 1.0, "ready": 0.0, "walk": 0.0, "run": 0.0, "jump": 0.0}     ## 0..1, eased: none of
                                    ## them sitting at the fire (straightened, the feet rose in the air)
var _blow := 0.0                    ## 0..1, eased: a one-shot on the whole body
var _blow_clip := ""
var _slots: Array[String] = ["idle", "walk"]      ## the clips in the shader's two places
var _still := true                  ## the skirt's materials told that it hangs by the bones
var _last := Transform3D()          ## where the body was, its speed (quick and slow to follow), the hem's swing
var _last_set := false
var _quick := Vector3.ZERO
var _slow := Vector3.ZERO
var _turning := 0.0
var _sway := Vector3.ZERO           ## (x, z m; the turn in radians)
var _sway_speed := Vector3.ZERO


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
	var dt := get_process_delta_time()
	var knee := 1.0
	var thigh := 1.0
	var sum := 0.0
	for c: String in STATES:
		# (as fast as the animator goes: into the jump at once)
		var ease := 20.0 if an != null and an._state == "jump" else (10.0 if _amount.jump > 0.0 else EASE)
		_amount[c] = move_toward(_amount[c], 1.0 if an != null and an._state == c else 0.0, dt * ease)
		if c in KEEP:
			sum += _amount[c]
	_skirt(an, dt, sum > 0.0)
	if sum <= 0.0:
		return
	for c: String in KEEP:
		var k: float = _amount[c] / maxf(sum, 1.0)
		knee -= (1.0 - KEEP[c][0]) * k
		thigh -= (1.0 - KEEP[c][1]) * k
	for i in _bones + _thighs:
		var rest := sk.get_bone_rest(i).basis.get_rotation_quaternion()
		var now := sk.get_bone_pose_rotation(i)
		sk.set_bone_pose_rotation(i, rest.slerp(now, knee if i in _bones else thigh))


## Tells the robe's shader which clips show most, how far each is and how much of it shows.
func _skirt(an: CharAnimator, dt: float, moving: bool) -> void:
	if an == null or not is_instance_valid(an.tree):
		return
	var sk := get_skeleton()
	var cam := get_viewport().get_camera_3d()
	if not moving and cam and cam.global_position.distance_to(sk.global_position) > FAR:
		_last_set = false
		if not _still:
			_still = true
			for m in _materials():
				m.set_shader_parameter("skirt", Vector4.ZERO)
		return
	_still = false
	_swing(sk.global_transform.orthonormalized(), dt)
	# As the animator lays them over each other: the states, a blow over them, casting over both.
	var shot := an.whole_shot()
	if shot != "" and shot != "hit":             # (a flinch hardly moves the legs)
		_blow_clip = shot
		_blow = move_toward(_blow, 1.0, dt / CharAnimator.FADE[0])
	else:
		_blow = move_toward(_blow, 0.0, dt / CharAnimator.FADE[1])
	var cast := an.cast_share()
	var sum := 0.0
	for c: String in STATES:
		sum += _amount[c]
	var shares := {}
	for c: String in STATES:
		if _amount[c] > 0.0:
			shares[c] = _amount[c] / maxf(sum, 1.0) * (1.0 - _blow) * (1.0 - cast)
	# (A spell's gestures have older clips' legs, and with them their skirts: CastClips.)
	var legs := CastClips.legs_of(_blow_clip)
	if _blow > 0.0 and SIM.has(legs):
		shares[legs] = _blow * (1.0 - cast)
	legs = CastClips.legs_of(an.cast_clip())
	if cast > 0.0 and SIM.has(legs):
		shares[legs] = cast
	# The two that show most, each staying in its place while it does.
	var all := 0.0
	for c: String in shares:
		all += shares[c]
	var two: Array = shares.keys()
	two.sort_custom(func(a: String, b: String) -> bool: return shares[a] > shares[b])
	two = two.slice(0, 2)
	for c: String in two:
		if c not in _slots:
			_slots[1 if _slots[0] in two else 0] = c
	var a: float = shares.get(_slots[0], 0.0)
	var b: float = shares.get(_slots[1], 0.0)
	var up := all / maxf(a + b, 0.0001)
	var at := Vector4(_phase(an, _slots[0]), a * up, _phase(an, _slots[1]), b * up)
	for m in _materials():
		for i in 2:
			var place: String = ["skirt_a", "skirt_b"][i]
			if m.get_shader_parameter(place) != SIM[_slots[i]]:
				m.set_shader_parameter(place, SIM[_slots[i]])
				m.set_shader_parameter("skirt_size", sk.get_bone_global_rest(sk.find_bone("Hips")).origin.y / HIPS)
		m.set_shader_parameter("skirt", at)
		m.set_shader_parameter("skirt_sway", _sway)


func _materials() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for part: String in PARTS:
		var mi := body._layers.get(part) as MeshInstance3D if body else null
		var m := mi.material_override as ShaderMaterial if mi else null
		if m:
			out.append(m)
	return out


## How far a clip is, 0..1 of its tiles; one played once stops on its last.
func _phase(an: CharAnimator, clip: String) -> float:
	if clip == "cast_loop":
		return an.phase_of(clip, an.cast_clip())
	if clip in STATES and clip != "jump":
		return an.phase(clip)
	var n := float(SIM[clip].get_height() / ROWS / 2)
	var done := an.once_phase("jump") if clip == "jump" else (an.shot_phase() if clip == CastClips.legs_of(an._shot) else 1.0)
	return done * (n - 1.0) / n


## The hem swinging after the body: behind when he sets off, on ahead when he stops, round when he turns.
func _swing(now: Transform3D, dt: float) -> void:
	if dt <= 0.0:
		return
	var moved := now.origin - _last.origin
	if not _last_set or moved.length() > 3.0:          # (new here, or set down elsewhere)
		_last = now
		_last_set = true
		_quick = Vector3.ZERO
		_slow = Vector3.ZERO
		_sway = Vector3.ZERO
		_sway_speed = Vector3.ZERO
		return
	moved.y = 0.0
	var turned := _last.basis.z.signed_angle_to(now.basis.z, Vector3.UP)
	_last = now
	_quick = _quick.lerp(moved / dt, 1.0 - exp(-20.0 * dt))
	_slow = _slow.lerp(_quick, 1.0 - exp(-4.0 * dt))
	_turning = lerpf(_turning, turned / dt, 1.0 - exp(-20.0 * dt))
	var lag := (now.basis.inverse() * (_slow - _quick) * SWING).limit_length(SWING_MAX)
	var goal := Vector3(lag.x, lag.z, clampf(-_turning * TURN, -TURN_MAX, TURN_MAX))
	var h := minf(dt, 0.05) / 2.0
	for i in 2:                                        # (a spring that swings past a little)
		_sway_speed += ((goal - _sway) * 90.0 - _sway_speed * 9.0) * h
		_sway += _sway_speed * h
