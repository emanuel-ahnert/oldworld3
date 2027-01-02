class_name NameTag
extends Label3D
## A name over a head or a thing, seen or hidden as a whole: one look from the camera to it
## decides, and it fades. (Tested against the depth of the picture pixel by pixel, a wide name
## beside a house was cut off by the wall when seen from the side.) So it is drawn over everything,
## like the enemies' name plates.

const LOOK_EVERY := 0.12         ## s between two looks
const FADE := 7.0                ## 1/s
const SHORT := 0.35              ## m the look stops short of the name (the thing it stands on)

var head_drop := 0.0             ## m under the name that may be seen instead (a face under an awning); 0: the name's foot only
var _seen := false
var _look_in := 0.0
var _a := 0.0
var _full := 1.0                 ## the colours' own alpha
var _full_outline := 1.0


func _init() -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fixed_size = true
	pixel_size = 0.0011
	no_depth_test = true
	render_priority = 3              # (over light lying on the ground, under the enemies' plates)
	outline_render_priority = 2


func _ready() -> void:
	_full = modulate.a
	_full_outline = outline_modulate.a
	_look_in = randf() * LOOK_EVERY        # (not all of a town in the same frame)
	_fade_to(0.0)


func _process(dt: float) -> void:
	_look_in -= dt
	if _look_in <= 0.0:
		_look_in = LOOK_EVERY
		_seen = _in_sight()
	var want := 1.0 if _seen else 0.0
	if _a != want:
		_fade_to(move_toward(_a, want, FADE * dt))


func _fade_to(a: float) -> void:
	_a = a
	modulate.a = _full * a
	outline_modulate.a = _full_outline * a


func _in_sight() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_visible_in_tree():
		return false
	var from := cam.global_position
	var at := global_position
	if from.distance_to(at) > visibility_range_end or cam.is_position_behind(at):
		return false
	return _clear(from, at) or (head_drop > 0.0 and _clear(from, at - Vector3(0, head_drop, 0)))


## Nothing solid (ground, buildings, trunks) between.
func _clear(from: Vector3, to: Vector3) -> bool:
	var d := from.distance_to(to)
	if d <= SHORT:
		return true
	var q := PhysicsRayQueryParameters3D.create(from, to.move_toward(from, SHORT), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()
