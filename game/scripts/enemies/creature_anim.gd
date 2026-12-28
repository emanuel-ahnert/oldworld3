class_name CreatureAnim
extends RefCounted
## Plays a rigged creature's clips (tools/pipeline/creature_rig.py, tools/build_creatures.sh)
## through an AnimationTree, like CharAnimator for humanoids: idle, walk and run loops by speed
## (and the deaths, held on their last frame, the body lying on the ground) on the whole body;
## attack and hit as one-shots over them. Standing still a one-shot plays on the whole body;
## moving, only on the bones that aren't legs or the root (neck, head, chest, tail, claws), so
## the legs keep their gait instead of the creature sliding along in an attack pose.

const BLEND := 0.2
const LOOPS := ["idle", "walk", "run", "leap"]
const SHOTS := ["attack", "hit"]
const EXTRA_ATTACKS := ["attack2", "attack3", "stomp", "breath", "breath_low"]   ## other attacks a model may have (the bear's): one
                                                        ## "attack*" picked each time; "stomp" only asked for by name (the cyclops's Thunder Clap)
                                                        ## (breath_low: a dragon's breath on a fighter at its feet)
var _shots: Array = []
## Bones that stay on the gait while a one-shot plays on the move: the roots (quadruped Hips,
## bug Body, snake Root) and the legs (quadruped FL_up..HR_lo, bug Leg0L_0..).
const ROOTS := ["Hips", "Body", "Root"]

var player: AnimationPlayer
var tree: AnimationTree
var speeds := {"walk": 1.0, "run": 2.0}   ## m/s of each loop at rate 1 (<model>_rig.json)
var size := 1.0                         ## the model's scale: a bigger one's steps are longer
var max_rate := 2.6                     ## a loop's fastest playback
var dead := false
var _state := "idle"
var _loco: AnimationNodeTransition
var _shot_until := 0.0
var _shot := ""
var _dead_until := 0.0
var _skip := 0
var _on_move := ""                      ## the one attack that needs no legs (the bear's bite), for blows on the move
var _acc := 0.0
var _scene: Node3D
## The model's bounding sphere (m, measured once it is in the world): a dragon's feet are far
## out of the picture while its head fills the screen, and a creature counted as unseen there
## stood frozen in its rest pose (a biter's mouth sticking out of its head).
var _radius := -1.0
var _lift := 0.5
var _posed := false


static func _is_leg(bone: String) -> bool:
	return bone.begins_with("Leg") or (bone.length() > 3 and bone.substr(0, 2) in ["FL", "FR", "HL", "HR"] and bone[2] == "_")


## The animator for a rigged creature scene, or null for a static (procedural) one. Without
## `with_tree` the clips play straight on the AnimationPlayer (test line-ups of single clips).
static func attach(scene: Node, glb_path: String, with_tree := true) -> CreatureAnim:
	var players := scene.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return null
	var ca := CreatureAnim.new()
	ca.player = players[0]
	ca._scene = scene as Node3D
	if glb_path.get_file().begins_with("bear") and ca.player.has_animation("attack3"):
		ca._on_move = "attack3"
	var json := glb_path.get_basename() + ".json"
	if FileAccess.file_exists(json):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(json))
		if d is Dictionary:
			for k: String in d:
				ca.speeds[k] = maxf(float(d[k]), 0.1)
	for n in ca.player.get_animation_list():
		ca.player.get_animation(n).loop_mode = Animation.LOOP_LINEAR if n in LOOPS else Animation.LOOP_NONE
	if not with_tree:
		return ca
	ca.player.stop()
	ca._build_tree(scene)
	# Herds don't breathe in step.
	ca.tree.advance(randf() * ca.player.get_animation("idle").length)
	ca._skip = randi() % 4
	return ca


func _build_tree(scene: Node) -> void:
	var skel: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var bt := AnimationNodeBlendTree.new()
	_loco = AnimationNodeTransition.new()
	_loco.xfade_time = BLEND
	var states := ["idle", "walk", "run", "death"]
	if player.has_animation("death2"):
		states.append("death2")
	if player.has_animation("leap"):
		states.append("leap")
	for i in states.size():
		_loco.add_input(states[i])
		var a := AnimationNodeAnimation.new()
		a.animation = states[i]
		bt.add_node(states[i], a)
	bt.add_node("loco", _loco)
	for i in states.size():
		bt.connect_node("loco", i, states[i])
	bt.add_node("speed", AnimationNodeTimeScale.new())
	bt.connect_node("speed", 0, "loco")
	# Whole body (under) and the bones above the legs (over), each with its own clip picker.
	bt.add_node("full", _shot_node(bt, "pick_full"))
	bt.connect_node("full", 0, "speed")
	bt.connect_node("full", 1, "pick_full")
	var upper := _shot_node(bt, "pick")
	upper.filter_enabled = true
	var root := player.get_node(player.root_node)
	var skel_path := String(root.get_path_to(skel))
	for i in skel.get_bone_count():
		var b := skel.get_bone_name(i)
		if b not in ROOTS and not _is_leg(b):
			upper.set_filter_path(NodePath(skel_path + ":" + b), true)
	bt.add_node("upper", upper)
	bt.connect_node("upper", 0, "full")
	bt.connect_node("upper", 1, "pick")
	bt.connect_node("output", 0, "upper")
	tree = AnimationTree.new()
	tree.tree_root = bt
	player.get_parent().add_child(tree)
	tree.root_node = tree.get_path_to(root)
	tree.anim_player = tree.get_path_to(player)
	# Advanced by tick() (level of detail by distance and visibility), not every frame.
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active = true
	# Idle from the start: the transition has no state until one is asked for, and _state
	# already says "idle", so a creature that never moved stood in its bare rest pose (no
	# breathing, a biter's mouth full size and sticking out of its head).
	tree.set("parameters/loco/transition_request", "idle")


