class_name MessageLog
extends Panel
## The message log in the bottom left corner (Hud places it: from the screen's edge to the camp
## fire's button, as high as the unit frames): what the hero was told, looted and heard lately,
## the newest at the bottom. The mouse wheel over it scrolls back; scrolled back it stays where
## it is, with a note when something new came in below. The mouse otherwise goes through it (a
## click or a camera drag begun over it works as anywhere).

const KEEP := 300                  ## lines
const FONT := 15
const TOLD := Color(1.0, 0.85, 0.35)
const SPEECH := Color(0.93, 0.93, 0.9)
const PLACE := Color(0.98, 0.72, 0.5)
const LEVEL := Color(0.6, 0.9, 1.0)
const DEATH := Color(1.0, 0.42, 0.36)
const MONEY := Color(1.0, 0.86, 0.45)

var _text: RichTextLabel
var _newer: Label
var _last := ""                    ## the newest line, and how many times it came in a row
var _count := 0
var _back := false                 ## scrolled back (asked of the bar as a line comes in, its range is a frame old)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.38)
	add_theme_stylebox_override("panel", sb)
	_text = RichTextLabel.new()
	_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_text.offset_left = 8
	_text.offset_right = -4
	_text.offset_top = 5
	_text.offset_bottom = -6
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.scroll_following = true
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("normal_font_size", FONT)
	_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_text.add_theme_constant_override("outline_size", 4)
	_text.get_v_scroll_bar().mouse_filter = Control.MOUSE_FILTER_IGNORE      # (shows the place only)
	add_child(_text)
	_newer = Label.new()
	_newer.text = "▼ newer messages"
	_newer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_newer.offset_top = -20
	_newer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_newer.add_theme_font_size_override("font_size", 13)
	_newer.add_theme_color_override("font_color", TOLD)
	var nb := StyleBoxFlat.new()
	nb.bg_color = Color(0.05, 0.04, 0.03, 0.9)
	_newer.add_theme_stylebox_override("normal", nb)
	_newer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_newer.visible = false
	add_child(_newer)


## A line; the same one again right after counts up ("Not enough mana (x3)").
func add(text: String, color := TOLD) -> void:
	if text.strip_edges() == "":
		return
	text = text.replace("\n", " ")
	if text == _last:
		_count += 1
		_text.remove_paragraph(_text.get_paragraph_count() - 1)
	else:
		_last = text
		_count = 1
	if _text.get_parsed_text() != "":
		_text.newline()
	_text.push_color(color)
	_text.add_text(text if _count == 1 else "%s (x%d)" % [text, _count])
	_text.pop()
	if not _back:
		# (Scrolled back, the oldest lines stay a while longer: taken off, the text would jump.)
		while _text.get_paragraph_count() > KEEP:
			_text.remove_paragraph(0)
	else:
		_newer.visible = true


func at_end() -> bool:
	var bar := _text.get_v_scroll_bar()
	return bar.value >= bar.max_value - bar.page - 2.0


func scroll(lines: float) -> void:
	_text.get_v_scroll_bar().value += lines * (FONT + 6)
	_back = not at_end()
	if not _back:
		_newer.visible = false


func _input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or not is_visible_in_tree() or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	if mb.button_index != MOUSE_BUTTON_WHEEL_UP and mb.button_index != MOUSE_BUTTON_WHEEL_DOWN:
		return
	# Not under an open window (the bags, the map): those scroll themselves.
	if not get_global_rect().has_point(mb.position) or get_viewport().gui_get_hovered_control() != null:
		return
	scroll(-3.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 3.0)
	get_viewport().set_input_as_handled()        # (the camera's zoom stays)
