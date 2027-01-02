class_name Hud
extends CanvasLayer
## HUD (design/game-design.md, section 6): hero and target frames, action bar with cooldowns,
## XP bar, money, stamina, messages, frame rate and the controls (H toggles them).

var player: Player
var _info: Label
var _help: Label
var _msg: Label
var _msg_until := 0.0
var _stamina: ProgressBar
var _hero: Dictionary
var _target: Dictionary
var _slots: Array = []
var _bar_box: VBoxContainer
var _target_quest: Label
var _xp: ProgressBar
var _cast: ProgressBar
var _cast_label: Label
var _map: Minimap
var _clock: Label
var _xp_label: Label
var _xp_text: Label
var _quests: RichTextLabel
var _quest_lines: Array = []      ## the quest on each of the tracker's lines ({}: the story's next giver)
var _quest_tip: PanelContainer    ## the words of the quest under the mouse
var _hero_auras: HFlowContainer
var _target_auras: HFlowContainer
var _auras_at := 0.0
var _combat: Control      ## the crossed swords while in combat
var _fresh := {}          ## ability id -> time until its slot stops glowing (just learned)


## WoW-style cooldown clock on an action button: a dark pie over the part of the cooldown that
## is still to run, shrinking clockwise from 12 o'clock, with a bright edge line.
class Sweep extends Control:
	var frac := 0.0:                    ## 1 = just started, 0 = ready
		set(v):
			if absf(v - frac) > 0.002 or (v == 0.0) != (frac == 0.0):
				frac = v
				queue_redraw()

	func _draw() -> void:
		if frac <= 0.0:
			return
		var c := size / 2.0
		var r := size.length()                       # past the corners: the pie covers the square
		var start := -PI / 2.0 + TAU * (1.0 - frac)  # the part already run (from the top) stays clear
		var pts := PackedVector2Array([c])
		var n := maxi(3, int(48 * frac))
		for k in n + 1:
			var a := start + TAU * frac * k / n
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		var rect := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
		for poly in Geometry2D.intersect_polygons(pts, rect):
			draw_colored_polygon(poly, Color(0, 0, 0, 0.62))
		# The clock hand: from the center to the button's edge.
		var d := Vector2(cos(start), sin(start))
		var tx := INF if absf(d.x) < 1e-4 else ((size.x - c.x) / d.x if d.x > 0.0 else -c.x / d.x)
		var ty := INF if absf(d.y) < 1e-4 else ((size.y - c.y) / d.y if d.y > 0.0 else -c.y / d.y)
		draw_line(c, c + d * minf(tx, ty), Color(1, 0.9, 0.55, 0.85), 1.5)


## Two crossed swords (in combat), drawn: blades, cross-guards, grips and pommels, outlined.
class CombatIcon extends Control:
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0
		var dark := Color(0, 0, 0, 0.85)
		for pass_ in 2:                       # all outlines first, then the swords over them
			for side in [-1.0, 1.0]:
				var d := Vector2(side, -1.0).normalized()      # from the hilt (bottom) to the tip (top)
				var n := Vector2(-d.y, d.x)
				var hilt := c - d * r * 0.62
				var guard := hilt + d * r * 0.3
				var tip := c + d * r * 0.95
				var blade := PackedVector2Array([guard + n * r * 0.1, tip - d * r * 0.18 + n * r * 0.1, tip,
					tip - d * r * 0.18 - n * r * 0.1, guard - n * r * 0.1])
				var g0 := guard + n * r * 0.32
				var g1 := guard - n * r * 0.32
				if pass_ == 0:
					var mid := (guard + tip) / 2.0
					var ol := PackedVector2Array()
					for q in blade:
						ol.append(q + (q - mid).normalized() * 2.0)
					draw_colored_polygon(ol, dark)
					draw_line(hilt, guard, dark, r * 0.17 + 4.0)
					draw_line(g0 + n * 2.0, g1 - n * 2.0, dark, r * 0.1 + 4.0)
					draw_circle(hilt, r * 0.1 + 2.0, dark)
				else:
					draw_colored_polygon(blade, Color(0.86, 0.86, 0.9))
					draw_line(guard + d * r * 0.02, tip - d * r * 0.12, Color(0.62, 0.62, 0.7), maxf(1.0, r * 0.04))
					draw_line(hilt, guard, Color(0.45, 0.25, 0.12), r * 0.17)
					draw_line(g0, g1, Color(0.95, 0.72, 0.25), r * 0.1)
					draw_circle(hilt, r * 0.1, Color(0.95, 0.72, 0.25))


const HELP := """W/S forward/back   A/D turn (strafe with right mouse)   Q/E strafe   Space jump   Shift sprint
left drag look   right drag steer   middle button re-center + autorun   both buttons run   wheel or - / . zoom   Tab target
T auto-attack   Num Lock, middle or mouse 4 autorun   1–6 abilities (F, R: 5, 6), Shift+1–4, F1, F2 the upper bar (keys set in N)   G potion   C camp   B bags   M map   N abilities
right-click enemy attack   H hide help   Esc clear target / menu"""


