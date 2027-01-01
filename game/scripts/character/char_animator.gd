class_name CharAnimator
extends RefCounted
## Animation tree for humanoids on the shared skeleton (hero, bandits, goblins):
## locomotion (idle, walk, run, jump, sit, death) on the whole body; attacks, casts and hit
## reactions as one-shots. Standing still a one-shot plays on the whole body (the hips and legs
## drive the blow); moving, only on the upper body so the legs keep running. Two one-shots fire
## together for that: the whole-body one under the upper-body one, and the whole-body one fades
## out as soon as the character starts moving.

const UPPER := ["Spine", "Chest", "UpperChest", "Neck", "Head",
	"LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
const LOOPING := ["idle", "walk", "run", "ready", "cast_loop", "hold2h", "swim", "tread", "rain_dance"]
const ARMS := ["LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
## Ground speed (m/s) each locomotion clip covers at playback rate 1, so feet don't slide:
## rate = speed / CLIP_SPEED. Printed by tools/pipeline/anim_dev.py on export ("speed").
const CLIP_SPEED := {"run": 7.0, "walk": 1.6}
## The hand-keyed jump clip (0.65 s, tucked after 0.12 s, last pose held) over the ~0.8 s in the air.
const JUMP_RATE := 0.8
## The blows play faster than keyed, so they land soon after the key (0.33-0.36 s; IMPACT).
const SHOT_RATE := {"attack1": 1.25, "attack2": 1.25, "attack3": 1.1, "strike": 1.5}
## ("spell": one place for all the gestures of CastClips, its clip put in as one is played)
const SHOTS := ["attack1", "attack2", "attack3", "strike", "hit", "cast", "release", "seal", "vow", "spell"]
## One-shots that blend in and out more softly than a blow ([in, out] s).
const SOFT := {"seal": [0.14, 0.3], "vow": [0.18, 0.35]}
## Standing states: one-shots play on the whole body here.
const STANDING := ["idle", "ready"]
## Whirlwind (warrior): the upper body holds a pose taken from a slash with the arms swung out
## (WHIRL_CLIP at WHIRL_AT of its length) while the hero's model spins (player.gd).
const WHIRL_CLIP := "attack2"
static var WHIRL_AT := 0.6

const FADE := [0.06, 0.15]
var _ones: Array[AnimationNodeOneShot] = []

signal shot_started(name: String)

var tree: AnimationTree
var lib: AnimationLibrary       ## the body's clips
var _state := "idle"
var _loco: AnimationNodeTransition
var _shot := ""             ## the last one-shot started
var _has := {}               ## clip name -> true for the clips this body has
var keep_arms_in_air := false ## staff wielders: no arm swing in the jump (Humanoid)


func _init(body: Node3D) -> void:
	var ap: AnimationPlayer = body.find_children("*", "AnimationPlayer", true, false)[0]
	var skel: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	lib = ap.get_animation_library("")
	SwimClips.add(lib, skel, String(ap.get_node(ap.root_node).get_path_to(skel)))
	DanceClip.add(lib, skel, String(ap.get_node(ap.root_node).get_path_to(skel)))
	SealClip.add(lib, skel, String(ap.get_node(ap.root_node).get_path_to(skel)))
	CastClips.add(lib, skel, String(ap.get_node(ap.root_node).get_path_to(skel)))
	for n in lib.get_animation_list():
		_has[String(n)] = true
	for n in lib.get_animation_list():
		lib.get_animation(n).loop_mode = Animation.LOOP_LINEAR if n in LOOPING or CastClips.LOOPS.has(String(n)) else Animation.LOOP_NONE
	ap.stop()

	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeTransition.new()
	loco.xfade_time = 0.2
	_loco = loco
	var states := ["idle", "walk", "run", "death"]
	for extra in ["jump", "sit", "ready", "death2", "swim", "tread"]:
		if lib.has_animation(extra):
			states.append(extra)
	for i in states.size():
		loco.add_input(states[i])
		var a := AnimationNodeAnimation.new()
		a.animation = states[i]
		bt.add_node(states[i], a)
	bt.add_node("loco", loco)
	for i in states.size():
		bt.connect_node("loco", i, states[i])
	var ts := AnimationNodeTimeScale.new()
	bt.add_node("speed", ts)
	bt.connect_node("speed", 0, "loco")
	# Staff wielders keep their arms still in a jump (the jump's arm swing tipped the staff over
	# backward): the idle pose on the arms over the jump (keep_arms_in_air).
	var ai := AnimationNodeAnimation.new()
	ai.animation = "idle"
	bt.add_node("arms_idle", ai)
	var arms := AnimationNodeBlend2.new()
	arms.filter_enabled = true
	var root0 := ap.get_node(ap.root_node)
	var skel_path0 := String(root0.get_path_to(skel))
	for b in ARMS:
		if skel.find_bone(b) >= 0:
			arms.set_filter_path(NodePath(skel_path0 + ":" + b), true)
	bt.add_node("arms_mix", arms)
	bt.connect_node("arms_mix", 0, "speed")
	bt.connect_node("arms_mix", 1, "arms_idle")

	# Two-handed weapons (set_two_handed): both arms in the two-handed hold over the gait and the
	# stance; the swings (one-shots) play over it.
	var arms_out := "arms_mix"
	if lib.has_animation("hold2h"):
		var h2 := AnimationNodeAnimation.new()
		h2.animation = "hold2h"
		bt.add_node("hold2h", h2)
		var hm := AnimationNodeBlend2.new()
		hm.filter_enabled = true
		for b in ARMS:
			if skel.find_bone(b) >= 0:
				hm.set_filter_path(NodePath(skel_path0 + ":" + b), true)
		bt.add_node("hold2h_mix", hm)
		bt.connect_node("hold2h_mix", 0, "arms_mix")
		bt.connect_node("hold2h_mix", 1, "hold2h")
		arms_out = "hold2h_mix"
		_has["hold2h"] = true

	# Whole body (under) and upper body (over), each with its own clip picker.
	bt.add_node("full", _shot_node(bt, "pick_full"))
	bt.connect_node("full", 0, arms_out)
	bt.connect_node("full", 1, "pick_full_rate")
	var one := _shot_node(bt, "pick")
	one.filter_enabled = true
	var root := ap.get_node(ap.root_node)
	var skel_path := String(root.get_path_to(skel))
	for b in UPPER:
		if skel.find_bone(b) >= 0:
			one.set_filter_path(NodePath(skel_path + ":" + b), true)
	bt.add_node("oneshot", one)
	# Casting (set_cast): the channelling loop over the whole body (casting needs standing still),
	# under the one-shots so the release plays over it.
	if lib.has_animation("cast_loop"):
		var ca := AnimationNodeAnimation.new()
		_cast_node = ca
		ca.animation = "cast_loop"
		bt.add_node("cast_loop", ca)
		bt.add_node("cast_mix", AnimationNodeBlend2.new())
		bt.connect_node("cast_mix", 0, "full")
		bt.connect_node("cast_mix", 1, "cast_loop")
		bt.connect_node("oneshot", 0, "cast_mix")
		_has["cast_loop"] = true
	else:
		bt.connect_node("oneshot", 0, "full")
	bt.connect_node("oneshot", 1, "pick_rate")
	# Over everything: the Whirlwind pose on the upper body, faded in and out (set_whirl).
	var whirl_out := "oneshot"
	if lib.has_animation(WHIRL_CLIP):
		lib.add_animation("whirl", _pose_of(lib.get_animation(WHIRL_CLIP), WHIRL_AT))
		var wa := AnimationNodeAnimation.new()
		wa.animation = "whirl"
		bt.add_node("whirl", wa)
		var mix := AnimationNodeBlend2.new()
		mix.filter_enabled = true
		for b in UPPER:
			if skel.find_bone(b) >= 0:
				mix.set_filter_path(NodePath(skel_path + ":" + b), true)
		bt.add_node("whirl_mix", mix)
		bt.connect_node("whirl_mix", 0, "oneshot")
		bt.connect_node("whirl_mix", 1, "whirl")
		whirl_out = "whirl_mix"
		_has["whirl"] = true
	bt.connect_node("output", 0, whirl_out)

	tree = AnimationTree.new()
	tree.tree_root = bt
	ap.get_parent().add_child(tree)
	tree.root_node = tree.get_path_to(root)
	tree.anim_player = tree.get_path_to(ap)
	tree.active = true


## A looping one-key clip: `src` held at `frac` of its length.
static func _pose_of(src: Animation, frac: float) -> Animation:
	var t := src.length * frac
	var out := Animation.new()
	out.length = 0.1
	out.loop_mode = Animation.LOOP_LINEAR
	for i in src.get_track_count():
		var ty := src.track_get_type(i)
		var j := out.add_track(ty)
		out.track_set_path(j, src.track_get_path(i))
		match ty:
			Animation.TYPE_ROTATION_3D:
				out.rotation_track_insert_key(j, 0.0, src.rotation_track_interpolate(i, t))
			Animation.TYPE_POSITION_3D:
				out.position_track_insert_key(j, 0.0, src.position_track_interpolate(i, t))
			Animation.TYPE_SCALE_3D:
				out.scale_track_insert_key(j, 0.0, src.scale_track_interpolate(i, t))
			Animation.TYPE_VALUE:
				out.track_insert_key(j, 0.0, src.value_track_interpolate(i, t))
	return out


var _whirl := 0.0
var _cast := 0.0
var _cast_node: AnimationNodeAnimation
var _spell_nodes: Array[AnimationNodeAnimation] = []


## Casting a spell: the channelling loop fades in (0.15 s) and out again (call every frame).
## `clip`: another loop in its place (the shaman's rain_dance).
func set_cast(on: bool, dt: float, clip := "cast_loop") -> void:
	if not _has.get("cast_loop", false):
		return
	if on and _has.get(clip, false) and _cast_node.animation != StringName(clip):
		_cast_node.animation = clip
	var goal := 1.0 if on else 0.0
	if _cast == goal:
		return
	_cast = move_toward(_cast, goal, dt * 7.0)
	tree.set("parameters/cast_mix/blend_amount", _cast)


## Whirlwind pose on the upper body: fades toward `on` (call every frame while it changes).
func set_whirl(on: bool, dt: float) -> void:
	if not _has.get("whirl", false):
		return
	_whirl = move_toward(_whirl, 1.0 if on else 0.0, dt * 8.0)
	tree.set("parameters/whirl_mix/blend_amount", _whirl)


## A one-shot node whose shot input is a transition `pick` over the SHOTS clips.
func _shot_node(bt: AnimationNodeBlendTree, pick_name: String) -> AnimationNodeOneShot:
	var pick := AnimationNodeTransition.new()
	for i in SHOTS.size():
		pick.add_input(SHOTS[i])
		var a := AnimationNodeAnimation.new()
		a.animation = SHOTS[i] if SHOTS[i] != "spell" else "release"
		if SHOTS[i] == "spell":
			_spell_nodes.append(a)
		bt.add_node(pick_name + "_" + SHOTS[i], a)
	bt.add_node(pick_name, pick)
	for i in SHOTS.size():
		bt.connect_node(pick_name, i, pick_name + "_" + SHOTS[i])
	bt.add_node(pick_name + "_rate", AnimationNodeTimeScale.new())
	bt.connect_node(pick_name + "_rate", 0, pick_name)
	var one := AnimationNodeOneShot.new()
	one.fadein_time = FADE[0]
	one.fadeout_time = FADE[1]
	_ones.append(one)
	return one


## Locomotion: state idle/walk/run/death and playback rate (negative plays backward).
func set_move(state: String, rate := 1.0) -> void:
	if not _has.get(state, false):
		state = "idle" if state == "ready" else state      # bodies without the combat stance
	if state == "death":
		# Two deaths (backward, or onto the knees and forward); keep the one already playing.
		if _state.begins_with("death"):
			state = _state
		elif _has.get("death2", false) and randf() < 0.5:
			state = "death2"
	if state not in STANDING and tree.get("parameters/full/active"):
		# Started moving mid-swing: the legs go back to the gait, the arms finish the blow.
		tree.set("parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	if state != _state:
		# Into the jump almost at once (a slow blend makes it lag behind the take-off).
		_loco.xfade_time = 0.05 if state == "jump" else (0.1 if _state == "jump" else 0.2)      # (landing: straight back into the run)
		_state = state
		tree.set("parameters/loco/transition_request", state)
		tree.set("parameters/arms_mix/blend_amount", 1.0 if state == "jump" and keep_arms_in_air else 0.0)
	tree.set("parameters/speed/scale", rate)


## How far a looping clip is, 0..1 (RobeLegs: the skirt in step with the legs).
func phase(clip: String) -> float:
	return phase_of(clip, clip)


## The same for the clip that plays in `node` now (the casting loop's).
func phase_of(node: String, clip: String) -> float:
	var at: Variant = tree.get("parameters/%s/current_position" % node)
	var length := lib.get_animation(clip).length if lib.has_animation(clip) else 0.0
	return fposmod(float(at) / length, 1.0) if at != null and length > 0.0 else 0.0


## The one-shot playing on the whole body ("" when none does) and how far it is, 0..1.
func whole_shot() -> String:
	return _shot if tree.get("parameters/full/active") else ""


func shot_phase() -> float:
	var at: Variant = tree.get("parameters/pick_full_%s/current_position" % ("spell" if CastClips.SHOTS.has(_shot) else _shot))
	var length := lib.get_animation(_shot).length if lib.has_animation(_shot) else 0.0
	return clampf(float(at) / length, 0.0, 1.0) if at != null and length > 0.0 else 0.0


## How far a clip played once (the jump) is, 0..1, its end held.
func once_phase(clip: String) -> float:
	var at: Variant = tree.get("parameters/%s/current_position" % clip)
	var length := lib.get_animation(clip).length if lib.has_animation(clip) else 0.0
	return clampf(float(at) / length, 0.0, 1.0) if at != null and length > 0.0 else 0.0


## The casting loop over it all: its clip and its share.
func cast_clip() -> String:
	return String(_cast_node.animation) if _cast_node else ""


func cast_share() -> float:
	return _cast


## Standing (idle or the combat stance) with no one-shot playing (SneakPose's ready stance).
func standing_still() -> bool:
	return _state in STANDING and not tree.get("parameters/oneshot/active")


## One-shot (SHOTS): on the whole body when standing, else on the upper body only.
func play_shot(name: String) -> void:
	if name == "hit" and _shot != "hit" and tree.get("parameters/oneshot/active"):
		return               # a flinch doesn't cut off a swing or a cast
	_shot = name
	for one in _ones:
		one.fadein_time = SOFT.get(name, FADE)[0]
		one.fadeout_time = SOFT.get(name, FADE)[1]
	shot_started.emit(name)
	tree.set("parameters/oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if not _has.get(name, false):
		name = "attack1" if name == "attack3" else name    # bodies exported before attack3
	if CastClips.SHOTS.has(name) and _has.get(name, false):
		for n in _spell_nodes:
			n.animation = name
		name = "spell"
	elif CastClips.SHOTS.has(name):
		name = "release"
	tree.set("parameters/pick/transition_request", name)
	tree.set("parameters/pick_rate/scale", shot_rate(name))
	if _state in STANDING:
		tree.set("parameters/pick_full/transition_request", name)
		tree.set("parameters/pick_full_rate/scale", shot_rate(name))
		tree.set("parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	elif tree.get("parameters/full/active"):
		tree.set("parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


## When a swing's blow lands (s after its start): the frame where the blade meets the target
## (tools/pipeline/skeleton.py, 25 fps; as keyed, before SHOT_RATE). Damage and the hit sound wait for it.
const IMPACT := {"attack1": 0.44, "attack2": 0.44, "attack3": 0.36, "strike": 0.54, "offhand": 0.35}      # (offhand: OffhandStab)


static func impact(name: String) -> float:
	return float(IMPACT.get(name, 0.3)) / shot_rate(name)


static func shot_rate(name: String) -> float:
	return float(SHOT_RATE.get(name, 1.0))


## Two-handed weapons in combat: the arms take the two-handed hold (the hold2h clip) under the
## swings, `amount` 0..1 (Humanoid eases it in and out).
func set_two_handed(amount: float) -> void:
	if _has.get("hold2h", false):
		tree.set("parameters/hold2h_mix/blend_amount", amount)


## A melee swing playing (the staff then swings with the hand, Humanoid._staff_update).
## The arms only hanging or going with the gait: no blow, no spell, no jump, no death (HandHold).
func arms_free() -> bool:
	return _state in ["idle", "ready", "walk", "run"] and _cast <= 0.0 \
			and not (_shot != "hit" and tree.get("parameters/oneshot/active"))


## The arms busy with a spell: being cast, or let go (a two-hander's haft is left to one hand).
func gesturing() -> bool:
	return _cast > 0.3 or ((CastClips.SHOTS.has(_shot) or _shot in ["release", "seal", "vow"]) and tree.get("parameters/oneshot/active"))


## The left hand closed in the gesture now (CastClips.FIST).
func left_fist() -> bool:
	if _cast > 0.5:
		return CastClips.FIST.has(cast_clip())
	if not CastClips.FIST.has(_shot) or not tree.get("parameters/oneshot/active"):
		return false
	var at: Variant = tree.get("parameters/pick_spell/current_position")
	return at != null and float(at) >= float(CastClips.FIST[_shot]) * lib.get_animation(_shot).length


func at_rest() -> bool:
	return _state == "idle"


func swinging() -> bool:
	return _shot in ["attack1", "attack2", "attack3", "strike"] and tree.get("parameters/oneshot/active")


func is_dead_state() -> bool:
	return _state.begins_with("death")
