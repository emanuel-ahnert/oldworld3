class_name SpellBook
extends CanvasLayer
## The abilities menu (N; Oldworld2 game-design 7.3): on the left the action bars' slots (the
## main bar, keys 1–6, and beside it the second bar, Shift+1–4, F1, F2) and the 3 passive slots, on the right the class's learned abilities and passives (the others appear
## when their level is reached); the learned perks (always on, no slot) on the left under the
## passive slots; details of the selected entry at the bottom. A passive works only while it is in a passive slot.
## The shaman has a third kind beside them: totems, with a slot for each school (Totem.SCHOOLS); a
## totem fits only its own school's, so choosing one with the keyboard puts it there at once.
## Keyboard first: Up/Down (W/S) move, Left/Right (A/D) switch between the two bars and sides, Space/Enter: on a known
## ability or passive puts it into the first free slot of its kind, or (none free, or already
## slotted) lets you pick the slot (one already slotted swaps places); on a slot takes it out.
## Esc cancels picking or closes; N closes. Pauses the game.
## Mouse: a left click picks a skill up (from the bars, the passive slots or the list; its icon
## hangs at the cursor), the next one on a slot puts it there, swapping with what is in it; a
## right click takes a skill off the bar (or drops the one picked up).
## "Set keys" (the button, or K): point at a bar's slot (mouse or cursor) and press a key, with
## Shift, Ctrl or Alt if wanted, to make it that slot's key (KeyBinds); Esc clears the slot's
## key; Esc elsewhere, the button again or N end it.

const GILT := Color(0.95, 0.8, 0.45)
const INK := Color(0.95, 0.92, 0.86)
const FADED := Color(0.55, 0.52, 0.47)

var player: Player
var _left: VBoxContainer
var _right: VBoxContainer
var _details: VBoxContainer
var _status: Label
var _title: Label
var _side := 1                  ## 0 = slots, 1 = abilities and passives
var _row := [0, 0]
var _pending := ""              ## ability id, passive or totem name waiting for a slot (picking mode)
var _pending_kind := ""         ## "active", "passive" or "totem"
var _keys := false              ## setting keys (KeyBinds)
var _held: TextureRect          ## the icon of the skill picked up, at the cursor
var _hint: Label
var _keys_button: Button
var _reset_button: Button


const DETAILS_H := 210


func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.07, 0.05, 0.92)
	st.border_color = Color(0.7, 0.55, 0.3)
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", st)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(1120, 0)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	_title = _label("", 28, GILT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	box.add_child(cols)
	_left = VBoxContainer.new()
	_left.custom_minimum_size = Vector2(690, 0)        # (three action bars side by side)
	cols.add_child(_left)
	_right = VBoxContainer.new()
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right.add_theme_constant_override("separation", 0)     # (the longest list: rows close, the window fits the screen)
	cols.add_child(_right)
	var sep := ColorRect.new()
	sep.color = Color(0.7, 0.55, 0.3, 0.6)
	sep.custom_minimum_size = Vector2(0, 1)
	box.add_child(sep)
	# The details in a fixed height (room for the longest text): growing with each text, the
	# centred window jumped up and down as the cursor went over the list.
	var dscroll := ScrollContainer.new()
	dscroll.custom_minimum_size = Vector2(0, DETAILS_H)
	dscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(dscroll)
	_details = VBoxContainer.new()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dscroll.add_child(_details)
	_status = _label("", 16, Color(1, 0.75, 0.5))
	box.add_child(_status)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	box.add_child(foot)
	_keys_button = Button.new()
	_keys_button.text = "Set keys"
	_keys_button.toggle_mode = true
	_keys_button.focus_mode = Control.FOCUS_NONE       # (every key is the page's)
	_keys_button.add_theme_font_size_override("font_size", 16)
	_keys_button.toggled.connect(func(on: bool): _set_keys(on))
	foot.add_child(_keys_button)
	_reset_button = Button.new()
	_reset_button.text = "Default keys"
	_reset_button.focus_mode = Control.FOCUS_NONE
	_reset_button.add_theme_font_size_override("font_size", 16)
	_reset_button.pressed.connect(func():
		KeyBinds.reset()
		player.loadout_changed.emit()
		_status.text = "The default keys are back."
		_refresh())
	foot.add_child(_reset_button)
	_hint = _label("", 14, FADED)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_hint)
	_held = TextureRect.new()
	_held.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_held.size = Vector2(40, 40)
	_held.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held.visible = false
	add_child(_held)
	visible = false