func _ready() -> void:
	if Tip.instance == null:
		add_child(Tip.new())
	# The frame rate and the controls in the top left (the unit frames went down beside the
	# action bar, where the help ran under the hero's frame).
	_info = _label(Vector2(16, 10), 16)
	_help = _label(Vector2(16, 34), 15)
	_help.text = HELP
	_hero = _frame(Vector2.ZERO, Color(0.25, 0.75, 0.3), true)
	_target = _frame(Vector2.ZERO, Color(0.8, 0.25, 0.2), false)
	# Under the target frame: the quests it counts for, "Trouble with Wolves: 2 of 8".
	_target_quest = _label(Vector2(8, 54), 14, _target.root)
	_target_quest.add_theme_color_override("font_color", Color(1.0, 0.82, 0.0))
	_target_quest.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_target_quest.add_theme_constant_override("outline_size", 4)
	_hero_auras = _aura_row(Vector2.ZERO, _hero.root)
	_target_auras = _aura_row(Vector2.ZERO, _target.root)
	_dock_frames()
	_build_camp()
	_build_potion()
	_build_log()
	_msg = _label(Vector2(0, 0), 26)
	_msg.anchor_left = 0.5
	_msg.anchor_right = 0.5
	_msg.offset_left = -400
	_msg.offset_right = 400
	_msg.offset_top = 150
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Long words (NPCs' speech) broken into lines within its 800 px: in one line they ran out
	# under the minimap.
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.add_theme_color_override("font_color", Color(1, 0.85, 0.35))
	_stamina = _bar(Color(0.95, 0.8, 0.25))
	_stamina.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_stamina.offset_left = -120
	_stamina.offset_right = 120
	_stamina.offset_top = BAR_TOP - 12           # (just over the third action bar)
	_stamina.offset_bottom = BAR_TOP - 4
	add_child(_stamina)
	_cast = _bar(Color(0.95, 0.75, 0.3))
	_cast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_cast.offset_left = -160
	_cast.offset_right = 160
	_cast.offset_top = BAR_TOP - 38              # (over the stamina bar, clear of the action bars)
	_cast.offset_bottom = BAR_TOP - 20
	_cast.visible = false
	add_child(_cast)
	_cast_label = _label(Vector2.ZERO, 14, _cast)
	_cast_label.size = Vector2(320, 18)
	_cast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# XP bar right under the action bar, as wide as it, the numbers on it; money and potions
	# below.
	_xp = _bar(Color(0.55, 0.35, 0.9))
	_xp.anchor_left = 0.5
	_xp.anchor_right = 0.5
	_xp.anchor_top = 1.0
	_xp.anchor_bottom = 1.0
	_xp.offset_left = -3 * 74 + 3
	_xp.offset_right = 3 * 74 - 3
	_xp.offset_top = -40
	_xp.offset_bottom = -26
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0, 0, 0, 0.6)
	frame.border_color = Color(0.55, 0.45, 0.3)
	frame.set_border_width_all(1)
	_xp.add_theme_stylebox_override("background", frame)
	add_child(_xp)
	_xp_text = _label(Vector2(0, -3), 12, _xp)
	_xp_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_xp_text.offset_top = -3
	_xp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xp_label = _label(Vector2(0, 0), 13)
	_xp_label.anchor_left = 0.5
	_xp_label.anchor_right = 0.5
	_xp_label.anchor_top = 1.0
	_xp_label.anchor_bottom = 1.0
	_xp_label.offset_left = -200
	_xp_label.offset_right = 200
	_xp_label.offset_top = -24
	_xp_label.offset_bottom = -4
	_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _label(pos: Vector2, size: int, parent: Node = null) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	Game.text_outline(l, size)
	(parent if parent else self).add_child(l)
	return l


func _bar(color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	b.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.55)
	b.add_theme_stylebox_override("background", back)
	return b


## The unit frames beside the action bar, like the old MMOs' bottom bars: the hero's left of it,
## its bottom level with the bar's, the target's right of it, its top level with the hero's (the
## target frame is lower: no energy bar); their buff rows sit on top.
const FRAME_W := 300
const FRAME_GAP := 16
const BAR_HALF := 3 * 74
const BUTTONS_X := -(BAR_HALF + FRAME_GAP + FRAME_W) / 2.0 - 64.0     ## the camp and potion buttons: from a quarter of the width
const BAR_BOTTOM := -46
const BAR_TOP := BAR_BOTTOM - 3 * 64 - 2 * 6     ## the top of the third action bar (the unit frames line up with it)


## The camp fire's button in the bottom left corner: its icon, the cooldown's clock sweep and
## the seconds left over it; lit up while resting.
var _camp: Panel
var _camp_sweep: Sweep
var _camp_cd: Label
var _camp_style: StyleBoxFlat


func _build_camp() -> void:
	_camp = Panel.new()
	_camp_style = StyleBoxFlat.new()
	_camp_style.bg_color = Color(0.05, 0.04, 0.03, 0.75)
	_camp_style.border_color = Color(0.45, 0.38, 0.28)
	_camp_style.set_border_width_all(2)
	_camp_style.set_corner_radius_all(4)
	_camp.add_theme_stylebox_override("panel", _camp_style)
	_camp.anchor_top = 1.0
	_camp.anchor_bottom = 1.0
	# The two (camp, potion) halfway between the screen's left edge and the hero's frame (a
	# quarter of the width, less half the frame's reach from the middle); in the very corner
	# they were far from the eye.
	_camp.anchor_left = 0.25
	_camp.anchor_right = 0.25
	_camp.offset_left = BUTTONS_X
	_camp.offset_right = BUTTONS_X + 60
	_camp.offset_top = -18 - 60
	_camp.offset_bottom = -18
	add_child(_camp)
	var tex := Icons.get_icon("camp")
	if tex:
		var icon := TextureRect.new()
		icon.texture = tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		icon.position = Vector2(2, 2)
		icon.size = Vector2(56, 56)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_camp.add_child(icon)
	_camp_sweep = Sweep.new()
	_camp_sweep.position = Vector2(2, 2)
	_camp_sweep.size = Vector2(56, 56)
	_camp_sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camp.add_child(_camp_sweep)
	_camp_cd = _label(Vector2(0, 16), 20, _camp)
	_camp_cd.size = Vector2(60, 24)
	_camp_cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var key := _label(Vector2(4, 1), 13, _camp)
	key.text = "C"
	Tip.attach(_camp, func(): return "Camp Fire (C)\nRest by a fire: health, mana and energy come back fast. Moving, an ability or a hit ends it; a hit on a hero sitting by the fire is always critical.\nCooldown %d s." % int(Player.CAMP_COOLDOWN))


## The message log in the bottom left corner: from the screen's edge to the camp fire's button,
## from the bottom to the unit frames' upper edge. On narrow screens the two buttons move toward
## the hero's frame (up to it) so that the log gets LOG_MIN_W.
const LOG_MIN_W := 300.0
var message_log: MessageLog


