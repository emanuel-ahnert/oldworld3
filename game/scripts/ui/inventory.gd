class_name Inventory
extends CanvasLayer
## The bags window (B or I): a paper doll on the left (the hero, live, the equipped items in
## slots round it; click one to take it off), the hero's numbers,
## the bag (click: equip or drink, right-click at a vendor: sell, elsewhere: throw away, asked
## once) and, close to an inn, the
## merchant's goods (click to buy). Doesn't pause the game.

var player: Player
var _panel: PanelContainer
var _slots := {}                ## slot -> its Button on the paper doll
var _doll_vp: SubViewport
var _name: Label                ## the hero's name over the doll
var _doll_cam: Camera3D
var _doll_yaw := 0.0            ## how far the doll is turned (dragging it with the left button)
var _layer_at := 0.0
## The hero on the paper doll: a second camera that sees only this render layer (the hero's
## meshes get it too), lit by its own ambient light so it reads at night.
const DOLL_LAYER := 20
const DOLL_TURN := 0.012        ## radians per pixel dragged (its frame's width: about a third of a turn)
const DOLL_LEFT := ["head", "neck", "chest"]
const DOLL_RIGHT := ["hands", "legs", "feet", "ring"]
const DOLL_BOTTOM := ["main", "off", "ranged"]
var _bag_grid: GridContainer
var _stats: Label
var _money: Label
var _shop_box: VBoxContainer
var _shop_list: VBoxContainer
var _shop: Array = []
var _shop_title: Label
var _wiz_box: VBoxContainer
var _wiz_title: Label
var _wiz_list: VBoxContainer
var _gamble_box: VBoxContainer
var _tan_box: VBoxContainer
var _tan_title: Label
var _tan_list: VBoxContainer
var _tan_swatches: GridContainer
var _tan_cost: Label
var _tan_pick: Dictionary = {}       ## the piece chosen at the tanner (worn or in the bags)
var _tan_part := "dye"               ## which of its parts is being dyed (Items.dye_parts): "dye", "dye2", "dye3"
var _tan_parts: HBoxContainer
var _cr_box: VBoxContainer           ## the crafter's (blacksmith, leatherworker, tailor): reforging
var _cr_title: Label
var _cr_hint: Label
var _cr_list: VBoxContainer
var _cr_looks: GridContainer
var _cr_cost: Label
var _cr_pick: Dictionary = {}
var _cr_trade := ""
var _mail_box: VBoxContainer         ## the mailbox's (Mail)
var _mail_hint: Label
var _mail_to_list: VBoxContainer
var _mail_to_scroll: ScrollContainer
const MAIL_TO_ROWS := 7              ## heroes seen at once in it
var _mail_in_title: Label
var _mail_in_list: VBoxContainer
var _mail_others: Array = []         ## the player's other characters (Mail.others), read on arriving
var _mail_to: Dictionary = {}        ## the one written to
var _gamble_list: VBoxContainer
var _gamble_title: Label
var _gamble: Array = []          ## the gambler's base items (Items.gamble_base), new each visit
var _gamble_open := false
var _shop_for := -1.0          ## merchant_until when the stock was made (a new visit restocks)
var _dirty := true
## The item tooltip, drawn by the window itself every frame for the button under the mouse (a
## button's own tooltip_text, taken over): the engine's showed only after the mouse moved onto a
## button, and the bag's buttons are made anew after every change (a sale), so it vanished
## until the mouse went out and back in.
var _tip: PanelContainer
var _tip_text: RichTextLabel
## The hero as a piece would look on him, in the tooltip of a crafter's or the tanner's choice (a button's
## "preview" meta: the piece so changed): a figure of its own in a world of its own, turning.
var _pv: SubViewportContainer
var _pv_cam: Camera3D
var _pv_hero: Humanoid
var _pv_of: Dictionary = {}
var _pv_yaw := 0.0
## Where its camera looks for each slot: [m over the ground, m away].
const PV_AT := {"head": [1.62, 1.5], "chest": [0.95, 3.8], "hands": [1.0, 2.6], "legs": [0.62, 2.7], "feet": [0.3, 1.9]}
const PV_TURN := 0.7            ## radians a second