func _process(_dt: float) -> void:
	if _held.visible:
		_held.position = _held.get_global_mouse_position() + Vector2(10, 8)


func open() -> void:
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pending = ""
	_pending_kind = ""
	_status.text = ""
	_refresh()


func close() -> void:
	visible = false
	_pending = ""
	_pending_kind = ""
	_set_keys(false)
	get_tree().paused = false


## Right side: the class's abilities, then the passives ([kind, data]).
## Learned abilities and passives only (the rest stays hidden until its level).
func _entries() -> Array:
	var out: Array = []
	var lvl := player.stats.level
	for a in player.abilities():
		if lvl >= int(a.level):
			out.append(["active", a])
	for p: Array in AbilityText.PASSIVES.get(player.cls, []):
		if lvl >= int(p[0]):
			out.append(["passive", p])
	for tt: Array in player.totems():
		if lvl >= int(tt[0]):
			out.append(["totem", tt])
	# The abilities, then the passives, then the totems, each by the level they come at (the same level: as listed).
	var keys := []
	for i in out.size():
		var e: Array = out[i]
		keys.append([["active", "passive", "totem"].find(e[0]), int(e[1].level) if e[0] == "active" else int(e[1][0]), i])
	keys.sort_custom(func(x: Array, y: Array) -> bool:
		if x[0] != y[0]:
			return x[0] < y[0]
		if x[1] != y[1]:
			return x[1] < y[1]
		return x[2] < y[2])
	return keys.map(func(k: Array) -> Array: return out[k[2]])


## The learned perks (left side, under the passive slots: always on, so always "selected").
func _perks() -> Array:
	return player.perks().filter(func(p): return player.stats.level >= int(p[0]))


## The left side's rows: where the totem slots begin (after the passives'), and the perks.
const TOTEMS_AT := Player.SLOTS + Player.PASSIVE_SLOTS


func _perks_at() -> int:
	return TOTEMS_AT + (Totem.SCHOOLS.size() if not player.totems().is_empty() else 0)


func _count(side: int) -> int:
	return _perks_at() + _perks().size() if side == 0 else _entries().size()


## What kind of slot the left row i is ("perk": none).
func _slot_kind(i: int) -> String:
	return "active" if i < Player.SLOTS else "passive" if i < TOTEMS_AT else "totem" if i < _perks_at() else "perk"


## Left rows: 0..17 action slots (three columns: the main bar 0..5, the second bar 6..11, the
## third 12..17), then
## the passive slots, the totem slots (shaman), then the perks. Up/Down go along a bar's column; from its end on to the
## passives. While picking, only the matching group.
func _move(step: int) -> void:
	var bar := Player.BAR
	if _side == 0 and _pending != "" and _pending_kind == "totem":
		_row[0] = TOTEMS_AT + Totem.slot_of(_pending)      # (its only slot)
	elif _side == 0 and _pending != "" and _pending_kind == "passive":
		var n := Player.PASSIVE_SLOTS
		_row[0] = Player.SLOTS + (_row[0] - Player.SLOTS + step + n) % n
	elif _side == 0 and _pending != "":
		_row[0] = (_row[0] / bar) * bar + (_row[0] % bar + step + bar) % bar
	elif _side == 0 and _row[0] < Player.SLOTS:
		var r: int = _row[0] % bar + step
		if r >= bar:
			_row[0] = Player.SLOTS                  # down from a bar's last slot: the passives
		elif r < 0:
			_row[0] = _count(0) - 1
		else:
			_row[0] = (_row[0] / bar) * bar + r
	elif _side == 0 and _row[0] == Player.SLOTS and step < 0:
		_row[0] = bar - 1                           # up from the passives: the main bar's last
	elif _side == 0 and _row[0] == _count(0) - 1 and step > 0:
		_row[0] = 0
	else:
		_row[_side] = (_row[_side] + step + _count(_side)) % _count(_side)


