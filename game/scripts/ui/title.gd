extends Control
## Title screen in Oldworld2's style (design/game-design.md, 7.4), made for the keyboard:
##   Main page: Continue (the hero played last), Load game, New game, Quit.
##   Load game: every hero (Game.saves; any number, the list scrolls), Back; Delete takes the one at the
##              cursor away.
##   New game:  Name (a made-up one of the class to start with: type over it, Left/Right another), Class < … >,
##              Zone < … >, Seed, Start, Back, with the class's description, affinities and
##              first abilities, and the class's hero standing on the right.
##   Confirm:   deleting a hero.
## Keys: Up/Down or W/S move the cursor, Left/Right or A/D change a value, Enter or Space
## selects, Escape or B goes back, digits type the seed (Backspace deletes). The mouse works too
## (hover moves the cursor, click selects). Test runs with command line arguments (see main.gd)
## skip this screen.

enum Page { MAIN, SETUP, CONFIRM, LOAD }
const ROWS := ["Name", "Class", "Zone", "Seed", "Start", "Back"]
const NAME_MAX := HeroNames.MAX
const CLASS_IDS := ["warrior", "mage", "rogue", "priest", "paladin", "warlock", "hunter", "shaman", "druid"]
## The classes a new game can start with; the others are shown but not designed yet (Start does
## nothing for them). Test runs (--class) and old saves are not limited by this.
const PLAYABLE := ["warrior", "rogue", "mage", "warlock", "priest", "paladin", "hunter", "shaman"]
const GILT := Color(0.95, 0.8, 0.45)
const INK := Color(0.95, 0.92, 0.86)
const FADED := Color(0.72, 0.68, 0.6)

var _page := Page.MAIN
var _opts: GameMenu              ## the options (GameMenu's page), opened from the main page
var _cursor := 0
var _class := 0
var _zone := 0
var _seed := str(Game.DEFAULT_SEED)
var _seed_typed := false          ## the first digit replaces the default seed
var _name := ""
var _name_typed := false          ## the first letter replaces the made-up name
var _saves: Array = []            ## Game.saves(): the most recently played first
var _has_save := false
const LOAD_ROWS := 12             ## heroes shown at once on the Load page
var _top := 0                     ## the first one shown
var _doomed := {}                 ## the save the Confirm page asks about
var _shot := ""
var _frames := 0
## The typed value on the cursor's row (Name, Seed) and its text: its "_" blinks in place (a
## blink rebuilding the rows threw away the New name button between press and release).
var _blink: Label
var _blink_text := ""
var _panel: PanelContainer
var _rows: VBoxContainer
var _info: VBoxContainer
var _preview: SubViewportContainer
var _preview_vp: SubViewport
var _hero: Humanoid
var _hero_class := ""
var _hint: Label
var _pic: TextureRect
var _pic_path := ""


func _ready() -> void:
	Game.use_cursor(true)
	var args := OS.get_cmdline_user_args()
	_shot = args[1] if args.size() == 2 and args[0] == "--title-shot" else ""
	# Test runs (any other arguments): straight into the game, world seed 1. The diagnostics a
	# player may be asked to start with don't count (they made a hero's world seed 1).
	var test := Array(args).filter(func(a): return a not in ["--hitch-log", "--zone-timing"])
	if not test.is_empty() and _shot == "" and not Engine.has_meta("title_test"):
		Game.test_run = true
		Game.seed = 1
		for i in args.size():
			if args[i] == "--seed" and i + 1 < args.size():
				Game.seed = int(args[i + 1])
			if args[i] == "--class" and i + 1 < args.size():
				Game.cls = args[i + 1]
		Game.loaded = {}
		Game.home = Vector2i.ZERO
		if "--continue" in args and Game.has_save():
			var cls_given := "--class" in args
			Game.slot = Game.cls if cls_given else String(Game.saves()[0].id)
			Game.loaded = Game.read_save(Game.slot)
			Game.seed = int(Game.loaded.get("seed", 1))
			Game.cls = String(Game.loaded.get("class", "warrior"))
		get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	GameMenu.apply_volumes()
	get_tree().auto_accept_quit = false       # closing the window: Game.quit (_notification)
	if _shot == "" or OS.get_environment("TITLE_QUIT") != "":
		var m := AudioStreamPlayer.new()
		var st: AudioStreamOggVorbis = load("res://assets/audio/music/title.ogg")
		st.loop = true
		m.stream = st
		m.volume_db = -8
		m.bus = "Music"
		add_child(m)
		m.play()
		tree_exiting.connect(func():       # a stream playing at exit leaks (engine warnings)
			m.stop()
			m.stream = null)
	_saves = Game.saves()
	_has_save = not _saves.is_empty()
	_class = maxi(0, CLASS_IDS.find(Game.cls))
	_name = HeroNames.roll(CLASS_IDS[_class])
	_zone = maxi(0, ZoneTypes.START_TYPES.find(Game.start_type))
	_build()
	_refresh()