func _ready() -> void:
	layer = 5
	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_right = -24
	_panel.offset_top = -300
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.05, 0.9)
	style.border_color = Color(0.55, 0.45, 0.3)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_panel.add_child(row)

	var left := VBoxContainer.new()
	row.add_child(left)
	left.add_child(_title("Equipment"))
	left.add_child(_make_doll())
	_stats = _text(15)
	left.add_child(_stats)

	var mid := VBoxContainer.new()
	row.add_child(mid)
	mid.add_child(_title("Bags"))
	_bag_grid = GridContainer.new()
	_bag_grid.columns = 4
	mid.add_child(_bag_grid)
	_money = _text(17)
	mid.add_child(_money)
	var hint := _text(13)
	hint.text = "Click: equip / drink / use    Right-click: sell at a vendor, send at a mailbox, else throw away\nHover for details    B or I closes"
	hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	mid.add_child(hint)

	_shop_box = VBoxContainer.new()
	row.add_child(_shop_box)
	_shop_title = _title("Merchant")
	_shop_box.add_child(_shop_title)
	_shop_list = VBoxContainer.new()
	_shop_box.add_child(_shop_list)

	# The town's gambler, when near him: base items, what they are comes out once bought.
	_gamble_box = VBoxContainer.new()
	row.add_child(_gamble_box)
	_gamble_title = _title("Gambler")
	_gamble_box.add_child(_gamble_title)
	var gh := _text(13)
	gh.text = "Pick a piece and pay: it is made\nas you buy it. You never know.\nHe buys your things too (right-click)."
	gh.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	_gamble_box.add_child(gh)
	_gamble_list = VBoxContainer.new()
	_gamble_box.add_child(_gamble_list)
	# New wares at will (free): another base for every slot, as often as the hero likes.
	var again := _item_button({}, 260, "Show me something else")
	again.custom_minimum_size.y = 34
	again.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	again.pressed.connect(_regamble)
	_gamble_box.add_child(again)
	_gamble_box.visible = false

	# The town's wizard, when near him: each enchanted weapon (worn or in the bags) and what it
	# costs to have its enchantment drawn back out into its orb.
	_wiz_box = VBoxContainer.new()
	row.add_child(_wiz_box)
	_wiz_title = _title("Wizard")
	_wiz_box.add_child(_wiz_title)
	var wh := _text(13)
	wh.text = "Extract an enchant into an orb\n(the weapon stays)."
	wh.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	_wiz_box.add_child(wh)
	_wiz_list = VBoxContainer.new()
	_wiz_box.add_child(_wiz_list)
	# His second service: off to a zone the hero has been to (Player.teleport_to), picked on the
	# world map.
	var tp := _text(13)
	tp.text = "\nTeleport to a zone you have visited."
	tp.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	_wiz_box.add_child(tp)
	var tb := Button.new()
	tb.text = "Teleport — %s" % Items.money_text(Player.TELEPORT_COST)
	tb.custom_minimum_size = Vector2(260, 34)
	tb.add_theme_color_override("font_color", Color(0.7, 0.8, 1.0))
	tb.pressed.connect(func():
		if WorldMap.instance:
			WorldMap.instance.pick(player.teleport_to))
	_wiz_box.add_child(tb)
	_wiz_box.visible = false

	# The town's tanner, when near him: the armour worn and in the bags; one picked, his dyes
	# (or for mail and plate the finishes) as swatches, and what it costs.
	_tan_box = VBoxContainer.new()
	row.add_child(_tan_box)
	_tan_title = _title("Tanner")
	_tan_box.add_child(_tan_title)
	var th := _text(13)
	th.text = "Pick a piece, then its new colour."
	th.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	_tan_box.add_child(th)
	var ts := ScrollContainer.new()
	ts.custom_minimum_size = Vector2(270, 300)
	ts.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tan_box.add_child(ts)
	_tan_list = VBoxContainer.new()
	ts.add_child(_tan_list)
	_tan_cost = _text(14)
	_tan_box.add_child(_tan_cost)
	_tan_parts = HBoxContainer.new()
	_tan_parts.add_theme_constant_override("separation", 6)
	_tan_box.add_child(_tan_parts)
	_tan_swatches = GridContainer.new()
	_tan_swatches.columns = 6
	_tan_swatches.add_theme_constant_override("h_separation", 6)
	_tan_swatches.add_theme_constant_override("v_separation", 6)
	_tan_box.add_child(_tan_swatches)
	_tan_box.visible = false

	# The town's crafters, when near one: the armour of his trade worn and in the bags that has
	# more than one look; one picked, its looks as buttons, and what it costs.
	_cr_box = VBoxContainer.new()
	row.add_child(_cr_box)
	_cr_title = _title("Blacksmith")
	_cr_box.add_child(_cr_title)
	_cr_hint = _text(13)
	_cr_hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	_cr_box.add_child(_cr_hint)
	var cs := ScrollContainer.new()
	cs.custom_minimum_size = Vector2(270, 300)
	cs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cr_box.add_child(cs)
	_cr_list = VBoxContainer.new()
	cs.add_child(_cr_list)
	_cr_cost = _text(14)
	_cr_box.add_child(_cr_cost)
	_cr_looks = GridContainer.new()
	_cr_looks.columns = 2
	_cr_looks.add_theme_constant_override("h_separation", 6)
	_cr_looks.add_theme_constant_override("v_separation", 6)
	_cr_box.add_child(_cr_looks)
	_cr_box.visible = false
	# The town's mailbox: who the next item goes to, and the mail that waits for the hero.
	_mail_box = VBoxContainer.new()
	row.add_child(_mail_box)
	_mail_box.add_child(_title("Mailbox"))
	_mail_hint = _text(13)
	_mail_hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	_mail_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mail_hint.custom_minimum_size.x = 260
	_mail_box.add_child(_mail_hint)
	_mail_to_list = VBoxContainer.new()
	_mail_to_scroll = ScrollContainer.new()          # (any number of heroes: the list scrolls)
	_mail_to_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_mail_to_scroll.add_child(_mail_to_list)
	_mail_box.add_child(_mail_to_scroll)
	_mail_in_title = _title("Your mail")
	_mail_box.add_child(_mail_in_title)
	_mail_in_list = VBoxContainer.new()
	_mail_box.add_child(_mail_in_list)
	_mail_box.visible = false
	visible = false


