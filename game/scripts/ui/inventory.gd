class_name Inventory
extends CanvasLayer
## The bags window (B or I): a paper doll on the left (the hero, live, the equipped items in
## slots round it; click one to take it off), the hero's numbers,
## the bag (click: equip or drink, right-click at a merchant: sell, elsewhere: throw away, asked
## once) and, close to an inn, the
## merchant's goods (click to buy). Doesn't pause the game.

var player: Player
var _panel: PanelContainer
var _slots := {}                ## slot -> its Button on the paper doll
var _doll_vp: SubViewport
var _name: Label                ## the hero's name over the doll
var _doll_cam: Camera3D
var _doll_light: DirectionalLight3D
var _layer_at := 0.0
## The hero on the paper doll: a second camera that sees only this render layer (the hero's
## meshes get it too), lit by its own ambient light so it reads at night.
const DOLL_LAYER := 20
const DOLL_LEFT := ["head", "neck", "chest"]
const DOLL_RIGHT := ["hands", "legs", "feet", "ring"]
const DOLL_BOTTOM := ["main", "off"]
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
var _shop_for := -1.0          ## merchant_until when the stock was made (a new visit restocks)
var _dirty := true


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
	hint.text = "Click: equip / drink / use    Right-click: sell at a merchant, else throw away\nHover for details    B or I closes"
	hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	mid.add_child(hint)

	_shop_box = VBoxContainer.new()
	row.add_child(_shop_box)
	_shop_title = _title("Merchant")
	_shop_box.add_child(_shop_title)
	_shop_list = VBoxContainer.new()
	_shop_box.add_child(_shop_list)

	# The town's wizard, when near him: each enchanted weapon (worn or in the bags) and what it
	# costs to have its enchantment drawn back out into its orb.
	_wiz_box = VBoxContainer.new()
	row.add_child(_wiz_box)
	_wiz_title = _title("Wizard")
	_wiz_box.add_child(_wiz_title)
	var wh := _text(13)
	wh.text = "Draws an enchantment back out\ninto its orb (the weapon stays)."
	wh.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	_wiz_box.add_child(wh)
	_wiz_list = VBoxContainer.new()
	_wiz_box.add_child(_wiz_list)
	_wiz_box.visible = false
	visible = false


func _make_doll() -> Control:
	var doll := HBoxContainer.new()
	doll.add_theme_constant_override("separation", 8)
	var lcol := VBoxContainer.new()
	var rcol := VBoxContainer.new()
	for col in [lcol, rcol]:
		col.alignment = BoxContainer.ALIGNMENT_CENTER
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
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.8, 0.72)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_doll_cam.environment = env
	_doll_vp.add_child(_doll_cam)
	# A key light for the doll (only while the bags are open, only the hero's layer): the doll's
	# camera draws only the hero's layer, and a camera uses only the lights on its layers, so the
	# sun never reached it: lit by the ambient light alone, cloth and leather looked flat.
	_doll_light = DirectionalLight3D.new()
	_doll_light.light_cull_mask = 1 << (DOLL_LAYER - 1)
	_doll_light.layers = 1 << (DOLL_LAYER - 1)       # (a camera only uses the lights on layers it draws: the doll's only its own)
	_doll_light.light_energy = 1.6
	_doll_light.light_color = Color(1.0, 0.95, 0.88)
	_doll_light.shadow_enabled = false
	_doll_light.visible = false
	_doll_light.rotation_degrees = Vector3(-20, 25, 0)      # (from above and the side, for some modelling)
	_doll_cam.add_child(_doll_light)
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


## The paper doll's camera in front of the hero; the hero's meshes (weapons change) on its layer.
func _doll_process() -> void:
	var t := Combatant.now()
	if t >= _layer_at:
		_layer_at = t + 0.5
		for v: VisualInstance3D in player.find_children("*", "VisualInstance3D", true, false):
			v.set_layer_mask_value(DOLL_LAYER, true)
	var at := player.global_transform * Vector3(0, 1.0, -3.9)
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
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("bags"):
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
	if _doll_light:
		_doll_light.visible = visible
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
	var wiz_open := player.near_wizard()
	if wiz_open != _wiz_box.visible:
		_wiz_box.visible = wiz_open
		_dirty = true
	if _dirty:
		_dirty = false
		_rebuild()


func _mark() -> void:
	_dirty = true