## Left/Right: between the two bars' columns, else to the other side.
func _sideways(right: bool) -> void:
	if _side == 0 and _row[0] < Player.SLOTS:
		if right and _row[0] < Player.SLOTS - Player.BAR:
			_row[0] += Player.BAR
			return
		if not right and _row[0] >= Player.BAR:
			_row[0] -= Player.BAR
			return
	# The passive and the totem slots stand side by side.
	if _side == 0 and _pending == "" and _perks_at() > TOTEMS_AT:
		if right and _slot_kind(_row[0]) == "passive":
			_row[0] += Player.PASSIVE_SLOTS
			return
		if not right and _slot_kind(_row[0]) == "totem":
			_row[0] = mini(_row[0] - Player.PASSIVE_SLOTS, TOTEMS_AT - 1)
			return
	if _pending == "":
		_side = 1 - _side


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _refresh() -> void:
	_title.text = "%s — abilities" % Player.CLASSES[player.cls].name
	_reset_button.visible = _keys
	_hint.text = ("Point at a slot and press its key (Shift, Ctrl, Alt too)    Esc clears the slot's key    Esc elsewhere or N: done" if _keys
		else "Left click: pick up, then place or swap    Right click: take off the bar    Arrows and Space work too    K set keys    Esc or N close")
	_held.texture = Icons.get_icon(_pending_name()) if _pending != "" else null
	_held.visible = _held.texture != null
	for c in _left.get_children() + _right.get_children() + _details.get_children():
		c.queue_free()
	_left.add_child(_label("Action bars" + ("  — choose a slot" if _pending_kind == "active" else "  — setting keys" if _keys else ""), 18, GILT))
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 12)
	_left.add_child(bars)
	var cols: Array[VBoxContainer] = []
	for c in 3:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(_label(["Main bar", "Upper bar", "Third bar"][c], 14, FADED))
		bars.add_child(col)
		cols.append(col)
	for i in Player.SLOTS:
		var a := player.slot_ability(i)
		cols[i / Player.BAR].add_child(_entry_row(0, i, "%s   %s" % [Player.key_name(i), a.name if not a.is_empty() else "—"], "",
			INK if not a.is_empty() else FADED, String(a.get("name", "")), 15))
	var pair := HBoxContainer.new()                 # (the totems beside the passives: under them the window grew too tall)
	pair.add_theme_constant_override("separation", 12)
	_left.add_child(pair)
	var pcol := VBoxContainer.new()
	pcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pair.add_child(pcol)
	pcol.add_child(_label("Passive slots" + ("  — choose a slot" if _pending_kind == "passive" else ""), 18, GILT))
	if _perks_at() > TOTEMS_AT:
		var tcol := VBoxContainer.new()
		tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(tcol)
		tcol.add_child(_label("Totems", 18, GILT))
		for j in Totem.SCHOOLS.size():
			var tn: String = player.totem_loadout[j]
			var fits: bool = _pending_kind == "totem" and Totem.slot_of(_pending) == j
			tcol.add_child(_entry_row(0, TOTEMS_AT + j, tn.trim_suffix(" Totem") if tn != "" else "—", String(Totem.SCHOOLS[j]).capitalize(),
				GILT if fits else INK if tn != "" else FADED, tn, 20))
	for j in Player.PASSIVE_SLOTS:
		var nm: String = player.passive_loadout[j]
		pcol.add_child(_entry_row(0, Player.SLOTS + j, "◇   %s" % (nm if nm != "" else "—"), "", INK if nm != "" else FADED, nm))
	var perks := _perks()
	if not perks.is_empty():
		_left.add_child(_label("Perks", 18, GILT))
		for j in perks.size():
			_left.add_child(_entry_row(0, _perks_at() + j, "◆   %s" % perks[j][1], "always on", INK, perks[j][1]))
	_right.add_child(_label("Abilities", 18, GILT))
	var lvl := player.stats.level
	var entries := _entries()
	var headed := {}
	for k in entries.size():
		var e: Array = entries[k]
		if e[0] == "active":
			var a: Dictionary = e[1]
			var learned := lvl >= int(a.level)
			var s := player.slot_of(a.id)
			var where := ("key %s" % Player.key_name(s)) if s >= 0 else ""
			_right.add_child(_entry_row(1, k, a.name, where if learned else "level %d" % int(a.level), INK if learned else FADED))
		else:
			if not headed.has(e[0]):
				headed[e[0]] = true
				_right.add_child(_label("Passives" if e[0] == "passive" else "Totems", 18, GILT))
			var p: Array = e[1]
			var learned := lvl >= int(p[0])
			var ps := player.passive_loadout.find(p[1])
			var where := ("slot %d" % (ps + 1)) if ps >= 0 else ""
			if e[0] == "totem":
				where = Totem.school(p[1]) + (", chosen" if p[1] in player.totem_loadout else "")
			_right.add_child(_entry_row(1, k, p[1], where if learned else "level %d" % int(p[0]), INK if learned else FADED))
	_show_details()