func _make_doll() -> Control:
	var doll := HBoxContainer.new()
	doll.add_theme_constant_override("separation", 8)
	var lcol := VBoxContainer.new()
	var rcol := VBoxContainer.new()
	for col in [lcol, rcol]:
		col.alignment = BoxContainer.ALIGNMENT_BEGIN        # both from the top: head level with the gloves
		col.add_theme_constant_override("separation", 8)
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 6)
	# The hero's name over the doll.
	_name = Label.new()
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override("font_size", 20)
	_name.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	mid.add_child(_name)
	var frame := PanelContainer.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0.12, 0.1, 0.08, 0.9)
	fs.border_color = Color(0.35, 0.29, 0.2)
	fs.set_border_width_all(1)
	fs.set_corner_radius_all(4)
	frame.add_theme_stylebox_override("panel", fs)
	# Held with the left button and dragged, the doll turns with the mouse. (The frame keeps the mouse
	# while the button is held, so the drag may leave it, and the world's camera stays still.)
	frame.mouse_default_cursor_shape = Control.CURSOR_HSIZE
	frame.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_doll_yaw = wrapf(_doll_yaw - ev.relative.x * DOLL_TURN, -PI, PI)
			frame.accept_event())
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(190, 300)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_doll_vp = SubViewport.new()
	_doll_vp.transparent_bg = true
	_doll_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_doll_cam = Camera3D.new()
	_doll_cam.cull_mask = 1 << (DOLL_LAYER - 1)
	_doll_cam.fov = 30.0
	_doll_cam.environment = _doll_light()
	_doll_vp.add_child(_doll_cam)
	svc.add_child(_doll_vp)
	frame.add_child(svc)
	mid.add_child(frame)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 8)
	mid.add_child(bottom)
	for pair in [[lcol, DOLL_LEFT], [rcol, DOLL_RIGHT], [bottom, DOLL_BOTTOM]]:
		for slot: String in pair[1]:
			var b := _item_button({}, 70, "")
			b.custom_minimum_size = Vector2(70, 70)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.add_theme_font_size_override("font_size", 11)
			b.pressed.connect(func(): player.unequip(slot))
			pair[0].add_child(b)
			_slots[slot] = b
	doll.add_child(lcol)
	doll.add_child(mid)
	doll.add_child(rcol)
	return doll


static func _doll_light() -> Environment:
	# The doll's light comes from its camera's own environment: a sky lighting it from all round,
	# bright and warm above and to one side, dim below (its shape shows), the background
	# still clear. (A lamp on the doll's layer lit the hero out in the world as well while the
	# bags were open: the doll's viewport draws the same world, the hero's meshes in both views.)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(1.0, 0.97, 0.9)
	sky_mat.sky_energy_multiplier = 1.6
	sky_mat.sky_horizon_color = Color(0.78, 0.72, 0.64)
	sky_mat.ground_horizon_color = Color(0.42, 0.38, 0.33)
	sky_mat.ground_bottom_color = Color(0.18, 0.16, 0.14)
	sky_mat.sun_angle_max = 40.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.7
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return env


## The paper doll's camera in front of the hero, or round it as far as the doll is turned; the hero's meshes (weapons change) on its layer.
func _doll_process() -> void:
	var t := Combatant.now()
	if t >= _layer_at:
		_layer_at = t + 0.5
		for v: VisualInstance3D in player.find_children("*", "VisualInstance3D", true, false):
			v.set_layer_mask_value(DOLL_LAYER, true)
	var at := player.global_transform * Vector3(0, 1.0, -3.9).rotated(Vector3.UP, _doll_yaw)
	_doll_cam.global_transform = Transform3D(Basis(), at).looking_at(player.global_position + Vector3(0, 0.98, 0), Vector3.UP)


func _title(text: String) -> Label:
	var l := _text(20)
	l.text = text
	l.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
	return l