# --- layout ----------------------------------------------------------------------------------

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.09, 0.1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# The picture follows the chosen class and start zone on the new-game page (a painting per
	# pair, title_<type>_<class>.jpg, else the zone's screenshot title_<type>.jpg); the main page
	# shows the saved game's zone and class, or the pyramids (title_bg.jpg) without one.
	_pic = TextureRect.new()
	_pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(_pic)
	_saves = Game.saves()
	_has_save = not _saves.is_empty()
	_set_background(_main_background())
	var logo := Label.new()
	logo.text = "Oldworld3"
	logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	logo.offset_top = 70
	logo.grow_horizontal = Control.GROW_DIRECTION_BOTH
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_size_override("font_size", 84)
	logo.add_theme_color_override("font_color", GILT)
	logo.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.04))
	logo.add_theme_constant_override("outline_size", 14)
	add_child(logo)

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_CENTER)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BOTH
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	_panel = _fancy_panel()
	row.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 4)
	col.add_child(_rows)
	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 2)
	col.add_child(_info)

	# The chosen class's hero, standing in a frame on the right (its own little 3D world).
	var frame := _fancy_panel()
	row.add_child(frame)
	_preview = SubViewportContainer.new()
	_preview.custom_minimum_size = Vector2(260, 400)
	_preview.stretch = true
	frame.add_child(_preview)
	_preview_vp = SubViewport.new()
	_preview_vp.own_world_3d = true
	_preview_vp.transparent_bg = true
	_preview.add_child(_preview_vp)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 1.12, -4.2)      # (room for the shaman's feathers)
	_preview_vp.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, 1.05, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 160, 0)
	sun.light_energy = 1.4
	_preview_vp.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.72, 0.68)
	env.environment.ambient_light_energy = 0.8
	_preview_vp.add_child(env)

	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.offset_top = -60
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_color_override("font_color", INK)
	Game.text_outline(_hint, 17)
	add_child(_hint)
	# The build's version (project.godot config/version, what tools/release.sh names the build by).
	var ver := Label.new()
	ver.text = "v" + String(ProjectSettings.get_setting("application/config/version", "?"))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.offset_right = -16
	ver.offset_bottom = -12
	ver.add_theme_font_size_override("font_size", 15)
	ver.add_theme_color_override("font_color", Color(INK, 0.75))
	ver.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	ver.add_theme_constant_override("outline_size", 5)
	add_child(ver)


## Main page: the zone the saved game continues in (its type's picture), else the pyramids.
func _main_background(i := 0) -> String:
	if _has_save:
		var save: Dictionary = _saves[clampi(i, 0, _saves.size() - 1)].data
		var p: Array = save.get("pos", [])
		if p.size() == 3:
			var cell := Vector2i(roundi(float(p[0]) / Terrain.SIZE), roundi(float(p[2]) / Terrain.SIZE))
			var path := _background(ZoneTypes.type_at(cell, int(save.get("seed", 1))), String(save.get("class", "warrior")))
			if ResourceLoader.exists(path):
				return path
	return "res://assets/ui/title_bg.jpg"


## The picture for a zone type and class: its painting, else the zone's screenshot.
func _background(type: String, cls: String) -> String:
	var painted := "res://assets/ui/title/%s_%s.jpg" % [type, cls]
	return painted if ResourceLoader.exists(painted) else "res://assets/ui/title_%s.jpg" % type


func _set_background(path: String) -> void:
	if path == _pic_path or not ResourceLoader.exists(path):
		return
	_pic_path = path
	_pic.texture = load(path)
	_pic.modulate.a = 0.4
	_pic.create_tween().tween_property(_pic, "modulate:a", 1.0, 0.35)


