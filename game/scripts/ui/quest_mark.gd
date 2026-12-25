class_name QuestMark
extends Label3D
## The yellow mark over someone's head (over the name, if there is one): "!" a quest to be had
## there, "?" one ready to hand in. It keeps its size on screen, as the names do, and makes room
## for a speech bubble. Who shows what: SideQuests.mark_of, Farm._mark, Quests.board_mark.

const YELLOW := Color(1.0, 0.82, 0.0)
const FAR := 60.0                ## m: past this, none

var bubble: SpeechBubble         ## the speaker's: no mark while it is up


## The mark `kind` ("!", "?" or "" none) over `who`, `height` m over its feet, clear of a name
## `name_h` high there (Villager._name_h). Made when first wanted.
static func put(who: Node3D, kind: String, height: float, name_h := 0.0, p_bubble: SpeechBubble = null) -> void:
	var m := who.get_node_or_null("QuestMark") as QuestMark
	if m == null:
		if kind == "":
			return
		m = QuestMark.new()
		m.name = "QuestMark"
		m.position.y = height
		m.offset.y = name_h / m.pixel_size
		who.add_child(m)
	m.bubble = p_bubble
	m.text = kind
	m._show()


func _init() -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fixed_size = true
	pixel_size = 0.0011
	font_size = 56
	outline_size = 14
	modulate = YELLOW
	outline_modulate = Color(0.12, 0.07, 0.0)
	vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	visibility_range_end = FAR
	no_depth_test = false


func _process(_dt: float) -> void:
	_show()


func _show() -> void:
	visible = text != "" and not (is_instance_valid(bubble) and bubble.visible)
