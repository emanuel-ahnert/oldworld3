class_name StealthSmoke
extends Node3D
## A rogue in stealth: grey smoke winding round his limbs, body and head (the see-through body
## alone looked odd). Small open cylinders of wind streaks (shaders/whirl, like Evocation's and
## Whirlwind's wind) along the bones, each on its bone so the smoke goes with him, each turning
## at its own drifting pace. set_on() fades it in and out.

## [from bone, to bone, radius (m), height past the bone's length (factor)]; "" to: the head
## (straight up from the neck, HEAD_H m).
const SEGMENTS := [
	["Hips", "Chest", 0.2, 1.15], ["Chest", "Neck", 0.22, 1.05], ["Neck", "", 0.14, 1.0],
	["LeftUpperArm", "LeftLowerArm", 0.085, 1.1], ["LeftLowerArm", "LeftHand", 0.07, 1.25],
	["RightUpperArm", "RightLowerArm", 0.085, 1.1], ["RightLowerArm", "RightHand", 0.07, 1.25],
	["LeftUpperLeg", "LeftLowerLeg", 0.11, 1.05], ["LeftLowerLeg", "LeftFoot", 0.085, 1.1],
	["RightUpperLeg", "RightLowerLeg", 0.11, 1.05], ["RightLowerLeg", "RightFoot", 0.085, 1.1],
]
const HEAD_H := 0.3
const TINT := Color(0.62, 0.64, 0.68, 0.75)
## Its colour (set before build): grey for stealth, near black violet for Shadow Form.
var tint := TINT

var _mats: Array[ShaderMaterial] = []
var _rings: Array[MeshInstance3D] = []
var _turn: Array[float] = []
var _pace: Array[float] = []
var _amount := 0.0
var _on := false
var _retarget := 0.0


## Smoke on this skeleton's bones (the nodes go under the skeleton).
func build(skel: Skeleton3D) -> void:
	var shader: Shader = load("res://shaders/whirl.gdshader")
	for seg: Array in SEGMENTS:
		var bi := skel.find_bone(seg[0])
		if bi < 0:
			continue
		var along := Vector3(0, HEAD_H, 0)
		if String(seg[1]) != "":
			var ci := skel.find_bone(seg[1])
			if ci < 0:
				continue
			# The child's place in the bone's own space (rest): the way and length to it.
			along = (skel.get_bone_global_rest(bi).affine_inverse() * skel.get_bone_global_rest(ci)).origin
		var length := along.length()
		if length < 0.02:
			continue
		for layer in 2:
			var cyl := CylinderMesh.new()
			var r: float = float(seg[2]) * (1.0 if layer == 0 else 1.35)
			cyl.bottom_radius = r
			cyl.top_radius = r * randf_range(1.05, 1.3)
			cyl.height = length * float(seg[3])
			cyl.cap_top = false
			cyl.cap_bottom = false
			cyl.radial_segments = 20
			cyl.rings = 3
			var m := ShaderMaterial.new()
			m.shader = shader
			m.set_shader_parameter("tint", Color(tint.r, tint.g, tint.b, tint.a * (1.0 if layer == 0 else 0.55)))
			m.set_shader_parameter("bands", 2.0 if layer == 0 else 3.0)
			m.set_shader_parameter("tilt", randf_range(0.5, 1.1))
			m.set_shader_parameter("seed", randf() * 100.0)
			m.set_shader_parameter("wobble", 0.25)
			cyl.material = m
			var mi := MeshInstance3D.new()
			mi.mesh = cyl
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# The cylinder's axis (Y) along the bone, centred on it.
			var y := along.normalized()
			var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
			var z := x.cross(y)
			mi.transform = Transform3D(Basis(x, y, z), along * 0.5)
			var att := BoneAttachment3D.new()
			att.bone_name = seg[0]
			skel.add_child(att)
			att.add_child(mi)
			_mats.append(m)
			_turn.append(randf())
			_pace.append(randf_range(0.25, 0.5) * (1.0 if randf() < 0.5 else -1.0))
			mi.visible = false
			_rings.append(mi)


func set_on(on: bool) -> void:
	_on = on
	set_process(true)


func clear() -> void:
	_amount = 0.0
	set_on(false)


func _process(dt: float) -> void:
	_amount = move_toward(_amount, 1.0 if _on else 0.0, dt * (2.5 if _on else 2.0))
	_retarget -= dt
	if _retarget <= 0.0:
		_retarget = randf_range(0.6, 1.4)
		for i in _pace.size():
			_pace[i] = signf(_pace[i]) * randf_range(0.2, 0.55)
	for i in _mats.size():
		_turn[i] += _pace[i] * dt
		_mats[i].set_shader_parameter("turn", _turn[i])
		_mats[i].set_shader_parameter("strength", _amount)
	for mi in _rings:
		mi.visible = _amount > 0.0
	if _amount <= 0.0 and not _on:
		set_process(false)