func _build_log() -> void:
	message_log = MessageLog.new()
	message_log.anchor_top = 1.0
	message_log.anchor_bottom = 1.0
	message_log.offset_top = BAR_TOP
	message_log.offset_bottom = 0
	add_child(message_log)
	get_viewport().size_changed.connect(_place_log)
	_place_log()


func _place_log() -> void:
	var w := get_viewport().get_visible_rect().size.x
	var buttons := 60.0 + 8.0 + 60.0
	var by_hero := w * 0.5 - BAR_HALF - FRAME_GAP - FRAME_W - FRAME_GAP - buttons
	var x := maxf(w * 0.25 + BUTTONS_X, minf(LOG_MIN_W + 8.0, by_hero))
	for b: Array in [[_camp, 0.0], [_potion, 68.0]]:
		(b[0] as Control).offset_left = x + float(b[1]) - w * 0.25
		(b[0] as Control).offset_right = x + float(b[1]) + 60.0 - w * 0.25
	message_log.offset_left = 0
	message_log.offset_right = maxf(x - 8.0, 0.0)


## The healing potion's button beside the camp fire's: its icon, the cooldown's sweep and
## seconds, how many are in the bags; dim with none.
var _potion: Panel
var _potion_sweep: Sweep
var _potion_cd: Label
var _potion_n: Label
var _potion_icon: TextureRect


func _build_potion() -> void:
	_potion = Panel.new()
	_potion.add_theme_stylebox_override("panel", _camp_style.duplicate())
	_potion.anchor_top = 1.0
	_potion.anchor_bottom = 1.0
	_potion.anchor_left = 0.25
	_potion.anchor_right = 0.25
	_potion.offset_left = BUTTONS_X + 60 + 8
	_potion.offset_right = BUTTONS_X + 60 + 8 + 60
	_potion.offset_top = -18 - 60
	_potion.offset_bottom = -18
	add_child(_potion)
	_potion_icon = TextureRect.new()
	_potion_icon.texture = Icons.get_icon("healing_potion")
	_potion_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_potion_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_potion_icon.position = Vector2(2, 2)
	_potion_icon.size = Vector2(56, 56)
	_potion_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_potion.add_child(_potion_icon)
	_potion_sweep = Sweep.new()
	_potion_sweep.position = Vector2(2, 2)
	_potion_sweep.size = Vector2(56, 56)
	_potion_sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_potion.add_child(_potion_sweep)
	_potion_cd = _label(Vector2(0, 16), 20, _potion)
	_potion_cd.size = Vector2(60, 24)
	_potion_cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var key := _label(Vector2(4, 1), 13, _potion)
	key.text = "G"
	_potion_n = _label(Vector2(0, 38), 14, _potion)
	_potion_n.size = Vector2(54, 18)
	_potion_n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Tip.attach(_potion, func(): return "Healing Potion (G)\nRestores %d%% of your health.\nCooldown %d s. In your bags: %d." % [roundi(Items.POTION_HEAL * 100), roundi(Items.POTION_CD), player.potion_count()])


func _update_potion() -> void:
	if _potion == null:
		return
	var left := player.potion_ready - Combatant.now()
	_potion_sweep.frac = clampf(left / Items.POTION_CD, 0.0, 1.0) if left > 0.0 else 0.0
	_potion_cd.text = "%d" % ceili(left) if left > 0.0 else ""
	var n := player.potion_count()
	_potion_n.text = "%d" % n
	_potion_icon.modulate = Color.WHITE if n > 0 else Color(0.4, 0.4, 0.4)


func _update_camp() -> void:
	if _camp == null:
		return
	var left := player.camp_ready_at - Combatant.now()
	_camp_sweep.frac = clampf(left / Player.CAMP_COOLDOWN, 0.0, 1.0) if left > 0.0 else 0.0
	_camp_cd.text = "%d" % ceili(left) if left > 0.0 else ""
	_camp_style.border_color = Color(1.0, 0.7, 0.3) if player.camp else Color(0.45, 0.38, 0.28)


func _dock_frames() -> void:
	var top := BAR_TOP
	for fx: Array in [[_hero, -BAR_HALF - FRAME_GAP - FRAME_W], [_target, BAR_HALF + FRAME_GAP]]:
		var root: Control = fx[0].root
		var h := (root.get_child(0) as ColorRect).size.y
		root.anchor_left = 0.5
		root.anchor_right = 0.5
		root.anchor_top = 1.0
		root.anchor_bottom = 1.0
		root.offset_left = float(fx[1])
		root.offset_right = float(fx[1]) + FRAME_W
		root.offset_top = top
		root.offset_bottom = top + h


## A unit frame: name/level line, health bar with numbers, optional rage bar.
## In stealth: the Stealth icon large in the top middle of the screen (framed, breathing).
var _stealth: Control


func _build_stealth() -> void:
	_stealth = _top_icon("stealth", Color(0.62, 0.45, 0.9), 12)     # where the crossed swords show in a fight (never both)


## Aspect of the Cheetah (hunter): its icon (a cheetah's face) large at the top while it is on:
## where the crossed swords show, under them in a fight.
var _cheetah: Control


## Clearcasting (mage): its icon under the crossed swords while the free spell waits, the
## seconds left on it; it pops in when it procs.
var _clearcast: Control
var _clearcast_time: Label


func _build_clearcast() -> void:
	_clearcast = _top_icon("clearcasting", Color(0.55, 0.75, 1.0), 74)
	if _clearcast == null:
		return
	_clearcast.pivot_offset = Vector2(42, 42)
	_clearcast_time = Label.new()
	_clearcast_time.add_theme_font_size_override("font_size", 18)
	_clearcast_time.add_theme_color_override("font_color", Color(1, 1, 1))
	Game.text_outline(_clearcast_time, 18)
	_clearcast_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clearcast_time.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_clearcast_time.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clearcast.get_child(0).add_child(_clearcast_time)
	_clearcast_time.set_anchors_preset(Control.PRESET_FULL_RECT)
	_clearcast_time.offset_right = -3