func _text(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	return l


## The tanner's panel: every dyeable piece (worn first), the picked one's dyes as swatches.
func _tanner_rebuild() -> void:
	for c in _tan_list.get_children():
		c.queue_free()
	for c in _tan_swatches.get_children():
		c.queue_free()
	for c in _tan_parts.get_children():
		c.queue_free()
	_tan_title.text = "%s <Tanner>" % player.tanner_name if player.tanner_name != "" else "Tanner"
	var pieces := []
	for slot in Items.ARMOR_SLOTS:
		if Items.dyeable(player.equipped.get(slot, {})):
			pieces.append(player.equipped[slot])
	for it in player.bag:
		if Items.dyeable(it):
			pieces.append(it)
	if not pieces.any(func(it): return is_same(it, _tan_pick)):
		_tan_pick = {}
	for it: Dictionary in pieces:
		var worn := player.equipped.values().any(func(e): return is_same(e, it))
		var dyed := Items.dye_text(Items.dye_kind(it), String(it.dye)) if it.has("dye") else "Undyed"
		# (its parts dyed on their own on a line of their own: after the dye they were cut off)
		var own := []
		for p: Array in Items.dye_parts(it):
			if p[0] != "dye" and it.has(p[0]):
				own.append("%s %s" % [p[1], String(it[p[0]])] if own.is_empty() else "%s %s" % [String(p[1]).to_lower(), String(it[p[0]])])
		if not own.is_empty():
			dyed += "\n" + ", ".join(own)
		var b := _item_button(it, 260, "%s%s\n%s" % [it.name, "  (worn)" if worn else "", dyed])
		b.custom_minimum_size.y = 46 if own.is_empty() else 64
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if is_same(it, _tan_pick):
			var sel := (b.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
			sel.border_color = Color(0.95, 0.8, 0.45)
			sel.set_border_width_all(2)
			b.add_theme_stylebox_override("normal", sel)
		b.pressed.connect(func():
			if not is_same(_tan_pick, it):
				_tan_part = "dye"
			_tan_pick = it
			_dirty = true)
		_tan_list.add_child(b)
	if pieces.is_empty():
		var none := _text(14)
		none.text = "Nothing that could be dyed."
		_tan_list.add_child(none)
	if _tan_pick.is_empty():
		_tan_cost.text = ""
		return
	var cost := Items.dye_cost(_tan_pick)
	_tan_cost.text = "%s: %s" % [_tan_pick.name, Items.money_text(cost)]
	_tan_cost.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7) if player.money >= cost else Color(0.6, 0.5, 0.45))
	var kind := Items.dye_kind(_tan_pick)
	# A piece of several colours (a mantled robe: the robe, its mantle, its belt): its parts dyed
	# one at a time, the one being dyed framed in gold (as the piece picked is).
	var parts := Items.dye_parts(_tan_pick)
	if not parts.any(func(p): return p[0] == _tan_part):
		_tan_part = "dye"
	if parts.size() > 1:
		for pt: Array in parts:
			var pb := Button.new()
			pb.text = pt[1]
			pb.toggle_mode = true
			pb.button_pressed = _tan_part == pt[0]
			pb.focus_mode = Control.FOCUS_NONE
			pb.add_theme_font_size_override("font_size", 13)
			if pb.button_pressed:
				var sel := (pb.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
				sel.border_color = Color(0.95, 0.8, 0.45)
				sel.set_border_width_all(2)
				for s: String in ["normal", "hover", "pressed", "hover_pressed"]:
					pb.add_theme_stylebox_override(s, sel)
			var which: String = pt[0]
			pb.pressed.connect(func():
				_tan_part = which
				_dirty = true)
			_tan_parts.add_child(pb)
	var dyes: Array = Items.dyes_for(kind, true) if _tan_part == "dye" else Items.CLOTH_DYES.keys()
	for dye: String in dyes:
		var sw := Button.new()
		sw.custom_minimum_size = Vector2(36, 36)
		sw.focus_mode = Control.FOCUS_NONE
		sw.tooltip_text = Items.dye_text(kind, dye)
		var st := StyleBoxFlat.new()
		st.bg_color = Items.dye_color(kind, dye)
		st.set_corner_radius_all(4)
		var current := String(_tan_pick.get(_tan_part, "")) == dye
		st.border_color = Color(0.95, 0.85, 0.5) if current else Color(0.1, 0.08, 0.06)
		st.set_border_width_all(3 if current else 1)
		sw.add_theme_stylebox_override("normal", st)
		var hv := st.duplicate() as StyleBoxFlat
		hv.border_color = Color(1, 1, 1)
		hv.set_border_width_all(2)
		sw.add_theme_stylebox_override("hover", hv)
		sw.add_theme_stylebox_override("pressed", hv)
		var pick := _tan_pick
		var part := _tan_part
		sw.pressed.connect(func():
			player.dye_item(pick, dye, part)
			_dirty = true)
		if dye != Items.INVISIBLE:
			var dyed := pick.duplicate(true)
			if part == "dye":
				Items.dye(dyed, dye)
			else:
				dyed[part] = dye
			sw.set_meta("preview", dyed)
		_tan_swatches.add_child(sw)


## The mailbox's panel: the player's other characters with the room left in their mailboxes, the
## one written to framed, and under them the hero's own mail in its places.
func _mail_rebuild() -> void:
	for c in _mail_to_list.get_children() + _mail_in_list.get_children():
		c.queue_free()
	if not _mail_box.visible:
		return
	if _mail_others.is_empty():
		_mail_hint.text = "You have no other characters to write to."
	elif _mail_to.is_empty():
		_mail_hint.text = "Choose who to send something to."
	else:
		_mail_hint.text = "Right-click an item in your bags to send it to %s." % _mail_to.name
	for o: Dictionary in _mail_others:
		var n := Mail.waiting(o.id).size()
		var b := _item_button({}, 260, "%s, %s %d — %s" % [o.name, Player.CLASSES[o["class"]].name, int(o.level),
			"mailbox full" if n >= Mail.SLOTS else "%d/%d" % [n, Mail.SLOTS]])
		b.custom_minimum_size.y = 34
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if n >= Mail.SLOTS:
			b.add_theme_color_override("font_color", Color(0.6, 0.5, 0.45))
		if is_same(o, _mail_to):
			var sel := (b.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
			sel.border_color = Color(0.95, 0.8, 0.45)
			sel.set_border_width_all(2)
			b.add_theme_stylebox_override("normal", sel)
		b.pressed.connect(func():
			_mail_to = o
			_dirty = true)
		_mail_to_list.add_child(b)
	_mail_to_scroll.custom_minimum_size = Vector2(272, 38 * mini(_mail_others.size(), MAIL_TO_ROWS))
	var box := Mail.waiting(Game.slot)
	_mail_in_title.text = "Your mail  %d/%d" % [box.size(), Mail.SLOTS]
	for i in maxi(Mail.SLOTS, box.size()):
		if i >= box.size():
			var none := _item_button({}, 260, "empty")
			none.alignment = HORIZONTAL_ALIGNMENT_LEFT
			none.mouse_filter = Control.MOUSE_FILTER_IGNORE
			none.add_theme_color_override("font_color", Color(0.45, 0.43, 0.4))
			_mail_in_list.add_child(none)
			continue
		var it: Dictionary = box[i].item
		var b := _item_button(it, 260, "%s%s\nfrom %s" % [it.name, " x%d" % int(it.count) if it.slot == "potion" else "", box[i].from])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(player.take_mail.bind(i))
		_mail_in_list.add_child(b)


## The crafter's panel: every piece of his trade with more than one look (worn first), the
## picked one's looks as buttons, its own framed.
func _crafter_rebuild() -> void:
	for c in _cr_list.get_children():
		c.queue_free()
	for c in _cr_looks.get_children():
		c.queue_free()
	if _cr_trade == "":
		return
	var trade_name := _cr_trade.capitalize()
	_cr_title.text = "%s <%s>" % [player.crafter_name, trade_name] if player.crafter_name != "" else trade_name
	_cr_hint.text = "Pick a piece, then its new %s." % ("cut" if _cr_trade == "tailor" else "shape")
	var pieces := []
	for slot in Items.ARMOR_SLOTS:
		if not Items.looks(player.equipped.get(slot, {}), player.cls, _cr_trade).is_empty():
			pieces.append(player.equipped[slot])
	for it in player.bag:
		if not Items.looks(it, player.cls, _cr_trade).is_empty():
			pieces.append(it)
	if not pieces.any(func(it): return is_same(it, _cr_pick)):
		_cr_pick = {}
	for it: Dictionary in pieces:
		var worn := player.equipped.values().any(func(e): return is_same(e, it))
		var now := String(it.kind).capitalize()          # (cloth at the leatherworker's)
		for lk: Array in Items.looks(it, player.cls, _cr_trade):
			if lk[0] == Items.look(it, player.cls):
				now = lk[1]
		var b := _item_button(it, 260, "%s%s\n%s" % [it.name, "  (worn)" if worn else "", now])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if is_same(it, _cr_pick):
			var sel := (b.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
			sel.border_color = Color(0.95, 0.8, 0.45)
			sel.set_border_width_all(2)
			b.add_theme_stylebox_override("normal", sel)
		b.pressed.connect(func():
			_cr_pick = it
			_dirty = true)
		_cr_list.add_child(b)
	if pieces.is_empty():
		var none := _text(14)
		none.text = {"blacksmith": "No mail or plate to reforge.", "leatherworker": "No leather to recut.",
			"tailor": "No cloth to retailor."}.get(_cr_trade, "Nothing to rework.")
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.custom_minimum_size.x = 260
		_cr_list.add_child(none)
	if _cr_pick.is_empty():
		_cr_cost.text = ""
		return
	var cost := Items.reforge_cost(_cr_pick)
	_cr_cost.text = "%s: %s" % [_cr_pick.name, Items.money_text(cost)]
	_cr_cost.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7) if player.money >= cost else Color(0.6, 0.5, 0.45))
	var current := Items.look(_cr_pick, player.cls)
	for lk: Array in Items.looks(_cr_pick, player.cls, _cr_trade):
		var lb := Button.new()
		lb.text = lk[1]
		lb.custom_minimum_size = Vector2(127, 34)
		lb.focus_mode = Control.FOCUS_NONE
		lb.add_theme_font_size_override("font_size", 13)
		if lk[0] == current:
			var sel := (lb.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
			sel.border_color = Color(0.95, 0.8, 0.45)
			sel.set_border_width_all(2)
			for st: String in ["normal", "hover", "pressed", "disabled"]:
				lb.add_theme_stylebox_override(st, sel)
			lb.disabled = true
			lb.add_theme_color_override("font_disabled_color", Color(0.95, 0.85, 0.6))
		elif player.money < cost:
			lb.add_theme_color_override("font_color", Color(0.6, 0.5, 0.45))
		var pick := _cr_pick
		var style: String = lk[0]
		lb.pressed.connect(func():
			player.reforge_item(pick, style)
			_dirty = true)
		var made := pick.duplicate(true)
		if style != current:
			Items.reforge(made, style, player.cls)
		lb.tooltip_text = "%s\n%s" % [lk[1], "As it is now" if style == current else Items.money_text(cost)]
		lb.set_meta("preview", made)
		_cr_looks.add_child(lb)


func _item_button(item: Dictionary, width: float, text: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(width, 46)
	b.text = text
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size", 13)
	if not item.is_empty():
		var c := Items.color(item)
		b.add_theme_color_override("font_color", c)
		b.add_theme_color_override("font_hover_color", c.lightened(0.3))
		b.tooltip_text = Items.describe(item, player.cls, player.stats.level)
		b.set_meta("tip_color", c)               # (the tooltip's name in the rarity's colour)
		if Items.problem(item, player.cls, player.stats.level) != "":
			b.add_theme_color_override("font_color", Color(0.85, 0.3, 0.25))
	b.focus_mode = Control.FOCUS_NONE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.16, 0.14, 0.12, 0.95)
	st.border_color = Items.color(item).darkened(0.4) if not item.is_empty() else Color(0.3, 0.27, 0.22)
	st.set_border_width_all(1)
	st.set_corner_radius_all(3)
	st.set_content_margin_all(6)
	b.add_theme_stylebox_override("normal", st)
	var hv := st.duplicate() as StyleBoxFlat
	hv.bg_color = Color(0.26, 0.22, 0.17, 0.95)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	return b


func toggle() -> void:
	visible = not visible
	_dirty = true
	if visible:
		_doll_yaw = 0.0                # (opened again, it faces you)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if KeyBinds.action(event, "bags"):
		toggle()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("menu"):
		visible = false
		get_viewport().set_input_as_handled()


func _process(_dt: float) -> void:
	if player == null:
		return
	if not player.inventory_changed.is_connected(_mark):
		player.inventory_changed.connect(_mark)
		player.leveled_up.connect(func(_l): _mark())
	if not visible:
		return
	_doll_process()
	var shop_open := player.near_merchant()
	if shop_open != _shop_box.visible:
		_shop_box.visible = shop_open
		_dirty = true
	if shop_open and _shop_for < 0.0:
		_restock()
	if not shop_open:
		_shop_for = -1.0
	var gamble_open := player.near_gambler()
	if gamble_open != _gamble_box.visible:
		_gamble_box.visible = gamble_open
		_dirty = true
	if gamble_open and not _gamble_open:
		_regamble()                  # a new choice every visit
	_gamble_open = gamble_open
	var wiz_open := player.near_wizard()
	if wiz_open != _wiz_box.visible:
		_wiz_box.visible = wiz_open
		_dirty = true
	var tan_open := player.near_tanner()
	if tan_open != _tan_box.visible:
		_tan_box.visible = tan_open
		_tan_pick = {}
		_dirty = true
	var mail_open := player.near_mailbox()
	if mail_open != _mail_box.visible:
		_mail_box.visible = mail_open
		if mail_open:
			_mail_others = Mail.others(Game.slot)
			var was := String(_mail_to.get("id", ""))
			_mail_to = {}
			for o: Dictionary in _mail_others:
				if o.id == was or _mail_others.size() == 1:
					_mail_to = o
		_dirty = true
	var trade := player.near_crafter()
	if (trade != "") != _cr_box.visible or trade != _cr_trade:
		_cr_box.visible = trade != ""
		_cr_trade = trade
		_cr_pick = {}
		_dirty = true
	if _dirty:
		_dirty = false
		_rebuild()
	_tip_process()


## Shows the tooltip of the button under the mouse (its tooltip_text kept in the "tip" meta;
## the engine's own is turned off), beside the mouse and inside the screen.
func _tip_process() -> void:
	if _tip == null:
		_tip = PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.07, 0.06, 0.05, 0.96)
		st.border_color = Color(0.7, 0.55, 0.3)
		st.set_border_width_all(1)
		st.set_corner_radius_all(4)
		st.set_content_margin_all(10)
		_tip.add_theme_stylebox_override("panel", st)
		_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip_text = RichTextLabel.new()          # (coloured as the other tooltips: Tip.format)
		_tip_text.bbcode_enabled = true
		_tip_text.fit_content = true
		_tip_text.scroll_active = false
		_tip_text.custom_minimum_size = Vector2(Tip.WIDTH, 0)
		_tip_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip_text.add_theme_font_size_override("normal_font_size", 15)
		_tip_text.add_theme_font_size_override("bold_font_size", 17)
		_tip_text.add_theme_color_override("default_color", Color(0.92, 0.9, 0.84))
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip.add_child(col)
		_pv = SubViewportContainer.new()
		_pv.custom_minimum_size = Vector2(Tip.WIDTH, 330)
		_pv.stretch = true
		_pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pv.visible = false
		col.add_child(_pv)
		col.add_child(_tip_text)
		add_child(_tip)
	var mouse := _panel.get_global_mouse_position()
	var text := ""
	var title := Color(0, 0, 0, 0)
	var piece: Dictionary = {}
	var nth := _pv_test
	var test := OS.get_cmdline_user_args().has("--tip-test")      # test: the main hand's tooltip shown
	for b: Button in _panel.find_children("*", "Button", true, false):
		if b.tooltip_text != "":
			b.set_meta("tip", b.tooltip_text)
			b.tooltip_text = ""
		if text == "" and b.is_visible_in_tree() and b.has_meta("tip") and (b.get_global_rect().has_point(mouse) or (test and _slots.get("main") == b)):
			text = String(b.get_meta("tip"))
			title = b.get_meta("tip_color", Color(0, 0, 0, 0))
			piece = b.get_meta("preview", {})
		if _pv_test >= 0 and b.has_meta("preview") and b.is_visible_in_tree():
			if nth == 0:
				text = String(b.get_meta("tip"))
				piece = b.get_meta("preview")
				mouse = b.get_global_rect().get_center()
			nth -= 1
	_tip.visible = text != ""
	if text == "":
		_pv.visible = false
		return
	if _pv.visible == piece.is_empty():
		_pv.visible = not piece.is_empty()
		_tip.reset_size()
	if not piece.is_empty():
		_preview(piece)
	var bb := Tip.format(text, title)
	if _tip_text.text != bb:
		_tip_text.text = bb
		_tip.reset_size()
	var vs := _panel.get_viewport_rect().size
	var at := mouse + Tip.GAP              # (the same place as the other tooltips: clear of the cursor)
	if at.x + _tip.size.x > vs.x - 8:
		at.x = mouse.x - _tip.size.x - 12
	if not piece.is_empty():               # (left of the choices, so that the others stay in sight)
		at.x = maxf(8.0, (_cr_box if _cr_box.visible else _tan_box).global_position.x - _tip.size.x - 14.0)
	if at.y + _tip.size.y > vs.y - 8:
		at.y = vs.y - 8 - _tip.size.y
	at.y = maxf(at.y, 4.0)
	_tip.position = at


var _pv_test := -1          ## test (--preview-test N): as if the mouse were on the Nth button with a preview


## The tooltip's figure in all the hero wears, but for `piece` in its slot.
func _preview(piece: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	if _pv_hero == null:
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		_pv.add_child(vp)
		_pv_cam = Camera3D.new()
		_pv_cam.fov = 30.0
		_pv_cam.environment = _doll_light()
		vp.add_child(_pv_cam)
		_pv_hero = Humanoid.new()
		vp.add_child(_pv_hero)
		var look := Player.look_of(player.cls)
		for k: String in ["weapon", "offhand", "shield", "bow", "weapon_rot"]:
			look.erase(k)                    # (empty hands: nothing before the piece)
		_pv_hero.build(look)
		_pv_hero.anim.set_move("idle")
	if not is_same(piece, _pv_of):
		_pv_of = piece
		_pv_yaw = 0.5                       # (each from the front, a little to one side)
		var slot := String(piece.slot)
		var worn := Items.shown(player.equipped).duplicate()
		worn[slot] = piece
		_pv_hero.set_dress(Player.mh_dress(player.cls, worn))
		var at: Array = PV_AT.get(slot, [1.0, 3.9])
		if _pv_test >= 0:
			print("PREVIEW %s %.1f ms" % [slot, (Time.get_ticks_usec() - t0) / 1000.0])      # test
		_pv_cam.look_at_from_position(Vector3(0, float(at[0]) + 0.08, -float(at[1])), Vector3(0, at[0], 0))
	_pv_yaw += minf(get_process_delta_time(), 0.05) * PV_TURN
	_pv_hero.rotation.y = _pv_yaw


func _mark() -> void:
	_dirty = true


## The gambler's choice: one base item of each kind of slot at the hero's level (the off hand
## only for those who carry one), in random order.
func _regamble() -> void:
	_gamble.clear()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for slot: String in Items.GAMBLE_SLOTS:
		if not Items.class_has_slot(player.cls, slot):
			continue
		_gamble.append(Items.gamble_base(slot, player.stats.level, player.cls, rng))
	_gamble.shuffle()
	_dirty = true


## The merchant's stock: potions and a few common items (nothing better: that is found or earned) for the hero's class and level.
func _restock() -> void:
	_shop_for = player.merchant_until
	_shop.clear()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_shop.append(Items.POTION.duplicate(true))
	var lvl := player.stats.level
	for slot in ["main", "ranged", "chest", "legs", "head", "off", "feet"]:
		if not Items.class_has_slot(player.cls, slot):
			continue
		_shop.append(Items.make(slot, lvl, "common", player.cls, rng, true))
	_dirty = true


func _rebuild() -> void:
	for slot: String in _slots:
		# Each slot: the item's name in its rarity's colour, the slot's name when empty.
		var it: Dictionary = player.equipped.get(slot, {})
		var b: Button = _slots[slot]
		var fresh := _item_button(it, 70, "")
		for k in ["font_color", "font_hover_color"]:
			if fresh.has_theme_color_override(k):
				b.add_theme_color_override(k, fresh.get_theme_color(k))
			else:
				b.remove_theme_color_override(k)
		for k in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(k, fresh.get_theme_stylebox(k))
		fresh.free()
		b.text = String(it.name) if not it.is_empty() else Items.SLOT_NAMES[slot]
		b.tooltip_text = Items.describe(it, player.cls, player.stats.level) if not it.is_empty() else "%s: nothing" % Items.SLOT_NAMES[slot]
		b.set_meta("tip_color", Items.color(it) if not it.is_empty() else Color(0, 0, 0, 0))
		if it.is_empty():
			b.add_theme_color_override("font_color", Color(0.45, 0.43, 0.4))
	_name.text = "%s, %s level %d" % [player.hero_name, Player.CLASSES[player.cls].name, player.stats.level]
	var s := player.stats
	var first := "Health %d" % s.max_hp + ("   Mana %d" % roundi(s.max_mana) if s.uses_mana else "")
	var off := Items.weapon_damage(player.equipped.get("off", {}))
	var weapon := "Weapon damage %d (x%.2f)" % [roundi(maxf(s.weapon_damage, 0.0)), s.weapon_mult]
	if off > 0:
		weapon += "   off hand %d (x%.2f)" % [off, Rules.weapon_mult(off)]
	var ranged := Items.weapon_damage(player.equipped.get("ranged", {}))
	if ranged > 0:
		weapon += "   ranged %d (x%.2f)" % [ranged, Rules.weapon_mult(ranged)]
	# What the gear's Defense and Resistance are worth: how much less a same-level foe's hits do
	# than on the hero without it (Rules.damage_cut; the armour's kind is in the numbers).
	var phys := Rules.damage_cut(s.level, s.defense - float(s.gear.get("defense", 0)), s.defense)
	var spell := Rules.damage_cut(s.level, s.resistance - float(s.gear.get("resistance", 0)), s.resistance)
	_stats.text = "%s\n%s\nAttack %d   Defense %d\nMagic %d   Resistance %d\nGear cuts damage taken: physical %.0f%%, spells %.0f%%\nCrit %.0f%%" % [first,
		weapon, roundi(s.attack), roundi(s.defense), roundi(s.magic), roundi(s.resistance), phys * 100.0, spell * 100.0, s.crit_chance * 100.0]

	for c in _bag_grid.get_children():
		c.queue_free()
	for i in Items.BAG_SIZE:
		var it: Dictionary = player.bag[i] if i < player.bag.size() else {}
		var text := ""
		if not it.is_empty():
			text = it.name if it.slot != "potion" else "%s x%d" % [it.name, int(it.count)]
		var b := _item_button(it, 130, text)
		if not it.is_empty() and _comparable(it):
			var cur := _instead(it)
			b.tooltip_text += "\n\nInstead of %s: %s" % [cur.name if not cur.is_empty() else "nothing", Items.compare(it, cur)]
			b.tooltip_text += _cut_change(it)
		if not it.is_empty() and player.near_mailbox() and not _mail_to.is_empty() and not it.slot in ["potion", "quest"]:
			var why := Items.problem(it, _mail_to["class"], int(_mail_to.level))
			b.tooltip_text += "\n\n%s: %s" % [_mail_to.name, why if why != "" else "can use it"]
		if not it.is_empty():
			b.pressed.connect(player.equip.bind(i))
			b.gui_input.connect(func(ev: InputEvent):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
					# At the mailbox: send; at a vendor (any of them): sell; anywhere else: throw away
					# (asked once first).
					if player.near_mailbox():
						player.send_mail(i, _mail_to)
					elif player.near_vendor():
						player.sell(i)
					else:
						player.discard(i))
			if player.discard_pending(i):
				b.add_theme_color_override("font_color", Color(1.0, 0.4, 0.3))
				b.text = "Throw away?  " + b.text
		_bag_grid.add_child(b)
	_money.text = "Money: %s    Potions (G): %d" % [Items.money_text(player.money), player.potion_count()]

	_shop_title.text = "%s <Merchant>" % player.merchant_name if player.merchant_name != "" else "Merchant"
	for c in _wiz_list.get_children():
		c.queue_free()
	_wiz_title.text = "%s <Wizard>" % player.wizard_name if player.wizard_name != "" else "Wizard"
	var enchanted := []
	if String(player.equipped.get("main", {}).get("enchant", "")) != "":
		enchanted.append([-1, player.equipped.main])
	if String(player.equipped.get("ranged", {}).get("enchant", "")) != "":
		enchanted.append([-2, player.equipped.ranged])
	for i in player.bag.size():
		if String(player.bag[i].get("enchant", "")) != "":
			enchanted.append([i, player.bag[i]])
	for pair in enchanted:
		var wit: Dictionary = pair[1]
		var en: Dictionary = Items.ENCHANTS[wit.enchant]
		var cost := Items.extract_cost(wit)
		var b := _item_button(wit, 260, "%s\n→ %s — %s" % [wit.name, en.orb, Items.money_text(cost)])
		b.custom_minimum_size.y = 50
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if player.money < cost:
			b.add_theme_color_override("font_color", Color(0.6, 0.5, 0.45))
		var idx: int = pair[0]
		b.pressed.connect(func(): player.extract_enchant(idx))
		_wiz_list.add_child(b)
	if enchanted.is_empty():
		var none := _text(14)
		none.text = "Nothing enchanted to extract."
		_wiz_list.add_child(none)

	_tanner_rebuild()
	_crafter_rebuild()
	_mail_rebuild()

	_gamble_title.text = "%s <Gambler>" % player.gambler_name if player.gambler_name != "" else "Gambler"
	for c in _gamble_list.get_children():
		c.queue_free()
	for base in _gamble:
		var price := Items.gamble_price(base)
		var hand := "  (%s)" % Items.slot_name(base).to_lower() if base.slot in ["main", "off"] else ""     # (main hand, off hand, two-handed)
		var b := _item_button(base, 260, "%s%s — %s" % [base.name, hand, Items.money_text(price)])
		b.custom_minimum_size.y = 34
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if player.money < price:
			b.add_theme_color_override("font_color", Color(0.6, 0.5, 0.45))
		b.pressed.connect(func():
			if player.gamble(base):
				_dirty = true)                 # (it stays on offer: gamble on it again)
		_gamble_list.add_child(b)

	for c in _shop_list.get_children():
		c.queue_free()
	for it in _shop:
		var label := "%s%s — %s" % [it.name, "  (two-handed)" if Items.slot_name(it) == "Two-handed" else "", Items.money_text(Items.buy_price(it, player.stats.level))]
		var sold_out := false
		if it.slot == "potion":
			var ps: Array = player.merchant_potions()
			sold_out = int(ps[0]) <= 0
			label += "  (%d left)" % int(ps[0]) if not sold_out else "  (sold out, more in %d min)" % ceili(float(ps[1]) / 60.0)
		var b := _item_button(it, 260, label)
		if _comparable(it):
			var cur := _instead(it)
			b.tooltip_text += "\n\nInstead of %s: %s" % [cur.name if not cur.is_empty() else "nothing", Items.compare(it, cur)]
		if sold_out:
			b.add_theme_color_override("font_color", Color(0.5, 0.47, 0.44))
		b.custom_minimum_size.y = 34
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func():
			if player.buy(it) and it.slot != "potion":
				_shop.erase(it)
				_dirty = true)
		_shop_list.add_child(b)


## What `it` would take the place of: the piece in its slot; for a two-handed weapon what is in
## both hands, as one item ({name, stats}).
func _instead(it: Dictionary) -> Dictionary:
	var cur: Dictionary = player.equipped.get(it.slot, {})
	var off: Dictionary = player.equipped.get("off", {})
	if off.is_empty() or Items.slot_name(it) != "Two-handed":
		return cur
	return {"name": "%s and %s" % [cur.name, off.name] if not cur.is_empty() else String(off.name),
		"stats": Items.totals({"main": cur, "off": off})}


## Worn instead of what is in its slot: how the damage the gear cuts (the character sheet's
## line) changes, when its Defense or Resistance differs ("" otherwise).
func _cut_change(it: Dictionary) -> String:
	var s := player.stats
	var eq: Dictionary = player.equipped.duplicate()
	eq[it.slot] = it
	if Items.slot_name(it) == "Two-handed":
		eq.erase("off")
	var g := Items.totals(eq)
	var out := []
	for k in [["defense", "physical"], ["resistance", "spells"]]:
		var now := float(s.gear.get(k[0], 0))
		var then := float(g.get(k[0], 0))
		if absf(now - then) < 0.5:
			continue
		var total: float = s.get(k[0])
		var bare := total - now
		out.append("%s %.0f%% → %.0f%%" % [k[1], Rules.damage_cut(s.level, bare, total) * 100.0, Rules.damage_cut(s.level, bare, bare + then) * 100.0])
	return "" if out.is_empty() else "\nDamage cut: " + ", ".join(out)


## Whether a tooltip shows `it`'s stat changes against what's worn: not for potions and orbs,
## nor for what the character can't wear (class, armour, level), nor an off-hand item while a
## two-handed weapon is held (it couldn't go on without taking that off).
func _comparable(it: Dictionary) -> bool:
	if it.is_empty() or it.slot == "potion" or it.slot == "orb" or it.slot == "quest":
		return false
	if not Items.class_has_slot(player.cls, it.slot) or Items.problem(it, player.cls, player.stats.level) != "":
		return false
	var main: Dictionary = player.equipped.get("main", {})
	return not (it.slot == "off" and not main.is_empty() and Items.two_handed(String(main.kind)))
