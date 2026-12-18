class_name Tip
extends CanvasLayer
## The game's tooltip: a dark panel anchored to the right of the mouse cursor (flipped to its
## left only where it would leave the screen), following it while it rests on a control.
## First line the name (gold), second line the small print (grey), then the description.
## Tip.attach(control, text or Callable returning the text).

static var instance: Tip

const GAP := Vector2(54, -10)        ## from the cursor to the panel's top left corner (clear of the long-sleeved glove, 50 px)
const WIDTH := 340.0

var _panel: PanelContainer
var _text: RichTextLabel
var _owner: Control
var _source: Variant             ## the text or the Callable giving it (re-read while shown)
var _last := ""
var _title := Color(0, 0, 0, 0)       # the first line's colour (an enemy's hostility); none: gold


func _ready() -> void:
	instance = self
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.06, 0.05, 0.94)
	sb.border_color = Color(0.62, 0.5, 0.3)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(WIDTH, 0)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_font_size_override("normal_font_size", 15)
	_text.add_theme_font_size_override("bold_font_size", 17)
	_text.add_theme_color_override("default_color", Color(0.92, 0.9, 0.84))
	_panel.add_child(_text)
	add_child(_panel)
	_panel.visible = false


func _exit_tree() -> void:
	if instance == self:
		instance = null


## Shows `text` for `control` while the mouse rests on it. text: a String or a Callable
## returning one (read when the mouse arrives, so it is current).
static func attach(control: Control, text: Variant) -> void:
	if control.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		control.mouse_filter = Control.MOUSE_FILTER_PASS
	control.mouse_entered.connect(func():
		if instance:
			instance._free = false
			instance._source = text
			instance._show(control, String(text.call()) if text is Callable else String(text)))
	control.mouse_exited.connect(func():
		if instance and instance._owner == control:
			instance._hide())
	control.tree_exiting.connect(func():
		if instance and instance._owner == control:
			instance._hide())


## A tooltip for something in the world under the cursor (an enemy): shown at the mouse until
## clear_mouse() (or a control's own tooltip takes over).
var _free := false


static func at_mouse(text: String, title := Color(0, 0, 0, 0)) -> void:
	if instance == null or (instance._owner != null and is_instance_valid(instance._owner)):
		return                        # a control's tooltip is showing
	instance._free = true
	instance._source = null
	instance._title = title
	if text != instance._last or not instance._panel.visible:
		instance._show(null, text)
	else:
		instance._place()


static func clear_mouse() -> void:
	if instance and instance._free:
		instance._free = false
		instance._hide()


func _show(control: Control, text: String) -> void:
	if text.strip_edges() == "":
		_hide()
		return
	_owner = control
	if control != null:
		_title = Color(0, 0, 0, 0)
	_last = text
	_text.text = format(text, _title if control == null else Color(0, 0, 0, 0))
	_panel.visible = true
	_panel.reset_size()
	_place()


## Tooltip text as BBCode: the first line the name (bold, gold or `title`), the second the small
## print (grey), then the description; in all of them the numbers and words that matter
## coloured (COLORS by the groups of TOKENS). Shared with the bags' tooltip (Inventory).
const COLORS := {
	"neg": "#ff6b5a", "pos": "#6fe36f", "dmg": "#ffd27a", "heal": "#7dff9a", "mana": "#6fa8ff",
	"rage": "#ff6b5a", "energy": "#ffe14d", "num": "#9fd8ff", "quest": "#ffd200",
	"Physical": "#d9d2c3", "Fire": "#ff8a3d", "Ice": "#8fdcff", "Nature": "#7ed957", "Holy": "#ffe58a",
	"Dark": "#c08cff", "Arcane": "#ff8ae0", "Air": "#c9f0ff", "Water": "#5fb3ff",
}
const TOKENS := "(?<pos>(?<![\\w.])\\+\\d+(?:\\.\\d+)?%?(?: ?[A-Z][a-z]+(?: [A-Z][a-z]+)?)?)" \
	+ "|(?<neg>(?<![\\w.])[−-]\\d+(?:\\.\\d+)?%?(?: ?[A-Z][a-z]+(?: [A-Z][a-z]+)?)?)" \
	+ "|(?<dmg>\\d+(?:–\\d+)? (?:damage|Damage)\\b)" \
	+ "|(?<heal>\\d+(?:–\\d+)? healed\\b)" \
	+ "|(?<elem>\\b(?:Physical|Fire|Ice|Nature|Holy|Dark|Arcane|Air|Water)\\b)" \
	+ "|(?<mana>\\b\\d+%? (?:of max )?mana\\b)|(?<rage>\\b\\d+ rage\\b)|(?<energy>\\b\\d+ energy\\b)" \
	+ "|(?<num>\\b\\d+(?:\\.\\d+)?(?:–\\d+)?(?: ?%| s\\b| m\\b| min\\b))"
## Whole lines in red: what keeps the hero from using it.
const BLOCKED := ["Requires level", "can't use", "can't wear", "can't do", "Learned at level"]
static var _re: RegEx


static func format(text: String, title := Color(0, 0, 0, 0)) -> String:
	var lines := text.split("\n")
	var head := ("#" + title.to_html(false)) if title.a > 0.0 else "#f2cc73"
	var out := "[b][color=%s]%s[/color][/b]" % [head, lines[0].replace("[", "[lb]")]
	if lines.size() > 1 and lines[1] != "":
		out += "\n[color=#a59d8e]%s[/color]" % _paint(lines[1])
	for i in range(2, lines.size()):
		out += "\n" + _paint(lines[i])
	return out


## One line, escaped, its tokens coloured.
static func _paint(line: String) -> String:
	if BLOCKED.any(func(b): return line.contains(b)):
		return "[color=%s]%s[/color]" % [COLORS.neg, line.replace("[", "[lb]")]
	if line.begins_with("Quest: "):
		return "[color=%s]%s[/color]" % [COLORS.pos if line.ends_with(": done") else COLORS.quest, line.replace("[", "[lb]")]     # (done: green)
	if _re == null:
		_re = RegEx.create_from_string(TOKENS)
	var out := ""
	var at := 0
	for m in _re.search_all(line):
		out += line.substr(at, m.get_start() - at).replace("[", "[lb]")
		var col := ""
		for g in ["pos", "neg", "dmg", "heal", "mana", "rage", "energy", "num"]:
			if m.get_string(g) != "":
				col = COLORS[g]
				break
		if col == "" and m.get_string("elem") != "":
			col = COLORS[m.get_string("elem")]
		out += "[color=%s]%s[/color]" % [col, m.get_string().replace("[", "[lb]")]
		at = m.get_end()
	return out + line.substr(at).replace("[", "[lb]")


func _hide() -> void:
	_owner = null
	_panel.visible = false


func _process(_dt: float) -> void:
	if _panel.visible:
		if _free:
			_place()
			return
		if _owner == null or not is_instance_valid(_owner) or not _owner.is_visible_in_tree():
			_hide()
			return
		if _source is Callable:
			var t := String(_source.call())
			if t != _last:
				_show(_owner, t)              # live (a buff's seconds)
		_place()


func _place() -> void:
	var vp := _panel.get_viewport_rect().size
	var m := _panel.get_viewport().get_mouse_position()
	var s := _panel.size
	var p := m + GAP
	if p.x + s.x > vp.x - 4:
		p.x = m.x - GAP.x - s.x               # no room on the right: on the cursor's left
	p.y = clampf(p.y, 4, vp.y - s.y - 4)
	_panel.position = p