## A big framed icon in the top middle of the screen (hidden at first), `top` px from the top.
func _top_icon(icon_name: String, border: Color, top: int) -> Control:
	var tex := Icons.get_icon(icon_name)
	if tex == null:
		return null
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.08, 0.7)
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(3)
	p.add_theme_stylebox_override("panel", sb)
	p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	p.offset_left = -42
	p.offset_right = 42
	p.offset_top = top
	p.offset_bottom = top + 84
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = tex
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	icon.custom_minimum_size = Vector2(78, 78)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(icon)
	p.visible = false
	add_child(p)
	return p


## The rogue's combo points: five round pips under the energy bar (lit: gathered), the frame
## and the buff row below it made room for.
var _combo: Array[Panel] = []


func _build_combo() -> void:
	var bg := _hero.root.get_child(0) as ColorRect
	bg.size.y = 82
	_dock_frames()
	for i in Player.COMBO_MAX:
		var p := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(7)
		sb.border_color = Color(0.55, 0.42, 0.18)
		sb.set_border_width_all(2)
		sb.bg_color = Color(0.12, 0.1, 0.08, 0.9)
		p.add_theme_stylebox_override("panel", sb)
		p.position = Vector2(8 + i * 22, 61)
		p.size = Vector2(14, 14)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hero.root.add_child(p)
		_combo.append(p)


func _frame(pos: Vector2, color: Color, rage: bool) -> Dictionary:
	var root := Control.new()
	root.position = pos
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.35)
	bg.size = Vector2(300, 64 if rage else 50)
	root.add_child(bg)
	var name := _label(Vector2(8, 2), 16, root)
	var hp := _bar(color)
	hp.position = Vector2(8, 24)
	hp.size = Vector2(284, 18)
	root.add_child(hp)
	var hp_text := _label(Vector2(8, 23), 13, root)
	hp_text.size = Vector2(284, 18)
	hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f := {"root": root, "name": name, "hp": hp, "hp_text": hp_text}
	if rage:
		var r := _bar(Color(0.85, 0.15, 0.15))
		r.position = Vector2(8, 46)
		r.size = Vector2(284, 10)
		root.add_child(r)
		f["rage"] = r
	return f


## A row of buffs and debuffs under a unit frame.
func _aura_row(pos: Vector2, parent: Node = null) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.position = pos
	row.size = Vector2(300, 0)
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent else self).add_child(row)
	return row


## Shows a unit's buffs (green frame) then debuffs (red frame): each its icon, darkened by a
## clockwise sweep as its time runs out, with the seconds left over it (the name when there is no icon); the name in the tooltip.
const AURA_PX := 30
const AURA_CLOCK := preload("res://shaders/aura_clock.gdshader")


func _show_auras(row: HFlowContainer, s: Combatant) -> void:
	var list: Array = s.auras() if s else []
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.debuff) < int(b.debuff))
	while row.get_child_count() < list.size():
		var chip := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.05, 0.04, 0.8)
		sb.set_border_width_all(2)
		sb.set_content_margin_all(1)
		chip.add_theme_stylebox_override("panel", sb)
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		Tip.attach(chip, func(): return String(chip.get_meta("tip", "")))
		var box := Control.new()
		box.custom_minimum_size = Vector2(AURA_PX, AURA_PX)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(box)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var clock := ShaderMaterial.new()          # the timer sweep (shaders/aura_clock)
		clock.shader = AURA_CLOCK
		icon.material = clock
		box.add_child(icon)
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 13)
		Game.text_outline(l, 13)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
		row.add_child(chip)
	for i in row.get_child_count():
		var chip := row.get_child(i) as PanelContainer
		chip.visible = i < list.size()
		if not chip.visible:
			continue
		var a: Dictionary = list[i]
		var box := chip.get_child(0) as Control
		var icon := box.get_child(0) as TextureRect
		var l := box.get_child(1) as Label
		var tex := Icons.get_icon(String(a.get("id", a.name)))
		var left := float(a.left)
		var secs := ("%d" % ceili(left)) if left >= 0.0 else ""
		if a.has("count"):
			secs = "%d" % int(a.count)               # charges left (Inner Fire), not a time
		icon.texture = tex
		icon.visible = tex != null
		var total := float(a.get("total", -1.0))
		(icon.material as ShaderMaterial).set_shader_parameter("elapsed", clampf(1.0 - left / total, 0.0, 1.0) if total > 0.0 and left >= 0.0 else -1.0)
		var c := Color(0.95, 0.4, 0.3) if a.debuff else Color(0.45, 0.9, 0.45)
		if tex:
			box.custom_minimum_size = Vector2(AURA_PX, AURA_PX)
			l.text = secs
			l.add_theme_color_override("font_color", Color(1, 1, 1))
		else:
			l.text = String(a.name) + (("  " + secs) if secs != "" else "")
			l.add_theme_color_override("font_color", c.lerp(Color.WHITE, 0.45))
			box.custom_minimum_size = l.get_combined_minimum_size() + Vector2(10, 4)
		chip.set_meta("tip", AbilityText.describe_aura(String(a.get("id", "")), String(a.name), left, int(a.get("tick", 0))))
		(chip.get_theme_stylebox("panel") as StyleBoxFlat).border_color = c