func _entry_row(side: int, i: int, text: String, value: String, color: Color, icon_name := "_", font := 21) -> Control:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(0, 32 if side == 0 else 30)
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_STOP
	var on: bool = _side == side and _row[side] == i
	var gem := _label("◆" if on else "", 18, GILT)
	gem.custom_minimum_size = Vector2(22 if font >= 21 else 16, 0)
	h.add_child(gem)
	# The ability's or passive's icon before its name (dimmed when not learned yet).
	var tex := Icons.get_icon(text if icon_name == "_" else icon_name) if (icon_name != "") else null
	if tex:
		var icon := TextureRect.new()
		icon.texture = tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		icon.custom_minimum_size = Vector2(30, 30)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.modulate = Color.WHITE if color != FADED else Color(0.45, 0.45, 0.45)
		h.add_child(icon)
	var l := _label(text, font, GILT if on else color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = font < 21                         # (a long name in a bar's narrow column)
	h.add_child(l)
	if value != "":
		h.add_child(_label(value, 16, FADED))
	h.mouse_entered.connect(func():
		if _side != side or _row[side] != i:
			if _pending == "" or side == 0:
				_side = side
				_row[side] = i
				_refresh())
	h.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_side = side
			_row[side] = i
			if not _keys:
				_click(side, i, ev.button_index == MOUSE_BUTTON_RIGHT)
			_refresh())
	return h


