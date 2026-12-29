class_name BodyAura
extends MeshInstance3D
## The paladin's active aura: ghostly light surrounding his whole body (shaders/body_aura.gdshader),
## a look for each; the old one fades out before the new one comes. A quad facing the camera
## through the middle of him; every frame, once he is posed, his bones are laid on it as thick
## lines, so the light keeps to his arms and legs in every movement and streams off behind him
## as he runs.

const LOOK := {
	# Retribution: a wobbling ghostly fire, yellow at him and orange at its tongues.
	"retribution_aura": {"inner": Color(1.0, 0.78, 0.25), "outer": Color(1.0, 0.36, 0.05), "width": 0.27, "fire": 1.0,
		"speed": 1.0, "wobble": 0.045, "body": 0.35, "feet": 0.0, "show": 0.46},
	# Devotion: calm silver light, hardly torn.
	"devotion": {"inner": Color(0.96, 0.98, 1.0), "outer": Color(0.62, 0.72, 0.9), "width": 0.27, "fire": 0.3,
		"speed": 0.45, "wobble": 0.025, "body": 0.45, "feet": 0.0, "show": 0.24},
	# Vigor: blue-green, gathered round his feet, streaming.
	"vigor_aura": {"inner": Color(0.45, 1.0, 0.85), "outer": Color(0.05, 0.6, 0.75), "width": 0.32, "fire": 0.7,
		"speed": 0.9, "wobble": 0.05, "body": 0.35, "feet": 1.0, "show": 0.65}}
## Bones joined by thick lines, m thick (his plate over them).
const LIMBS := [["Head", "Neck", 0.15], ["UpperChest", "Hips", 0.2], ["LeftUpperArm", "RightUpperArm", 0.13],
	["LeftUpperArm", "LeftLowerArm", 0.1], ["LeftLowerArm", "LeftHand", 0.085], ["RightUpperArm", "RightLowerArm", 0.1],
	["RightLowerArm", "RightHand", 0.085], ["LeftUpperLeg", "LeftLowerLeg", 0.12], ["LeftLowerLeg", "LeftFoot", 0.1],
	["RightUpperLeg", "RightLowerLeg", 0.12], ["RightLowerLeg", "RightFoot", 0.1], ["LeftFoot", "LeftToes", 0.075],
	["RightFoot", "RightToes", 0.075]]
const FOLLOW := 14.0               ## how fast the light follows his limbs, per s (at once, it jerked with every step)
const STREAM := 0.035              ## m it streams back for every m/s he runs

var _m := ShaderMaterial.new()
var _id := ""                      ## the aura shown
var _on := 0.0
var _lean := Vector3.ZERO
var _skel: Skeleton3D
var _limb: Array[Vector3] = []     ## the lines' ends from his hips, following the bones a little late
var _dt := 0.0                     ## since they last followed


static func keep(p: Player) -> void:
	if not p.has_node("BodyAura"):
		var r := BodyAura.new()
		r.name = "BodyAura"
		p.add_child(r)


func _ready() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2(2.7, 3.1)
	mesh = q
	_m.shader = load("res://shaders/body_aura.gdshader")
	_m.render_priority = 1             # (after water)
	material_override = _m
	visible = false


func _process(dt: float) -> void:
	var p := get_parent() as Player
	var id := p.aura if not p.stats.dead and p.stats.has_buff(p.aura) else ""
	if id != _id and _on <= 0.0:
		_id = id
		if LOOK.has(id):
			for k: String in LOOK[id]:
				if k != "show":
					_m.set_shader_parameter(k, LOOK[id][k])
	_on = move_toward(_on, 1.0 if id == _id and LOOK.has(id) else 0.0, dt * 3.0)
	visible = _on > 0.0 and p.model != null and p.model.is_visible_in_tree()
	var sk: Skeleton3D = p.model._skel if p.model else null
	if sk != _skel:
		if _skel and is_instance_valid(_skel) and _skel.skeleton_updated.is_connected(_place):
			_skel.skeleton_updated.disconnect(_place)
		_skel = sk
		if _skel:
			_skel.skeleton_updated.connect(_place)
	if not visible:
		_limb.clear()
		return
	_dt += dt
	_lean = _lean.lerp(-p.velocity * STREAM, 1.0 - exp(-6.0 * dt))
	_m.set_shader_parameter("strength", float(LOOK[_id].show) * _on)
	if _skel == null:
		_place()


## His bones on the quad, seen from the camera, once the skeleton has been posed.
func _place() -> void:
	var p := get_parent() as Player
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if not visible or cam == null or p == null or p.model == null:
		return
	var hips := p.model.bone_global("Hips")
	if hips == Vector3.INF:
		visible = false
		return
	var eye := cam.global_position
	var turn := cam.global_basis.orthonormalized()
	global_transform = Transform3D(turn, hips)
	var depth := maxf((hips - eye).dot(-turn.z), 0.1)
	var on_quad := func(at: Vector3) -> Vector2:
		var ray := at - eye
		var hit := eye + ray * depth / maxf(ray.dot(-turn.z), 0.05) - hips
		return Vector2(hit.dot(turn.x), hit.dot(turn.y))
	var seg := PackedVector4Array()
	var thick := PackedFloat32Array()
	var fresh := _limb.size() != LIMBS.size() * 2
	if fresh:
		_limb.resize(LIMBS.size() * 2)
	var near := 1.0 if fresh else 1.0 - exp(-FOLLOW * _dt)
	_dt = 0.0
	for i in LIMBS.size():
		var l: Array = LIMBS[i]
		var a := p.model.bone_global(l[0])
		var b := p.model.bone_global(l[1])
		if a == Vector3.INF:
			a = hips
		if b == Vector3.INF:
			b = a
		_limb[i * 2] = _limb[i * 2].lerp(a - hips, near)
		_limb[i * 2 + 1] = _limb[i * 2 + 1].lerp(b - hips, near)
		var qa: Vector2 = on_quad.call(hips + _limb[i * 2])
		var qb: Vector2 = on_quad.call(hips + _limb[i * 2 + 1])
		seg.append(Vector4(qa.x, qa.y, qb.x, qb.y))
		thick.append(float(l[2]))
	_m.set_shader_parameter("seg", seg)
	_m.set_shader_parameter("thick", thick)
	_m.set_shader_parameter("floor_y", (on_quad.call(p.global_position) as Vector2).y)
	_m.set_shader_parameter("lean", Vector2(_lean.dot(turn.x), _lean.dot(turn.y)))