## The action bars: the main one (1–6), the second (Shift+1–4, F1, F2) right above it, the third (Alt+1–6) on top.
func _build_action_bar() -> void:
	var bars := VBoxContainer.new()
	bars.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bars.offset_left = -3 * 74
	bars.offset_right = 3 * 74
	bars.offset_top = BAR_TOP
	bars.offset_bottom = BAR_BOTTOM
	bars.add_theme_constant_override("separation", 6)
	add_child(bars)
	_bar_box = bars
	var third := HBoxContainer.new()
	third.add_theme_constant_override("separation", 6)
	bars.add_child(third)
	var upper := HBoxContainer.new()
	upper.add_theme_constant_override("separation", 6)
	bars.add_child(upper)
	var main := HBoxContainer.new()
	main.add_theme_constant_override("separation", 6)
	bars.add_child(main)
	if not player.loadout_changed.is_connected(_rebuild_bar):
		player.loadout_changed.connect(_rebuild_bar)
	for i in Player.SLOTS:
		var bar := main if i < Player.BAR else (upper if i < 2 * Player.BAR else third)
		var a := player.slot_ability(i)
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(68, 64)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.12, 0.1, 0.08, 0.85)
		sb.border_color = Color(0.55, 0.45, 0.3)
		sb.set_border_width_all(2)
		slot.add_theme_stylebox_override("panel", sb)
		bar.add_child(slot)
		var key := _label(Vector2(5, 1), 14, slot)
		key.text = KeyBinds.slot_text(i, true)        # "5 F", "s1" (Shift+1), "" (no key: set in N)
		if a.is_empty():
			sb.bg_color = Color(0.08, 0.07, 0.06, 0.55)
			_slots.append({"a": a})
			continue
		var desc := AbilityText.describe(player.cls, a, Player.key_name(i))
		Tip.attach(slot, desc)
		var nm := _label(Vector2(4, 18), 11, slot)
		nm.text = String(a.name).replace(" ", "\n")
		# The ability's icon fills the slot (under the key, the cost and the cooldown); the name
		# only when there is none (it is in the tooltip).
		var tex := Icons.get_icon(String(a.id))
		if tex:
			var icon := TextureRect.new()
			icon.texture = tex
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			icon.position = Vector2(2, 2)
			icon.size = Vector2(64, 60)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_child(icon)
			slot.move_child(icon, 0)
			nm.visible = false
		var cost := _label(Vector2(42, 1), 12, slot)
		var c := int(a.get("rage", 0)) + int(a.get("mana", 0)) + int(player.energy_cost(a))
		cost.text = "%d" % c if c > 0 else ""
		if a.has("mana_pct"):
			cost.text = "%d%%" % roundi(float(a.mana_pct) * 100.0)       # (Arcane Missiles: a share of the max mana)
		cost.add_theme_color_override("font_color", Color(1, 0.4, 0.35) if a.has("rage") else (Color(0.5, 0.7, 1.0) if a.has("mana") or a.has("mana_pct") else Color(1, 0.9, 0.3)))
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.6)
		shade.size = Vector2(68, 64)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(shade)
		var sweep := Sweep.new()
		sweep.size = Vector2(68, 64)
		sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(sweep)
		var cd := _label(Vector2(0, 20), 20, slot)
		cd.size = Vector2(68, 24)
		cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# Charges left (Multishot), bottom right.
		var ch := _label(Vector2(0, 42), 15, slot)
		ch.size = Vector2(64, 20)
		ch.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ch.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		ch.add_theme_constant_override("outline_size", 4)
		_slots.append({"a": a, "slot": slot, "shade": shade, "sweep": sweep, "cd": cd, "style": sb, "name": nm, "charges": ch})


## The abilities menu changed the bar: built again on the next frame.
func _rebuild_bar() -> void:
	if _bar_box:
		_bar_box.queue_free()
		_bar_box = null
	_slots.clear()


## The zone's name in large letters when entering it, fading out after a few seconds.
var _zone_box: Control


func show_zone(name: String, subtitle: String) -> void:
	message_log.add(name if subtitle == "" else "%s, %s" % [name, subtitle], MessageLog.PLACE)
	if is_instance_valid(_zone_box):
		_zone_box.queue_free()            # one at a time (into a dungeon right after a zone's)
	var box := VBoxContainer.new()
	_zone_box = box
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.offset_left = -500
	box.offset_right = 500
	box.offset_top = 210
	add_child(box)
	var t := _label(Vector2.ZERO, 54, box)
	t.text = name
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_color", Color(0.98, 0.88, 0.55))
	if subtitle != "":
		var st := _label(Vector2.ZERO, 22, box)
		st.text = subtitle
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.modulate.a = 0.0
	var tw := box.create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 0.8)
	tw.tween_interval(3.5)
	tw.tween_property(box, "modulate:a", 0.0, 1.2)
	tw.tween_callback(box.queue_free)


## Level up: "Level N" in large letters and below it what was learned; the new abilities'
## slots glow on the bar for a while.
func show_level(level: int, learned: Array) -> void:
	message_log.add("Level %d" % level, MessageLog.LEVEL)
	for line: String in learned:
		message_log.add(line, MessageLog.LEVEL)
	_banner("Level %d" % level, learned, Color(1, 0.85, 0.25), Color(0.75, 0.95, 1.0))
	for ab in player.abilities():
		if int(ab.level) == level:
			_fresh[ab.id] = Combatant.now() + 12.0


## On dying, where he fell: the penalty, under a red "You died".
func show_death(lines: Array) -> void:
	var by := player.slain_by if player else ""
	var title := ("You have been slain by %s" % by) if by != "" else ("You fell to your death" if player and player.died_falling else "You died")
	message_log.add(title, MessageLog.DEATH)
	for line: String in lines:
		message_log.add(line, MessageLog.DEATH)
	_banner(title, lines, Color(0.95, 0.25, 0.2), Color(1.0, 0.85, 0.75))


## A big title in the upper middle with lines under it, fading in and out.
func _banner(title: String, lines: Array, title_color: Color, line_color: Color, top := 190) -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.offset_left = -500
	box.offset_right = 500
	box.offset_top = top
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var t := _label(Vector2.ZERO, 58 if title.length() <= 24 else 44, box)     # (a killer's long name)
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_color", title_color)
	for line: String in lines:
		var l := _label(Vector2.ZERO, 24, box)
		l.text = line
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", line_color)
	box.modulate.a = 0.0
	var tw := box.create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 0.4)
	tw.tween_interval(4.0 + 1.5 * lines.size())
	tw.tween_property(box, "modulate:a", 0.0, 1.2)
	tw.tween_callback(box.queue_free)


## Loot (Player.looted) in the loot window left of the hero, not in the combat text.
var _loot_log: LootLog


