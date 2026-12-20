class_name LootLog
extends PanelContainer
## What the hero has looted lately (Player.looted): a small window left of the hero, beside
## the middle of the screen, no taller than max_height (Hud keeps it off the action bars), a line per item in its rarity's colour (the same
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
var max_height := 1e9              ## px; past it the oldest lines go


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.045, 0.72)
	sb.border_color = Color(0.55, 0.45, 0.25, 0.6)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	add_theme_stylebox_override("panel", sb)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 0)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	var head := HBoxContainer.new()            # "Loot" and the money on one line (it is short)
	head.add_theme_constant_override("separation", 14)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(head)
	head.add_child(_label("Loot", Color(0.95, 0.82, 0.5), 14))
	_money_label = _label("", Color(1.0, 0.86, 0.45), 14)
	_money_label.visible = false
	head.add_child(_money_label)
	visible = false
	modulate.a = 0.0


func _label(text: String, col: Color, size := 15) -> Label:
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
		while _rows.size() > ROWS or (_rows.size() > 1 and _height() > max_height):
			var gone: Label = _rows.pop_front()[2]
			_box.remove_child(gone)
			gone.queue_free()
	visible = true
	modulate.a = 1.0


## The window's height with the lines it has now (worked out here: the containers resize later).
func _height() -> float:
	var sep := _box.get_theme_constant("separation")
	var y := 0.0
	var n := 0
	for c in _box.get_children():
		if c is Control and (c as Control).visible:
			y += (c as Control).get_minimum_size().y
			n += 1
	var sb := get_theme_stylebox("panel")
	return y + sep * maxi(0, n - 1) + sb.get_minimum_size().y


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