func _fancy_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.07, 0.05, 0.86)
	st.border_color = Color(0.7, 0.55, 0.3)
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(22)
	st.shadow_color = Color(0, 0, 0, 0.5)
	st.shadow_size = 8
	p.add_theme_stylebox_override("panel", st)
	return p


func _items() -> Array:
	match _page:
		Page.MAIN:
			return (["Continue"] if _has_save else []) + (["Load game"] if _has_save else []) + ["New game", "Options", "Quit"]
		Page.CONFIRM:
			return ["Delete", "Back"]
		Page.LOAD:
			return _saves.map(func(sv): return _save_name(sv.data)) + ["Back"]
	return ROWS


## Rebuilds the rows and info text for the current page and cursor.
func _refresh() -> void:
	_blink = null
	for c in _rows.get_children():
		c.queue_free()
	for c in _info.get_children():
		c.queue_free()
	var items := _items()
	_cursor = clampi(_cursor, 0, items.size() - 1)
	if _page == Page.LOAD:
		_top = clampi(_top, maxi(0, mini(_cursor, _saves.size() - 1) - LOAD_ROWS + 1), mini(_cursor, maxi(0, _saves.size() - LOAD_ROWS)))
		if _saves.size() > LOAD_ROWS:
			_more("▲  %d more" % _top if _top > 0 else "")
	for i in items.size():
		if _page == Page.LOAD and i < _saves.size() and (i < _top or i >= _top + LOAD_ROWS):
			continue
		if _page == Page.LOAD and i == _saves.size() and i > LOAD_ROWS:
			var below := i - _top - LOAD_ROWS
			_more("▼  %d more" % below if below > 0 else "")
		var label: String = items[i]
		var value := ""
		if _page == Page.SETUP:
			match label:
				"Class":
					value = "<  %s  >" % Player.CLASSES[CLASS_IDS[_class]].name
				"Start":
					if not CLASS_IDS[_class] in PLAYABLE:
						value = "(not playable yet)"
				"Zone":
					value = "<  %s  >" % ZoneTypes.TYPES[ZoneTypes.START_TYPES[_zone]].name
				"Seed":
					value = _seed if _seed != "" else "random"
				"Name":
					value = _name
		if _page == Page.MAIN and label == "Continue":
			value = _save_text(_saves[0].data, true)
		if _page == Page.LOAD and i < _saves.size():
			value = _save_text(_saves[i].data, false)
		_rows.add_child(_row(i, label, value))
	_panel.custom_minimum_size = Vector2(520 if _page != Page.MAIN else 420, 0)
	_set_background(_main_background() if _page == Page.MAIN else _main_background(_cursor) if _page == Page.LOAD else _pic_path if _page == Page.CONFIRM else _background(ZoneTypes.START_TYPES[_zone], CLASS_IDS[_class]))
	var show_hero := _page == Page.SETUP
	_preview.get_parent().visible = show_hero
	if _page == Page.SETUP:
		var cid: String = CLASS_IDS[_class]
		var c: Dictionary = Player.CLASSES[cid]
		_sep()
		if not cid in PLAYABLE:
			_line("Not playable yet: the %s is still being designed." % c.name, Color(1, 0.6, 0.5), 18)
		_line(c.desc, INK, 19)
		_line("Affinity: " + ", ".join(c.affinities), FADED, 16)
		var first := Player.abilities_of(cid).filter(func(a): return int(a.level) == 1).map(func(a): return a.name)
		_line("Starts with: " + ", ".join(first), FADED, 16)
		_line("Zone: " + _zone_text(), FADED, 16)
		_show_hero(cid)
	elif _page == Page.CONFIRM:
		_sep()
		var post := Mail.waiting(_doomed.id).size()
		_line("Delete %s for good?%s" % [_save_text(_doomed.data, true), "" if post == 0 else " The %s in the mailbox goes too." % ("item" if post == 1 else "%d items" % post)], Color(1, 0.6, 0.5), 18)
	_hint.text = {
		Page.MAIN: "Up/Down choose    Enter select",
		Page.SETUP: ("type a name    Left/Right another one    Up/Down choose    Enter next    Esc back" if _page == Page.SETUP and ROWS[_cursor] == "Name"
			else "Up/Down choose    Left/Right change    digits type the seed    Enter select    Esc back"),
		Page.CONFIRM: "Up/Down choose    Enter select    Esc back",
		Page.LOAD: "Up/Down choose    Enter play    Del delete    Esc back",
	}[_page]


