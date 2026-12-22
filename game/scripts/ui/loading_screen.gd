class_name LoadingScreen
extends CanvasLayer
## Full-screen loading picture: the title screen's painting of the zone type and the hero's class
## (the zone's screenshot where there is none), with "Loading..." on it. Shown while a zone is
## built: at the start of the game (main.gd) and when the hero is sent to one that isn't loaded
## (cover / uncover: the wizard's teleport, the way home, waking after a death).


static func make(type: String, cls: String) -> LoadingScreen:
	var layer := LoadingScreen.new()
	layer.layer = 100
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.06)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var path := "res://assets/ui/title/%s_%s.jpg" % [type, cls]
	if not ResourceLoader.exists(path):
		path = "res://assets/ui/title_%s.jpg" % type
	if not ResourceLoader.exists(path):
		path = "res://assets/ui/title_bg.jpg"
	var pic := TextureRect.new()
	pic.texture = load(path)
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	layer.add_child(pic)
	var text := Label.new()
	text.text = "Loading..."
	text.add_theme_font_size_override("font_size", 40)
	text.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	text.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02))
	text.add_theme_constant_override("outline_size", 10)
	text.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	text.offset_top = -110
	text.offset_bottom = -60
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	layer.add_child(text)
	return layer


## Before the hero is put at `to`: builds that zone, behind its loading picture. Null (and no
## wait) when it is loaded already.
static func cover(to: Vector3, cls: String) -> LoadingScreen:
	var zm := World.zones
	if zm == null or zm.zones.has(zm.cell_of(to)):
		return null
	var cell: Vector2i = zm.cell_of(to)
	var s := make(ZoneTypes.type_at(cell, zm.world_seed), cls)
	zm.get_tree().root.add_child(s)
	# (two frames: the picture is on the screen before the building holds everything up)
	await zm.get_tree().process_frame
	await zm.get_tree().process_frame
	zm.ensure(cell)
	return s


## The hero is there: a few frames for the new land to be drawn, then the picture fades.
static func uncover(s: LoadingScreen) -> void:
	if s == null:
		return
	var tree := s.get_tree()
	for i in 6:
		await tree.process_frame
	var tw := s.create_tween().set_parallel()
	for c in s.get_children():
		tw.tween_property(c, "modulate:a", 0.0, 0.35)
	await tw.finished
	s.queue_free()