func show_loot(text: String, color: Color, money: int) -> void:
	if text != "":
		message_log.add("Loot: " + text, color)
	if money > 0:
		message_log.add("Loot: " + Items.money_text(money), MessageLog.MONEY)
	if _loot_log == null:
		_loot_log = LootLog.new()
		_loot_log.anchor_left = 0.5
		_loot_log.anchor_right = 0.5
		_loot_log.anchor_top = 0.5
		_loot_log.anchor_bottom = 0.5
		_loot_log.offset_left = -LOOT_X
		_loot_log.offset_right = -LOOT_X
		_loot_log.offset_top = LOOT_Y
		_loot_log.offset_bottom = LOOT_Y
		_loot_log.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_loot_log.grow_vertical = Control.GROW_DIRECTION_END
		add_child(_loot_log)
	# It grows downwards, but never into the cast bar over the action bars (nor the window's
	# size changed since): the oldest lines go first.
	var h := get_viewport().get_visible_rect().size.y
	_loot_log.max_height = h * 0.5 + BAR_TOP - LOOT_GAP - LOOT_Y
	_loot_log.add(text, color, money)


const LOOT_X := 190.0           ## px left of the screen's middle: its right edge, clear of the hero
const LOOT_Y := 20.0            ## px under the screen's middle: its top, about the hero's waist
const LOOT_GAP := 46.0          ## px kept free over the action bars (the stamina and cast bars)


func show_message(text: String, seconds := 2.5, color := MessageLog.TOLD) -> void:
	message_log.add(text, color)
	_show(text, seconds)


## Why a key pressed did nothing (Player.refused: out of range, not ready, only below 20% health...):
## only on the screen. In the log, hammering the keys buried everything else.
func show_refusal(text: String) -> void:
	_show(text, 2.5)


func _show(text: String, seconds: float) -> void:
	_msg.text = text
	_msg_until = Combatant.now() + seconds


## A tip: like a message, but it stays longer.
func show_hint(text: String) -> void:
	show_message(text, 8.0)


func _unhandled_input(event: InputEvent) -> void:
	if KeyBinds.action(event, "help"):
		_help.visible = not _help.visible
		if player:
			# Remembered with the hero: shown on a new game, gone for good once put away (H).
			player.help_hidden = not _help.visible
			player.saved_point.emit()