func _show_details() -> void:
	var text := ""
	if _side == 0 and _slot_kind(_row[0]) == "totem":
		var tn: String = player.totem_loadout[_row[0] - TOTEMS_AT]
		text = "Empty totem slot (%s)." % Totem.SCHOOLS[_row[0] - TOTEMS_AT]
		for tt: Array in player.totems():
			if tt[1] == tn:
				text = "%s\nTotem, level %d\n%s" % [tt[1], int(tt[0]), AbilityText.fill(tt[2])]
	elif _side == 0 and _slot_kind(_row[0]) == "perk":
		var pk: Array = _perks()[_row[0] - _perks_at()]
		text = "%s\nPerk, level %d (always on, no slot)\n%s" % [pk[1], int(pk[0]), AbilityText.fill(pk[2])]
	elif _side == 0 and _row[0] >= Player.SLOTS:
		var nm: String = player.passive_loadout[_row[0] - Player.SLOTS]
		text = "Empty passive slot." if nm == "" else ""
		for p: Array in player.passives():
			if p[1] == nm:
				text = "%s\nPassive, level %d\n%s" % [p[1], int(p[0]), AbilityText.fill(p[2])]
	elif _side == 0:
		var a := player.slot_ability(_row[0])
		text = AbilityText.describe(player.cls, a, Player.key_name(_row[0])) if not a.is_empty() else "Empty slot (key %s)." % Player.key_name(_row[0])
	else:
		var e: Array = _entries()[_row[1]]
		if e[0] == "active":
			text = AbilityText.describe(player.cls, e[1], 0)
		else:
			var p: Array = e[1]
			text = "%s\n%s, level %d\n%s" % [p[1], String(e[0]).capitalize(), int(p[0]), AbilityText.fill(p[2])]
	var lines := text.split("\n")
	for k in lines.size():
		var l := _label(lines[k], 20 if k == 0 else 16, GILT if k == 0 else INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(1070, 0)
		_details.add_child(l)


## The name of the skill picked up (an ability's is found by its id).
func _pending_name() -> String:
	return _pending if _pending_kind != "active" else String(player.ability_by_id(_pending).get("name", ""))


## What a row holds: [ability id, passive or totem name, its kind]; "" nothing (or a perk).
func _held_by(side: int, i: int) -> Array:
	if side == 1:
		var e: Array = _entries()[i]
		return [String(e[1].id) if e[0] == "active" else String(e[1][1]), e[0]]
	var kind := _slot_kind(i)
	match kind:
		"active":
			return [String(player.slot_ability(i).get("id", "")), kind]
		"passive":
			return [String(player.passive_loadout[i - Player.SLOTS]), kind]
		"totem":
			return [String(player.totem_loadout[i - TOTEMS_AT]), kind]
	return ["", kind]


## A mouse click on a row (see the top).
func _click(side: int, i: int, right: bool) -> void:
	_status.text = ""
	var here := _held_by(side, i)
	if _pending != "":
		var fits := side == 0 and _slot_kind(i) == _pending_kind
		if right or here[0] == _pending:
			_pending = ""                       # dropped, or put back where it was
			_pending_kind = ""
			return
		if fits and _pending_kind == "totem" and i - TOTEMS_AT != Totem.slot_of(_pending):
			_status.text = "%s goes into the %s slot." % [_pending, Totem.school(_pending)]
			return
		if fits:
			_put(i)
			return
	if here[1] == "perk":
		_status.text = "%s is a perk: always on, it needs no slot." % _perks()[i - _perks_at()][1]
		return
	if here[0] == "":
		return
	if right:
		if here[1] == "totem":
			if here[0] in player.totem_loadout:
				player.set_totem("", Totem.slot_of(here[0]))
		elif here[1] == "passive":
			var pl := player.passive_loadout.duplicate()
			if here[0] in pl:
				pl[pl.find(here[0])] = ""
				player.set_passive_loadout(pl)
		elif player.slot_of(here[0]) >= 0:
			player.loadout[player.slot_of(here[0])] = ""
			player.loadout_changed.emit()
		return
	_pending = here[0]
	_pending_kind = here[1]
	_status.text = "%s: click %s slot to put it there (right click or Esc cancels)." % [_pending_name(),
		{"active": "a", "passive": "a passive", "totem": "the " + Totem.school(_pending)}[_pending_kind]]


## The waiting ability or passive into the left side's slot i; if it had a slot already, the
## two swap places.
func _put(i: int) -> void:
	if _pending_kind == "totem":
		player.set_totem(_pending)
	elif _pending_kind == "passive":
		var j := i - Player.SLOTS
		var pl := player.passive_loadout.duplicate()
		var old := pl.find(_pending)
		if old >= 0:
			pl[old] = pl[j]
		pl[j] = _pending
		player.set_passive_loadout(pl)
	else:
		var was := player.slot_of(_pending)
		if was >= 0:
			player.loadout[was] = player.loadout[i]
		player.loadout[i] = _pending
		player.loadout_changed.emit()
	_pending = ""
	_pending_kind = ""


func _select() -> void:
	_status.text = ""
	if _side == 0 and _slot_kind(_row[0]) == "perk":
		if _pending == "":
			_status.text = "%s is a perk: always on, it needs no slot." % _perks()[_row[0] - _perks_at()][1]
		return
	if _side == 0 and _slot_kind(_row[0]) == "totem":
		if _pending_kind == "totem":
			_put(_row[0])
			_side = 1
		elif _pending == "":
			player.set_totem("", _row[0] - TOTEMS_AT)
		return
	if _side == 0 and _row[0] >= Player.SLOTS:
		if _pending_kind == "passive":
			_put(_row[0])
			_side = 1
		elif _pending == "":
			var pl := player.passive_loadout.duplicate()
			pl[_row[0] - Player.SLOTS] = ""
			player.set_passive_loadout(pl)
		return
	if _side == 0:
		var i: int = _row[0]
		if _pending != "":
			if _pending_kind == "active":
				_put(i)
				_side = 1
			return
		player.loadout[i] = ""
		player.loadout_changed.emit()
		return
	var e: Array = _entries()[_row[1]]
	if e[0] == "totem":
		var was: String = player.totem_loadout[Totem.slot_of(e[1][1])]
		if was == e[1][1]:
			_status.text = "%s is in the %s slot already." % [was, Totem.school(was)]
			return
		player.set_totem(e[1][1])
		if was != "":
			_status.text = "%s takes the place of %s." % [e[1][1], was]
		return
	if e[0] == "passive":
		var p: Array = e[1]
		if player.stats.level < int(p[0]):
			_status.text = "%s is learned at level %d." % [p[1], int(p[0])]
			return
		var pl := player.passive_loadout.duplicate()
		var pfree := pl.find("")
		if not p[1] in pl and pfree >= 0:
			pl[pfree] = p[1]
			player.set_passive_loadout(pl)
			return
		_pending = p[1]
		_pending_kind = "passive"
		_side = 0
		_row[0] = Player.SLOTS + maxi(0, pl.find(p[1]))
		_status.text = "Choose a passive slot for %s (Esc cancels)." % p[1]
		return
	var a: Dictionary = e[1]
	if player.stats.level < int(a.level):
		_status.text = "%s is learned at level %d." % [a.name, int(a.level)]
		return
	# A free slot: empty, or holding an ability not learned yet (it shows as empty: "—").
	var free := -1
	for k in Player.SLOTS:
		if player.slot_ability(k).is_empty():
			free = k
			break
	if player.slot_of(a.id) < 0 and free >= 0:
		player.loadout[free] = a.id
		player.loadout_changed.emit()
		return
	# No free slot, or moving it: choose the slot.
	_pending = a.id
	_pending_kind = "active"
	_side = 0
	_row[0] = maxi(0, player.slot_of(a.id))
	_status.text = "Choose a slot for %s (Esc cancels)." % a.name


## Setting keys: every key is the menu's, before the windows (the map's M, the bags' B) see it.
func _input(event: InputEvent) -> void:
	if visible and _keys and event is InputEventKey and event.pressed:
		_key_input(event as InputEventKey)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		if KeyBinds.action(event, "spellbook") and not get_tree().paused:
			open()
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey) or not event.pressed:
		return
	var handled := true
	match (event as InputEventKey).keycode:
		KEY_UP, KEY_W:
			_move(-1)
		KEY_DOWN, KEY_S:
			_move(1)
		KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D:
			_sideways((event as InputEventKey).keycode in [KEY_RIGHT, KEY_D])
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not event.echo:
				_select()
		KEY_ESCAPE:
			if _pending != "":
				_pending = ""
				_pending_kind = ""
				_side = 1
				_status.text = ""
			else:
				close()
		KEY_N:
			close()
		KEY_K:
			_set_keys(true)
		_:
			handled = false
	if handled:
		get_viewport().set_input_as_handled()
		if visible:
			_refresh()