## The merchant's stock: potions and a few plain items for the hero's class and level.
func _restock() -> void:
	_shop_for = player.merchant_until
	_shop.clear()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_shop.append(Items.POTION.duplicate(true))
	var lvl := player.stats.level
	for slot in ["main", "chest", "legs", "head", "off", "feet"]:
		if slot == "off" and player.cls in ["hunter"]:
			continue
		_shop.append(Items.make(slot, lvl, "common", player.cls, rng, true))
	if rng.randf() < 0.5:
		_shop.append(Items.make(Items.SLOTS[rng.randi() % Items.SLOTS.size()], lvl, "uncommon", player.cls, rng, true))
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
		if it.is_empty():
			b.add_theme_color_override("font_color", Color(0.45, 0.43, 0.4))
	_name.text = "%s, %s level %d" % [player.hero_name, Player.CLASSES[player.cls].name, player.stats.level]
	var s := player.stats
	var first := "Health %d" % s.max_hp + ("   Mana %d" % roundi(s.max_mana) if s.uses_mana else "")
	var off := Items.weapon_damage(player.equipped.get("off", {}))
	var weapon := "Weapon damage %d (x%.2f)" % [roundi(maxf(s.weapon_damage, 0.0)), s.weapon_mult]
	if off > 0:
		weapon += "   off hand %d (x%.2f)" % [off, Rules.weapon_mult(off)]
	_stats.text = "%s\n%s\nAttack %d   Defense %d\nMagic %d   Resistance %d\nCrit %.0f%%" % [first,
		weapon, roundi(s.attack), roundi(s.defense), roundi(s.magic), roundi(s.resistance), s.crit_chance * 100.0]

	for c in _bag_grid.get_children():
		c.queue_free()
	for i in Items.BAG_SIZE:
		var it: Dictionary = player.bag[i] if i < player.bag.size() else {}
		var text := ""
		if not it.is_empty():
			text = it.name if it.slot != "potion" else "%s x%d" % [it.name, int(it.count)]
		var b := _item_button(it, 130, text)
		if not it.is_empty() and it.slot != "potion" and it.slot != "orb":
			var cur: Dictionary = player.equipped.get(it.slot, {})
			b.tooltip_text += "\n\nInstead of %s: %s" % [cur.name if not cur.is_empty() else "nothing", Items.compare(it, cur)]
		if not it.is_empty():
			b.pressed.connect(player.equip.bind(i))
			b.gui_input.connect(func(ev: InputEvent):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
					# At a merchant: sell; anywhere else: throw away (asked once first).
					if player.near_merchant():
						player.sell(i)
					else:
						player.discard(i))
			if player.discard_pending(i):
				b.add_theme_color_override("font_color", Color(1.0, 0.4, 0.3))
				b.text = "Throw away?  " + b.text
		_bag_grid.add_child(b)
	_money.text = "Money: %s    Potions (G): %d" % [Items.money_text(player.money), player.potion_count()]

	_shop_title.text = "%s the Merchant" % player.merchant_name if player.merchant_name != "" else "Merchant"
	for c in _wiz_list.get_children():
		c.queue_free()
	_wiz_title.text = "%s the Wizard" % player.wizard_name if player.wizard_name != "" else "Wizard"
	var enchanted := []
	if String(player.equipped.get("main", {}).get("enchant", "")) != "":
		enchanted.append([-1, player.equipped.main])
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
		none.text = "Nothing enchanted to draw out."
		_wiz_list.add_child(none)

	for c in _shop_list.get_children():
		c.queue_free()
	for it in _shop:
		var label := "%s — %s" % [it.name, Items.money_text(Items.buy_price(it, player.stats.level))]
		var sold_out := false
		if it.slot == "potion":
			var ps: Array = player.merchant_potions()
			sold_out = int(ps[0]) <= 0
			label += "  (%d left)" % int(ps[0]) if not sold_out else "  (sold out, more in %d min)" % ceili(float(ps[1]) / 60.0)
		var b := _item_button(it, 260, label)
		if sold_out:
			b.add_theme_color_override("font_color", Color(0.5, 0.47, 0.44))
		b.custom_minimum_size.y = 34
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func():
			if player.buy(it) and it.slot != "potion":
				_shop.erase(it)
				_dirty = true)
		_shop_list.add_child(b)