## A line over or under the Load page's list: how many more there are that way.
func _more(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(0, 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", FADED)
	_rows.add_child(l)


## The mouse wheel over the Load page's list.
func _wheel(d: int) -> void:
	if _page != Page.LOAD or _saves.size() <= LOAD_ROWS:
		return
	var to := clampi(_top + d, 0, _saves.size() - LOAD_ROWS)
	if to != _top:
		_cursor = clampi(_cursor + to - _top, to, to + LOAD_ROWS - 1)
		_top = to
		_refresh()


## A save's hero: its name (saves from before names: the class).
func _save_name(d: Dictionary) -> String:
	var n := String(d.get("name", ""))
	return n if n != "" else String(Player.CLASSES.get(String(d.get("class", "warrior")), {}).get("name", "Hero"))


## "Brannoc, Warrior level 7" (with_name; "Warrior level 7" for a save from before names) or
## "Warrior, level 7".
func _save_text(d: Dictionary, with_name: bool) -> String:
	var cname := String(Player.CLASSES.get(String(d.get("class", "warrior")), {}).get("name", "?"))
	if with_name and String(d.get("name", "")) != "":
		return "%s, %s level %d" % [_save_name(d), cname, int(d.get("level", 1))]
	if with_name:
		return "%s level %d" % [cname, int(d.get("level", 1))]       # (a save from before names)
	return "%s, level %d" % [cname, int(d.get("level", 1))]


func _zone_text() -> String:
	var t: String = ZoneTypes.START_TYPES[_zone]
	return "you start at the inn of the nearest %s zone (difficulty 1)" % ZoneTypes.TYPES[t].name


func _row(i: int, label: String, value: String) -> Control:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(0, 40)
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_STOP
	var gem := Label.new()
	gem.text = "◆" if i == _cursor else ""
	gem.custom_minimum_size = Vector2(28, 0)
	gem.add_theme_font_size_override("font_size", 20)
	gem.add_theme_color_override("font_color", GILT)
	h.add_child(gem)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(110 if _page == Page.SETUP else (180 if _page == Page.LOAD else 0), 0)
	l.add_theme_font_size_override("font_size", 25)
	l.add_theme_color_override("font_color", GILT if i == _cursor else INK)
	h.add_child(l)
	var typed := _page == Page.SETUP and label in ["Name", "Seed"]
	if value != "" or typed:
		var v := Label.new()
		v.text = value
		if typed and i == _cursor:
			_blink = v
			_blink_text = value
			v.text = value + ("_" if _frames % 60 < 30 else "")
		v.add_theme_font_size_override("font_size", 25 if _page == Page.SETUP else 18)
		v.add_theme_color_override("font_color", INK if _page == Page.SETUP else FADED)
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(v)
	if _page == Page.SETUP and label == "Name":
		# A button to make up another name (the same as Left/Right on the row).
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(spacer)
		var b := Button.new()
		b.text = "New name"
		b.focus_mode = Control.FOCUS_NONE           # (the keys stay the page's)
		b.add_theme_font_size_override("font_size", 16)
		b.tooltip_text = "Make up another name (Left/Right)"
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for st_name in ["normal", "hover", "pressed"]:
			var st := StyleBoxFlat.new()
			st.bg_color = Color(0.22, 0.16, 0.09) if st_name == "normal" else Color(0.34, 0.25, 0.13)
			st.border_color = Color(0.7, 0.55, 0.3)
			st.set_border_width_all(1)
			st.set_corner_radius_all(4)
			st.content_margin_left = 10
			st.content_margin_right = 10
			st.content_margin_top = 3
			st.content_margin_bottom = 3
			b.add_theme_stylebox_override(st_name, st)
		b.add_theme_color_override("font_color", INK)
		b.add_theme_color_override("font_hover_color", GILT)
		b.pressed.connect(func():
			_name = HeroNames.roll(CLASS_IDS[_class], _name)
			_name_typed = false
			_refresh())
		h.add_child(b)
	h.mouse_entered.connect(func():
		if _cursor != i:
			_cursor = i
			_refresh())
	h.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_cursor = i
			_select()
		elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_wheel(-1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1))
	return h


func _sep() -> void:
	var s := ColorRect.new()
	s.color = Color(0.7, 0.55, 0.3, 0.6)
	s.custom_minimum_size = Vector2(0, 1)
	_info.add_child(s)


func _line(text: String, color: Color, size: int) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(470, 0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	_info.add_child(l)


func _show_hero(cid: String) -> void:
	if cid == _hero_class:
		return
	_hero_class = cid
	if _hero:
		_hero.queue_free()
	_hero = Humanoid.new()
	_preview_vp.add_child(_hero)
	_hero.build(Player.look_of(cid))
	_hero.anim.set_move("idle")


func _exit_tree() -> void:
	Game.use_cursor(false)              # (its texture freed before the engine shuts down)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Game.quit(get_tree())


# --- input -----------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or (_opts and _opts.visible):
		return
	var k := (event as InputEventKey).keycode
	if _page == Page.SETUP and ROWS[_cursor] == "Name" and _name_key(event as InputEventKey):
		get_viewport().set_input_as_handled()
		_refresh()
		return
	var handled := true
	match k:
		KEY_UP, KEY_W:
			_cursor = (_cursor + _items().size() - 1) % _items().size()
		KEY_DOWN, KEY_S:
			_cursor = (_cursor + 1) % _items().size()
		KEY_LEFT, KEY_A:
			_change(-1)
		KEY_RIGHT, KEY_D:
			_change(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not event.echo:
				_select()
				return
		KEY_ESCAPE, KEY_B:
			if not event.echo:
				_back()
				return
		KEY_DELETE:
			if _page == Page.LOAD and _cursor < _saves.size() and not event.echo:
				_doomed = _saves[_cursor]
				_page = Page.CONFIRM
				_cursor = 1                      # (on Back: Enter pressed once too often deletes no one)
		KEY_BACKSPACE:
			if _page == Page.SETUP and _seed != "":
				_seed = _seed.substr(0, _seed.length() - 1)
				_seed_typed = true
				_cursor = ROWS.find("Seed")
		_:
			var ch := (event as InputEventKey).unicode
			if _page == Page.SETUP and ch >= 48 and ch <= 57:
				if not _seed_typed:
					_seed = ""
					_seed_typed = true
				if _seed.length() < 9:
					_seed += char(ch)
				_cursor = ROWS.find("Seed")
			else:
				handled = false
	if handled:
		get_viewport().set_input_as_handled()
		_refresh()


## Typing the name (on its row): letters, a space, ' and - add (the first replaces the made-up
## name), Backspace takes off; Left/Right make up another. True: the key was the name's.
func _name_key(ev: InputEventKey) -> bool:
	match ev.keycode:
		KEY_BACKSPACE:
			if not _name_typed:
				_name = ""
				_name_typed = true
			_name = _name.substr(0, _name.length() - 1)
			return true
		KEY_LEFT, KEY_RIGHT:
			_name = HeroNames.roll(CLASS_IDS[_class], _name)
			_name_typed = false
			return true
	var ch := ev.unicode
	var c := char(ch) if ch > 0 else ""
	if c != "" and (c.to_upper() != c.to_lower() or c in [" ", "'", "-"]):
		if not _name_typed:
			_name = ""
			_name_typed = true
		if _name.length() < NAME_MAX and not (c == " " and (_name == "" or _name.ends_with(" "))):
			_name += c.to_upper() if _name == "" or _name.ends_with(" ") or _name.ends_with("-") else c
		return true
	return false


func _change(d: int) -> void:
	if _page != Page.SETUP:
		return
	match ROWS[_cursor]:
		"Name":
			_name = HeroNames.roll(CLASS_IDS[_class], _name)
			_name_typed = false
		"Class":
			_class = (_class + d + CLASS_IDS.size()) % CLASS_IDS.size()
			if not _name_typed or _name.strip_edges() == "":
				_name = HeroNames.roll(CLASS_IDS[_class])        # (a made-up name follows the class, a typed one stays)
				_name_typed = false
		"Zone":
			_zone = (_zone + d + ZoneTypes.START_TYPES.size()) % ZoneTypes.START_TYPES.size()


func _select() -> void:
	var item: String = _items()[_cursor]
	match _page:
		Page.MAIN:
			match item:
				"Continue":
					_continue(_saves[0].id)
					return
				"Load game":
					_page = Page.LOAD
					_cursor = 0
				"New game":
					_page = Page.SETUP
					_cursor = 0
				"Options":
					if _opts == null:
						_opts = GameMenu.new()
						_opts.options_only = true
						add_child(_opts)
						_opts.closed.connect(func(): _panel.visible = true)
					_panel.visible = false
					_opts.open()
					return
				"Quit":
					Game.quit(get_tree())
					return
		Page.LOAD:
			if item == "Back" and _cursor == _saves.size():
				_back()
				return
			_continue(_saves[_cursor].id)
			return
		Page.SETUP:
			match item:
				"Name":
					_cursor += 1
				"Class":
					_change(1)
				"Zone":
					_change(1)
				"Start":
					if not CLASS_IDS[_class] in PLAYABLE:
						return
					_new_game()
					return
				"Back":
					_back()
					return
		Page.CONFIRM:
			if item == "Back":
				_back()
				return
			Game.delete_save(_doomed.id)
			_saves = Game.saves()
			_has_save = not _saves.is_empty()
			_back()
			return
	_refresh()


func _back() -> void:
	if _page == Page.CONFIRM:
		_page = Page.LOAD if _has_save else Page.MAIN
		_cursor = maxi(0, _saves.find(_doomed))
	elif _page == Page.SETUP or _page == Page.LOAD:
		_page = Page.MAIN
		_cursor = 0
	_refresh()


func _continue(id: String) -> void:
	var save := Game.read_save(id)
	Game.slot = id
	Game.seed = int(save.get("seed", 1))
	Game.cls = String(save.get("class", "warrior"))
	Game.loaded = save
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _new_game() -> void:
	if not CLASS_IDS[_class] in PLAYABLE:
		return
	Game.cls = CLASS_IDS[_class]
	Game.start_type = ZoneTypes.START_TYPES[_zone]
	Game.seed = int(_seed) if _seed.is_valid_int() else randi() % 1000000
	Game.home = ZoneTypes.nearest(Game.start_type, Game.seed)
	Game.loaded = {}
	Game.hero_name = _name.strip_edges() if _name.strip_edges() != "" else HeroNames.roll(CLASS_IDS[_class])
	Game.slot = Game.new_id(Game.cls)
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _process(dt: float) -> void:
	_frames += 1
	if _hero:
		_hero.rotation.y = sin(_frames / 120.0) * 0.35     # facing the camera, turning a little
	if _frames % 30 == 0 and is_instance_valid(_blink):
		_blink.text = _blink_text + ("_" if _frames % 60 < 30 else "")     # blinking text cursor
	if _shot != "":
		# Test: TITLE_KEYS="enter,down,right,enter" presses keys before the screenshot.
		var keys := OS.get_environment("TITLE_KEYS")
		var list := keys.split(",") if keys != "" else PackedStringArray()
		if _frames >= 4 and _frames < 4 + list.size():
			var ev := InputEventKey.new()
			ev.keycode = {"down": KEY_DOWN, "up": KEY_UP, "left": KEY_LEFT, "right": KEY_RIGHT, "enter": KEY_ENTER,
				"esc": KEY_ESCAPE, "1": KEY_1, "7": KEY_7, "back": KEY_BACKSPACE, "del": KEY_DELETE}[list[_frames - 4]]
			ev.unicode = ev.keycode if ev.keycode >= KEY_0 and ev.keycode <= KEY_9 else 0
			ev.pressed = true
			Input.parse_input_event(ev)
		if _frames == 24:
			print("TITLE page %d class %s zone %s seed %s" % [_page, CLASS_IDS[_class], ZoneTypes.START_TYPES[_zone], _seed])
		if _frames == 26:
			get_viewport().get_texture().get_image().save_png(_shot)
			if OS.get_environment("TITLE_QUIT") != "":
				Game.quit(get_tree())             # test: the normal way out (no leaks at exit)
			else:
				get_tree().quit()
