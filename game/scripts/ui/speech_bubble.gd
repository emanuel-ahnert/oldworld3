class_name SpeechBubble
extends CanvasLayer
## A cartoon speech bubble over someone speaking (Villager.say): white words on black, rounded,
## with a tail pointing down at the speaker, above the name over the head. It follows the
## speaker on screen, hides when the speaker is behind the camera or far away, and fades out
## after its time.

const FONT := 17
const MAX_W := 300.0             ## px: longer words wrap
const TAIL := 12.0               ## px the tail reaches down
const FAR := 45.0                ## m: past this, no bubble
const FADE := 0.4

var speaker: Node3D
var height := 2.15               ## m over the speaker's feet: where the tail points (the name's foot)
var name_h := 0.0                ## how high the name over the head stands (Label3D, fixed_size: its own metres); the bubble is clear of it
const GAP := 6.0                 ## px between the name and the tail's tip
var _panel: PanelContainer
var _label: Label
var _tail: Control
var _until := 0.0
var _size_at := -1               ## frame the text changed: wrapped text gets its height a frame or two late
var _last_size := Vector2.ZERO


func _init() -> void:
	layer = 1                        # (under the HUD's windows)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.88)
	sb.border_color = Color(1, 1, 1, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", FONT)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)
	_tail = Control.new()
	_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tail.draw.connect(_draw_tail)
	add_child(_tail)
	visible = false


const LINGER := 1.3               ## every line shown this much longer than its reading time


## Says `text` for `seconds` (by default long enough to read it).
func show_text(text: String, seconds := 0.0) -> void:
	_label.text = text
	# Wrapped at MAX_W only when it is longer (a short line keeps its own width).
	var w := _label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if w > MAX_W else TextServer.AUTOWRAP_OFF
	_label.custom_minimum_size.x = MAX_W if w > MAX_W else 0.0
	_panel.reset_size()
	# (all 30% longer than they were: the longer lines were gone before they were read)
	_until = Combatant.now() + LINGER * (seconds if seconds > 0.0 else clampf(2.5 + text.length() * 0.06, 3.0, 9.0))
	# Hidden for its first frames, until its size and place have settled: it showed off its
	# place for a frame and slid onto the speaker.
	_size_at = Engine.get_process_frames()
	_last_size = Vector2.ZERO
	_panel.modulate.a = 0.0
	_tail.modulate.a = 0.0
	_place()


func _process(_dt: float) -> void:
	var left := _until - Combatant.now()
	if left <= -FADE or not is_instance_valid(speaker):
		visible = false
		return
	var a := clampf(1.0 + left / FADE, 0.0, 1.0) if left < 0.0 else 1.0
	_place()
	var s := _panel.get_combined_minimum_size()
	if _size_at >= 0:
		if s != _last_size or Engine.get_process_frames() - _size_at < 3:
			_last_size = s
			a = 0.0                    # (still settling)
		else:
			_size_at = -1
	_panel.modulate.a = a
	_tail.modulate.a = a


func _place() -> void:
	var cam := speaker.get_viewport().get_camera_3d() if speaker and speaker.is_inside_tree() else null
	if cam == null:
		visible = false
		return
	var at := speaker.global_position + Vector3(0, height, 0)
	if cam.is_position_behind(at) or cam.global_position.distance_to(at) > FAR:
		visible = false
		return
	visible = true
	# (the name keeps its size on screen, but that size goes with the window's height)
	var lift := name_h * speaker.get_viewport().get_visible_rect().size.y / (2.0 * tan(deg_to_rad(cam.fov) * 0.5)) + GAP if name_h > 0.0 else 0.0
	var p := cam.unproject_position(at) - Vector2(0, lift)
	var s := _panel.get_combined_minimum_size()
	_panel.size = s
	_panel.position = (p - Vector2(s.x * 0.5, s.y + TAIL)).round()
	_tail.position = p - Vector2(TAIL, TAIL + 2.0)
	_tail.size = Vector2(TAIL * 2.0, TAIL + 2.0)
	_tail.queue_redraw()


## The tail: a black wedge from the bubble's bottom edge down to the speaker, outlined in white
## on its two slanted sides; the bubble's border is painted over where they meet (one piece).
func _draw_tail() -> void:
	var w := TAIL * 2.0
	var tip := Vector2(TAIL * 0.7, TAIL + 2.0)
	var pts := PackedVector2Array([Vector2(w * 0.25, 0), Vector2(w * 0.75, 0), tip])
	_tail.draw_colored_polygon(pts, Color(0, 0, 0, 0.88))
	_tail.draw_line(Vector2(w * 0.25, 0), tip, Color(1, 1, 1, 0.9), 2.0, true)
	_tail.draw_line(Vector2(w * 0.75, 0), tip, Color(1, 1, 1, 0.9), 2.0, true)
	_tail.draw_line(Vector2(w * 0.25 + 1.5, 1.0), Vector2(w * 0.75 - 1.5, 1.0), Color(0, 0, 0, 0.88), 3.0)      # (over the border)
