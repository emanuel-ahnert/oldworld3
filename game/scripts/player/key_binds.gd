class_name KeyBinds
## The action bars' keys, set by the player in the abilities menu (N, "Set keys"): each of the
## Player.SLOTS slots has a list of key combinations, a physical key plus modifiers (Shift, Ctrl,
## Alt): 1, Shift+1 and Alt+1 are three different keys. Shift is also the sprint: with it held, a
## key whose Shift combination has no slot of its own works as without it. Stored in the settings
## (GameMenu.SETTINGS, section "keys"), the same for every hero.
## Defaults: 1-6 (and the keypad's 1-6; F and R for 5 and 6 too), Shift+1-4, F1 and F2 the upper
## bar, Alt+1-6 the third bar.
## The movement keys, Space (jump), Escape and the modifier keys alone can't be bound; a key that
## opens a window or does something else (B, M, N, T, Tab, ...) only with a modifier.

const SHIFT := 1
const CTRL := 2
const ALT := 4
## Taken without a modifier (Main._setup_input's actions, the potion, zoom): what they do.
const TAKEN := {KEY_TAB: "targets the next enemy", KEY_T: "starts the auto-attack", KEY_B: "opens the bags",
	KEY_I: "opens the bags", KEY_M: "opens the map", KEY_N: "opens the abilities menu", KEY_C: "makes camp",
	KEY_H: "shows the controls", KEY_G: "drinks a potion", KEY_NUMLOCK: "is autorun",
	KEY_MINUS: "zooms out", KEY_PERIOD: "zooms in", KEY_KP_SUBTRACT: "zooms out", KEY_KP_ADD: "zooms in"}

## Per slot: an array of [physical keycode, modifiers].
static var binds: Array = []
static var _loaded := false


static func defaults() -> Array:
	var out: Array = []
	for i in Player.SLOTS:
		var b: Array = []
		if i < Player.BAR:
			b = [[KEY_1 + i, 0], [KEY_KP_1 + i, 0]]
			if i == 4:
				b.append([KEY_F, 0])
			elif i == 5:
				b.append([KEY_R, 0])
		elif i < 2 * Player.BAR - 2:
			b = [[KEY_1 + i - Player.BAR, SHIFT]]
		elif i < 2 * Player.BAR:
			b = [[KEY_F1 + i - (2 * Player.BAR - 2), 0]]
		else:
			b = [[KEY_1 + i - 2 * Player.BAR, ALT]]
		out.append(b)
	return out


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	binds = defaults()
	var cfg := ConfigFile.new()
	if cfg.load(GameMenu.SETTINGS) != OK or not cfg.has_section_key("keys", "slots"):
		return
	var saved = cfg.get_value("keys", "slots")
	if not (saved is Array) or saved.size() > Player.SLOTS:
		return
	# (Keys saved before the third bar: its defaults kept, unless one is bound elsewhere.)
	var taken := {}
	for kbs in saved:
		for kb in kbs:
			if kb is Array and kb.size() == 2:
				taken[[int(kb[0]), int(kb[1])]] = true
	for i in range(saved.size(), Player.SLOTS):
		binds[i] = binds[i].filter(func(kb): return not taken.has(kb))
	for i in saved.size():
		var b: Array = []
		for kb in saved[i]:
			if kb is Array and kb.size() == 2:
				b.append([int(kb[0]), int(kb[1])])
		binds[i] = b


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(GameMenu.SETTINGS)
	cfg.set_value("keys", "slots", binds)
	cfg.save(GameMenu.SETTINGS)


static func mods_of(ev: InputEventKey) -> int:
	return (SHIFT if ev.shift_pressed else 0) | (CTRL if ev.ctrl_pressed else 0) | (ALT if ev.alt_pressed else 0)


## The slot (0..SLOTS-1) a key press is bound to, -1 for none.
static func slot_for(ev: InputEventKey) -> int:
	ensure()
	var k := int(ev.physical_keycode)
	var m := mods_of(ev)
	var i := _slot_of(k, m)
	return _slot_of(k, m & ~SHIFT) if i < 0 and m & SHIFT else i      # (sprinting: F, not Shift+F)


static func _slot_of(k: int, m: int) -> int:
	for i in binds.size():
		for kb: Array in binds[i]:
			if kb[0] == k and kb[1] == m:
				return i
	return -1


## An action's key pressed, and not one bound to a slot (Shift+M on a slot doesn't open the map
## too: the actions match their key with any modifiers).
static func action(ev: InputEvent, name: String) -> bool:
	if not ev.is_action_pressed(name):
		return false
	return not (ev is InputEventKey) or slot_for(ev as InputEventKey) < 0


## Why a key can't be bound ("" if it can). A modifier key alone: "" too (the caller waits).
static func refusal(ev: InputEventKey) -> String:
	var k := ev.physical_keycode
	if k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		return "The movement keys can't be bound."
	if k == KEY_SPACE:
		return "Space is jump: it can't be bound."
	if k in [KEY_CAPSLOCK, KEY_META]:
		return "%s can't be bound." % key_text(k, 0)
	if k in TAKEN and mods_of(ev) == 0:
		return "%s %s: with Shift, Ctrl or Alt it can be bound." % [key_text(k, 0), TAKEN[k]]
	return ""


## Binds a key combination to a slot, the only one it has (taken off any other slot).
static func assign(slot: int, k: int, m: int) -> void:
	ensure()
	for i in binds.size():
		binds[i] = binds[i].filter(func(kb): return not (kb[0] == k and kb[1] == m))
	binds[slot] = [[k, m]]
	save()


static func clear(slot: int) -> void:
	ensure()
	binds[slot] = []
	save()


static func reset() -> void:
	binds = defaults()
	_loaded = true
	save()


## "Shift+1", "Ctrl+F2", "Num 3": the key as printed on the player's keyboard layout.
static func key_text(k: int, m: int, short := false) -> String:
	var name := ""
	if k >= KEY_KP_0 and k <= KEY_KP_9:
		name = ("N" if short else "Num ") + str(k - KEY_KP_0)
	else:
		name = OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(k))
		if name == "":
			name = OS.get_keycode_string(k)
	var pre := ""
	if short:
		pre = ("s" if m & SHIFT else "") + ("c" if m & CTRL else "") + ("a" if m & ALT else "")
		return pre + name
	if m & CTRL:
		pre += "Ctrl+"
	if m & ALT:
		pre += "Alt+"
	if m & SHIFT:
		pre += "Shift+"
	return pre + name


## A slot's keys for the menus ("5 or F"; "—" when it has none). The keypad's twins of the
## number keys are left out (as on the keyboard's own print).
static func slot_text(slot: int, short := false) -> String:
	ensure()
	var names: Array = []
	for kb: Array in binds[slot]:
		if kb[0] >= KEY_KP_0 and kb[0] <= KEY_KP_9 and binds[slot].size() > 1:
			continue
		names.append(key_text(kb[0], kb[1], short))
	if names.is_empty():
		return "" if short else "—"
	return " ".join(names) if short else " or ".join(names)