func _process(_dt: float) -> void:
	if _quests:
		_quest_hover()
	if player == null:
		return
	_update_camp()
	_update_potion()
	if _slots.is_empty():
		_build_action_bar()
	if _map == null:
		_map = Minimap.new()
		_map.player = player
		_map.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_map.offset_left = -Minimap.SIZE_PX - 16
		_map.offset_top = 14
		add_child(_map)
		# The local time, a digital clock over the map's top edge, half on the map.
		_clock = Label.new()
		_clock.add_theme_font_size_override("font_size", 16)
		_clock.add_theme_color_override("font_color", Color(0.98, 0.92, 0.7))
		_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color(0.08, 0.07, 0.06, 0.85)
		cs.border_color = Color(0.45, 0.38, 0.25)
		cs.set_border_width_all(1)
		cs.set_corner_radius_all(4)
		_clock.add_theme_stylebox_override("normal", cs)
		_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_clock.offset_left = -16 - Minimap.SIZE_PX / 2.0 - 34
		_clock.offset_right = -16 - Minimap.SIZE_PX / 2.0 + 34
		_clock.offset_top = 14 - 12
		_clock.offset_bottom = 14 + 12
		add_child(_clock)
		# The day and night, a round dial on the map's top-left corner (the sun and moon round it).
		var dial := DayDial.new()
		dial.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		var dw := dial.custom_minimum_size.x
		dial.offset_left = -Minimap.SIZE_PX - 16 - dw * 0.35
		dial.offset_right = dial.offset_left + dw
		dial.offset_top = 14 - dw * 0.35
		dial.offset_bottom = dial.offset_top + dw
		add_child(dial)
		# Rich text: done quests stand out in green from the active ones (white).
		_quests = RichTextLabel.new()
		_quests.bbcode_enabled = true
		_quests.fit_content = true
		_quests.scroll_active = false
		_quests.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_quests.add_theme_font_size_override("normal_font_size", 18)
		_quests.add_theme_color_override("default_color", Color(1, 1, 1))
		Game.text_outline(_quests, 18)
		add_child(_quests)
		_quests.anchor_left = 1.0
		_quests.anchor_right = 1.0
		_quests.offset_left = -Minimap.SIZE_PX - 16
		_quests.offset_right = -16
		_quests.offset_top = Minimap.SIZE_PX + 46
		_quests.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		player.quests_changed.connect(_update_quests)
		player.level_banner.connect(show_level)
		player.death_banner.connect(show_death)
		player.entered_town.connect(func(town: String, _zone: String):
			if Combatant.now() - player.respawned_at > 3.0:          # (waking there after a death: quiet)
				show_zone(town, ""))                       # (the town's name alone: the zone's was shown on entering it)
		_combat = CombatIcon.new()
		_combat.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_combat.offset_left = -26
		_combat.offset_right = 26
		_combat.offset_top = 14
		_combat.offset_bottom = 66
		add_child(_combat)
		_build_stealth()
		if player.cls == "mage":
			_build_clearcast()
		if player.cls == "hunter":
			_cheetah = _top_icon("aspect_cheetah", Color(1.0, 0.72, 0.2), 12)
		_update_quests()
		if player.cls == "rogue":
			_build_combo()
		if player.stats.uses_mana or player.stats.uses_energy:
			var fill := StyleBoxFlat.new()
			fill.bg_color = Color(0.25, 0.45, 0.95) if player.stats.uses_mana else Color(0.95, 0.85, 0.2)
			_hero.rage.add_theme_stylebox_override("fill", fill)
		if player.stats.uses_mana:
			# The mana in numbers on its bar, like the health on its (the bar a little taller).
			_hero.rage.size.y = 15
			(_hero.root.get_child(0) as ColorRect).size.y = 68
			var mt := _label(Vector2(8, 45), 11, _hero.root)
			mt.size = Vector2(284, 15)
			mt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_hero["mana_text"] = mt
	var t := Combatant.now()
	var s := player.stats
	_hero.name.text = "%s   %s %d" % [player.hero_name, s.display_name, s.level] if player.hero_name != "" else "%s   level %d" % [s.display_name, s.level]
	_hero.hp.value = float(s.hp) / s.max_hp
	_hero.hp_text.text = "%d / %d" % [s.hp, s.max_hp]
	if _clock:
		var now := Time.get_datetime_dict_from_system()        # the real local time (the computer's), not the day's in the game
		_clock.text = "%02d:%02d" % [now.hour, now.minute]
	_hero.rage.value = (s.mana / s.max_mana) if s.uses_mana else (s.energy / 100.0 if s.uses_energy else s.rage / 100.0)
	if _hero.has("mana_text"):
		_hero.mana_text.text = "%d / %d" % [int(s.mana), int(s.max_mana)]
	if _stealth:
		_stealth.visible = player.stealthed
		if _stealth.visible:
			_stealth.modulate.a = 0.8 + 0.2 * sin(t * 2.5)     # a slow breath
	if _cheetah:
		var on := s.has_buff("aspect_cheetah")
		if on and not _cheetah.visible:
			_cheetah.pivot_offset = Vector2(42, 42)
			_cheetah.scale = Vector2(1.4, 1.4)           # switched on: it pops in
			create_tween().tween_property(_cheetah, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_cheetah.visible = on
		if on:
			var top := 74.0 if s.in_combat() else 12.0
			_cheetah.offset_top = top
			_cheetah.offset_bottom = top + 84.0
	if _clearcast:
		var up := s.has_buff("clearcasting") and float(s.buffs.clearcasting.until) > t
		if up and not _clearcast.visible:
			_clearcast.scale = Vector2(1.5, 1.5)          # it procs: pops in
			create_tween().tween_property(_clearcast, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_clearcast.visible = up
		if up:
			var left := float(s.buffs.clearcasting.until) - t
			_clearcast_time.text = "%d" % ceili(left)
			_clearcast.modulate.a = (0.55 + 0.45 * absf(sin(t * 6.0))) if left < 3.0 else 1.0     # running out: flickers
	for i in _combo.size():
		(_combo[i].get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color(1.0, 0.78, 0.2) if i < player.combo else Color(0.12, 0.1, 0.08, 0.9)
	_cast.visible = not player.casting.is_empty()
	if _cast.visible:
		var c: Dictionary = player.casting
		_cast.value = 1.0 if is_inf(float(c.end)) else (t - float(c.start)) / maxf(float(c.end) - float(c.start), 0.01)
		_cast_label.text = c.a.name
	var e := player.target
	if t > _auras_at:
		_auras_at = t + 0.1
		_show_auras(_hero_auras, s)
		_show_auras(_target_auras, e.stats if e else null)
		for row: HFlowContainer in [_hero_auras, _target_auras]:
			row.position.y = -row.get_combined_minimum_size().y - 4      # on top of the frame, growing up
	_target.root.visible = e != null
	if e:
		var es := e.stats
		_target.name.text = "%s   level %d%s" % [es.display_name, es.level, "   Elite" if es.tier == "elite" else ("   Champion" if es.tier == "champion" else ("   Boss" if es.tier == "boss" else ""))]
		_target.hp.value = float(es.hp) / es.max_hp
		_target.hp_text.text = "%d / %d" % [es.hp, es.max_hp]
		var qs := player.quests_for(e)
		_target_quest.text = "\n".join(qs.map(func(q): return Player.quest_line(q)))
		_target_quest.visible = not qs.is_empty()
		var all_done := qs.all(func(q): return q[1] >= q[2])
		_target_quest.add_theme_color_override("font_color", Color(0.44, 0.89, 0.44) if all_done else Color(1.0, 0.82, 0.0))     # (done: green, as in the tooltip)
	for sl in _slots:
		var a: Dictionary = sl.a
		if a.is_empty():
			continue
		var why := player.ability_problem(a)
		# The clock runs over the ability's own cooldown or the global cooldown, whichever ends
		# later.
		var own := float(player.cooldowns.get(a.id, 0.0)) - t
		if a.has("charges"):
			sl.charges.text = "%d" % player.charges_of(a)
			if player.charges_of(a) > 0:
				own = 0.0                 # (one left: usable, no sweep for the next one)
		var gcd := (player.gcd_until - t) if not a.id in Player.OFF_GCD else 0.0
		var left := maxf(own, gcd)
		var total := player.cooldown_running(a) if own >= gcd else player.gcd_len
		var learned := s.level >= int(a.level)
		sl.sweep.frac = clampf(left / maxf(total, 0.01), 0.0, 1.0) if left > 0.0 and learned else 0.0
		sl.cd.text = ("%d" % ceili(left)) if left > 1.5 else ""
		# Under the global cooldown's sweep the slot still shows whether the ability could be used
		# once it ends (Overwhelm without a dodge, Victory Rush without a kill stay dark); the name is white only when it can
		# be used right now.
		var after_gcd := player.ability_problem(a, true) if why != "" else ""
		sl.shade.visible = why != "" and (sl.sweep.frac == 0.0 or (own <= 0.0 and after_gcd != ""))
		sl.shade.color = Color(0, 0, 0, 0.75) if not learned else Color(0, 0, 0, 0.45)
		(sl.name as Label).add_theme_color_override("font_color", Color.WHITE if why == "" else Color(0.55, 0.53, 0.5))
		sl.style.border_color = Color(1, 0.85, 0.3) if (a.id in ["overwhelm", "victory_rush"] and after_gcd == "" and learned) else Color(0.55, 0.45, 0.3)
		if t < float(_fresh.get(a.id, 0.0)):      # just learned: the border pulses
			sl.style.border_color = Color(0.55, 0.45, 0.3).lerp(Color(0.5, 0.95, 1.0), 0.5 + 0.5 * sin(t * 6.0))
	_combat.visible = s.in_combat() and not s.dead
	_stamina.value = player.stamina
	_stamina.visible = player.stamina < 0.999
	var need := Rules.xp_to_next(s.level)
	_xp.value = float(player.xp) / need
	_xp_text.text = "XP %d / %d" % [player.xp, need]
	_xp_label.text = "%s      potions %d" % [Items.money_text(player.money), player.potion_count()]
	if t > _msg_until:
		_msg.text = ""
	var p := player.global_position
	_info.text = "%d FPS    x %.0f  z %.0f" % [Engine.get_frames_per_second(), p.x, p.z]


## The quest tracker under the minimap: active quests and their progress.
func _update_quests() -> void:
	var lines := []
	for q in player.quests.active:
		var title := String(q.title).replace("[", "[lb]")
		var way := Quests.has_way(q)
		var col := player.quests.color_of(q).to_html(false) if Quests.has_color(q) else "7fe06a"     # (its marks' on the minimap)
		if way:
			title = "► " + title
		if q.has("find"):
			# A side quest (SideQuests): its count while it has one, and where it goes next.
			var done := int(q.have) >= int(q.need)
			var hint := String(q.get("done_hint" if done else "hint", ""))
			var prog := ("  %d/%d" % [int(q.have), int(q.need)]) if int(q.need) > 1 and not done else ""
			lines.append("[color=#%s]%s%s%s[/color]" % ["7fe06a" if done and not way else col, title, prog, ("  — " + hint) if hint != "" else ""])
		elif q.has("lamp"):
			lines.append("[color=#%s]%s  — sell it to a merchant[/color]" % [Items.QUEST_COLOR.to_html(false), title])
		elif q.has("figure"):
			lines.append("[color=#%s]%s  — to someone who knows its value[/color]" % [Items.QUEST_COLOR.to_html(false), title])
		elif q.has("book"):
			lines.append("[color=#7fe06a]%s  — to a wizard[/color]" % title)
		elif int(q.have) >= int(q.need):
			lines.append("[color=#7fe06a]%s  — done, ready to turn in[/color]" % title)
		elif q.has("lair"):
			lines.append("[color=#%s]%s[/color]  bosses %d/%d" % [col, title, int(q.have), int(q.need)])
		elif q.has("champion"):
			lines.append("[color=#%s]%s[/color]  %d/%d" % [col, title, int(q.have), int(q.need)])
		else:
			lines.append("[color=#%s]%s[/color]  %d/%d" % [col, title, int(q.have), int(q.need)])
	# The zone's main story, while none of its steps is open: who has the next one.
	var z := World.zones.zone_at(player.global_position) if World.zones and World.dungeon == null else null
	if z and z.tale and is_instance_valid(z.tale.giver) and player.quests.find_quest("story").is_empty() and not player.quests.story_of(z).done:
		lines.push_front("[color=#%s]%s  — speak to %s in %s[/color]" % [Quests.STORY_COLOR.to_html(false), z.tale.data.title, z.tale.giver.title, z.town_name])
	_quest_lines = player.quests.active.duplicate()
	if lines.size() > _quest_lines.size():
		_quest_lines.push_front({})
	_quests.text = ("Quests\n" + "\n".join(lines)) if not lines.is_empty() else ""


## The quest whose line in the tracker lies under `at`, {} if none.
func _quest_at(at: Vector2) -> Dictionary:
	if _quest_lines.is_empty() or not _quests.is_visible_in_tree() or not _quests.get_global_rect().has_point(at):
		return {}
	var y := at.y - _quests.global_position.y
	for k in range(_quest_lines.size(), 0, -1):             # (a paragraph each, under the heading)
		if y >= _quests.get_paragraph_offset(k):
			return _quest_lines[k - 1]
	return {}


## The mouse over a quest in the tracker: what its giver said, beside it. (Asked each frame: the tracker
## itself takes no mouse, so that clicks and drags there still go to the world.)
func _quest_hover() -> void:
	var vp := get_viewport()
	var at := vp.get_mouse_position()
	var on := Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and vp.gui_get_hovered_control() == null
	if _quest_test.y >= 0.0:
		at = _quests.global_position + _quest_test
		on = true
	var q := _quest_at(at) if on else {}
	if q.is_empty():
		if _quest_tip:
			_quest_tip.visible = false
		return
	if _quest_tip == null:
		_quest_tip = PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.07, 0.06, 0.05, 0.94)
		st.border_color = Color(0.5, 0.4, 0.25)
		st.set_border_width_all(2)
		st.set_corner_radius_all(4)
		st.set_content_margin_all(12)
		_quest_tip.add_theme_stylebox_override("panel", st)
		_quest_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := RichTextLabel.new()
		t.name = "Text"
		t.bbcode_enabled = true
		t.fit_content = true
		t.scroll_active = false
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.custom_minimum_size.x = 380
		t.add_theme_font_size_override("normal_font_size", 17)
		_quest_tip.add_child(t)
		add_child(_quest_tip)
	var w := Quests.words(q)
	var said := String(w[1]).replace("[", "[lb]")
	var text := "[color=#%s]%s[/color]\n[color=#a8a294]%s[/color]\n\n%s" % [player.quests.color_of(q).to_html(false), String(q.title).replace("[", "[lb]"),
		"Level %d%s" % [int(q.get("level", 1)), "  ·  " + String(q.zone_name) if String(q.get("zone_name", "")) != "" else ""],
		("[color=#ffd966]%s:[/color] " % w[0] if String(w[0]) != "" else "") + said]
	var label: RichTextLabel = _quest_tip.get_node("Text")
	if label.text != text:
		label.text = text
	_quest_tip.visible = true
	_quest_tip.reset_size()
	_quest_tip.global_position = Vector2(_quests.global_position.x - _quest_tip.size.x - 14.0,
		clampf(at.y - 20.0, 8.0, maxf(8.0, vp.get_visible_rect().size.y - _quest_tip.size.y - 8.0)))


var _quest_test := Vector2(0, -1)     ## test (--quest-hover Y): the mouse this far down the tracker
