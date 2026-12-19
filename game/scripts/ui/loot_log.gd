class_name LootLog
extends PanelContainer
## What the hero has looted lately (Player.looted): a small window left of the middle of the
## screen, beside where the combat text rises, a line per item in its rarity's colour (the same
## thing again counts up: "Healing Potion x2") and the money picked up meanwhile. It fades out
## when nothing has been looted for HOLD s, and starts afresh with the next loot.

const HOLD := 10.0
const FADE := 0.6
const ROWS := 8

var _box: VBoxContainer
var _money_label: Label
var _money := 0
var _rows: Array = []              ## [text, count, label], newest last
var _last := -1e9


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.045, 0.72)
	sb.border_color = Color(0.55, 0.45, 0.25, 0.6)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	add_theme_stylebox_override("panel", sb)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 1)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	var title := _label("Loot", Color(0.95, 0.82, 0.5), 15)
	_box.add_child(title)
	_money_label = _label("", Color(1.0, 0.86, 0.45), 15)
	_money_label.visible = false
	_box.add_child(_money_label)
	visible = false
	modulate.a = 0.0


func _label(text: String, col: Color, size := 16) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## An item looted (its name and colour), or money (`money` bronze, no text).
func add(text: String, col: Color, money := 0) -> void:
	if not _showing():
		_clear()
	_last = Combatant.now()
	if money > 0:
		_money += money
		_money_label.text = Items.money_text(_money)
		_money_label.visible = true
	if text != "":
		var row: Array = []
		for r: Array in _rows:
			if r[0] == text:
				row = r
		if row.is_empty():
			var l := _label(text, col)
			_box.add_child(l)
			row = [text, 0, l]
			_rows.append(row)
		else:
			_box.move_child(row[2], -1)          # (to the bottom: the newest)
			_rows.erase(row)
			_rows.append(row)
		row[1] = int(row[1]) + 1
		(row[2] as Label).text = text if int(row[1]) == 1 else "%s x%d" % [text, int(row[1])]
		while _rows.size() > ROWS:
			(_rows.pop_front()[2] as Label).queue_free()
	visible = true
	modulate.a = 1.0


func _showing() -> bool:
	return visible and Combatant.now() - _last < HOLD + FADE


func _clear() -> void:
	for r: Array in _rows:
		(r[2] as Label).queue_free()
	_rows.clear()
	_money = 0
	_money_label.visible = false


func _process(_dt: float) -> void:
	if not visible:
		return
	var idle := Combatant.now() - _last
	if idle > HOLD + FADE:
		visible = false
		_clear()
	elif idle > HOLD:
		modulate.a = 1.0 - (idle - HOLD) / FADE