func _shot_node(bt: AnimationNodeBlendTree, pick_name: String) -> AnimationNodeOneShot:
	if _shots.is_empty():
		_shots = SHOTS.duplicate()
		for x in EXTRA_ATTACKS:
			if player.has_animation(x):
				_shots.append(x)
	var pick := AnimationNodeTransition.new()
	for i in _shots.size():
		pick.add_input(_shots[i])
		var a := AnimationNodeAnimation.new()
		a.animation = _shots[i]
		bt.add_node(pick_name + "_" + _shots[i], a)
	bt.add_node(pick_name, pick)
	for i in _shots.size():
		bt.connect_node(pick_name, i, pick_name + "_" + _shots[i])
	var one := AnimationNodeOneShot.new()
	one.fadein_time = 0.08
	one.fadeout_time = 0.15
	return one


## Advances the clips: every frame up close, every 2nd or 4th frame further away, not at all
## off screen or far away (dozens of creatures per zone; skinning them all cost 5 FPS). A dying
## creature always plays its fall to the end.
func tick(dt: float, pos: Vector3) -> void:
	if tree == null:
		return
	_acc += dt
	if _radius < 0.0 and _scene and _scene.is_inside_tree():
		_measure(pos)
	var cam := tree.get_viewport().get_camera_3d()
	var step := 1
	if cam and _posed:
		var d := cam.global_position.distance_to(pos)
		var seen := d < 4.0 or _in_view(cam, pos + Vector3(0, _lift, 0), maxf(_radius, 0.5))
		if (not seen or d > 90.0) and not (dead and _now() < _dead_until):
			return
		step = 1 if d < 25.0 else (2 if d < 50.0 else 4)
	_skip += 1
	if _skip % step != 0:
		return
	tree.advance(minf(_acc, 1.0))
	_acc = 0.0
	_posed = true                    # (the first frame always: never the bare rest pose)



func _measure(pos: Vector3) -> void:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in _scene.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var b := mi.global_transform * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		_radius = 0.5
		return
	_radius = box.size.length() * 0.5
	_lift = box.get_center().y - pos.y


## Any part of the sphere in the camera's view (the frustum's planes face outward).
static func _in_view(cam: Camera3D, c: Vector3, r: float) -> bool:
	for pl: Plane in cam.get_frustum():
		if pl.distance_to(c) > r:
			return false
	return true


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _set_state(st: String, blend := BLEND) -> void:
	if st != _state:
		_state = st
		_loco.xfade_time = blend
		tree.set("parameters/loco/transition_request", st)


## Ground speed (m/s): idle, walk or run, played at the rate that matches the speed. Starting
## to move during a whole-body attack hands the legs back to the gait.
func move(speed: float) -> void:
	if dead or tree == null:
		return
	var st := "idle"
	var rate := 1.0
	if speed > 0.1:
		st = "walk" if speed < 3.0 else "run"
		rate = clampf(speed / (float(speeds[st]) * maxf(size, 0.1)), 0.5, max_rate)
		if tree.get("parameters/full/active"):
			tree.set("parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	_set_state(st)
	tree.set("parameters/speed/scale", rate)


## In the air (a jump, a fall): the leap held, no steps; true if the model has one.
func leap() -> bool:
	if dead or tree == null or not player.has_animation("leap"):
		return false
	_set_state("leap", 0.14)
	tree.set("parameters/speed/scale", 1.0)
	return true


## A one-shot ("attack", "hit"); a hit does not cut off an attack.
## When a clip's blow lands (s after its start): a little before the middle of the clip.
## ("attack": of the one shot() picked last.)
func impact(clip: String) -> float:
	if clip == "attack" and _shot.begins_with("attack"):
		clip = _shot
	if tree == null or not player.has_animation(clip):
		return 0.3
	return clampf(player.get_animation(clip).length * 0.42, 0.15, 0.7)


func shot(clip: String) -> void:
	if dead or tree == null or not player.has_animation(clip):
		return
	if clip == "attack":
		# One of its attacks, at random (the bear: a left swipe, a right swipe, a bite).
		clip = _shots.filter(func(c): return String(c).begins_with("attack")).pick_random() if _on_move == "" or _state == "idle" else _on_move
	if clip == "hit" and String(_shot).begins_with("attack") and _now() < _shot_until:
		return
	_shot = clip
	_shot_until = _now() + player.get_animation(clip).length - 0.12
	tree.set("parameters/pick/transition_request", clip)
	tree.set("parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if _state == "idle":
		tree.set("parameters/pick_full/transition_request", clip)
		tree.set("parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	elif tree.get("parameters/full/active"):
		tree.set("parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


func die() -> void:
	if tree == null:
		return
	dead = true
	var clip := "death2" if randf() < 0.5 and player.has_animation("death2") else "death"
	for o in ["full", "upper"]:
		tree.set("parameters/%s/request" % o, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	_set_state(clip, 0.1)
	tree.set("parameters/speed/scale", 1.0)
	_dead_until = _now() + player.get_animation(clip).length + 0.5


func reset() -> void:
	if tree == null:
		return
	dead = false
	_shot_until = 0.0
	for o in ["full", "upper"]:
		tree.set("parameters/%s/request" % o, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_set_state("idle", 0.0)