func _set_keys(on: bool) -> void:
	if on == _keys:
		return
	_keys = on
	_pending = ""
	_pending_kind = ""
	_status.text = ""
	if on and not (_side == 0 and _row[0] < Player.SLOTS):
		_side = 0
		_row[0] = 0
	if _keys_button and _keys_button.button_pressed != on:
		_keys_button.set_pressed_no_signal(on)
	if visible:
		_refresh()


## Setting keys: the key pressed becomes the slot's under the cursor.
func _key_input(ke: InputEventKey) -> void:
	if ke.echo or ke.physical_keycode in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]:
		return                                       # (a modifier alone: waiting for the key)
	var mods := KeyBinds.mods_of(ke)
	var slot: int = _row[0] if _side == 0 and _row[0] < Player.SLOTS else -1
	if ke.physical_keycode == KEY_ESCAPE:
		if slot >= 0:
			KeyBinds.clear(slot)
			player.loadout_changed.emit()
			_status.text = "Slot %d of the %s bar has no key now." % [slot % Player.BAR + 1, ["main", "upper", "third"][slot / Player.BAR]]
		else:
			_set_keys(false)
		_refresh()
		return
	if ke.physical_keycode == KEY_N and mods == 0:
		close()
		return
	if slot < 0:
		_status.text = "Point at a slot of an action bar first."
	else:
		var why := KeyBinds.refusal(ke)
		if why != "":
			_status.text = why
		else:
			KeyBinds.assign(slot, ke.physical_keycode, mods)
			player.loadout_changed.emit()
			var a := player.slot_ability(slot)
			_status.text = "%s: %s." % [KeyBinds.key_text(ke.physical_keycode, mods), a.name if not a.is_empty() else "an empty slot"]
	_refresh()
