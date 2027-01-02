class_name Game
extends RefCounted
## Game state between scenes and the autosave (design/game-design.md, section 8;
## design/tech-stack.md, section 6): a save per hero, as many as one likes, in user://save/<id>.json,
## written when something changed. A hero's id is his class ("priest", the first one), then "priest-2",
## "priest-3"...

const SAVE_DIR := "user://save"
const OLD_SAVE := "user://save/hero.json"     ## the one save of 0.20 and before: moved to its class's

const DEFAULT_SEED := 42
static var seed := DEFAULT_SEED
static var test_run := false     ## started by a test's arguments (title.gd)
static var start_type := "grassland"      ## the zone type a new game starts in (title screen)
static var home := Vector2i.ZERO          ## the start zone (difficulty 1)
static var cls := "warrior"              ## the hero's class for a new game
static var loaded: Dictionary = {}      ## save data to apply when the world starts ({} = new game)
static var slot := ""                    ## the id of the hero played ("": his class's first: test runs)
static var hero_name := ""               ## the new hero's name (title screen); a save brings its own


## Quits the game cleanly (also on closing the window: title.gd and main.gd turn off
## auto_accept_quit and come here). Music still playing at exit leaks its playback objects and
## a tooltip still open leaves its popup's connections behind (engine errors on stdout): the
## players are stopped and the audio server gets two frames to let go of them, the root
## viewport is told the mouse left (closing tooltips).
static func quit(tree: SceneTree) -> void:
	if World.player and is_instance_valid(World.player):
		World.player._keep_zoom(true)            # (a zoom changed in the last second)
	tree.root.notification(Viewport.NOTIFICATION_VP_MOUSE_EXIT)
	for p: AudioStreamPlayer in tree.root.find_children("*", "AudioStreamPlayer", true, false):
		p.stop()
		p.stream = null
	await tree.process_frame
	await tree.process_frame
	# A neighbour zone still being built on the worker: quitting waited for it (7-15 s, and on
	# the desktop the window hung for minutes: closed, it never went). Its build can't be
	# stopped half-way, so after a second more the process just ends (the save is written, and
	# nothing of a half-built zone is ever kept).
	var t0 := Time.get_ticks_msec()
	while World.zones and is_instance_valid(World.zones) and World.zones.building():
		if Time.get_ticks_msec() - t0 > 1000:
			OS.kill(OS.get_process_id())
			return
		await tree.process_frame
	tree.quit()


static func save_path(id: String) -> String:
	return "%s/%s.json" % [SAVE_DIR, id]


## The class a hero's id belongs to; "" when it is none (another file among the saves).
static func class_of(id: String) -> String:
	var c := id.get_slice("-", 0)
	if not Player.CLASSES.has(c) or (id != c and not (id.trim_prefix(c + "-").is_valid_int() and int(id.trim_prefix(c + "-")) > 1)):
		return ""
	return c


## An id for a new hero of the class: one with neither a save nor letters waiting.
static func new_id(of_class: String) -> String:
	var id := of_class
	var n := 1
	while FileAccess.file_exists(save_path(id)) or not Mail.waiting(id).is_empty():
		n += 1
		id = "%s-%d" % [of_class, n]
	return id


## The save from before saves per class: moved to its class's file (if that has none yet).
static func _migrate() -> void:
	if not FileAccess.file_exists(OLD_SAVE):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(OLD_SAVE))
	var cls := String(d.get("class", "warrior")) if d is Dictionary else ""
	if cls != "" and not FileAccess.file_exists(save_path(cls)):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(OLD_SAVE), ProjectSettings.globalize_path(save_path(cls)))


## A save of this hero (or, "", of any).
static func has_save(id := "") -> bool:
	_migrate()
	if id != "":
		return FileAccess.file_exists(save_path(id))
	return not saves().is_empty()


static func read_save(id: String) -> Dictionary:
	if not has_save(id):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(save_path(id)))
	return _reslot(_reworld(_rescale(_rezone(d)))) if d is Dictionary else {}


## A save made with another zone size (before 0.34 zones were 1024 m, Terrain.SIZE now): its
## places moved into the same zones, at the same spot relative to the zone's middle (the inns
## stand there).
static func _rezone(d: Dictionary) -> Dictionary:
	var was := float(d.get("zone_size", 1024.0))
	if is_equal_approx(was, Terrain.SIZE):
		return d
	for k in ["pos", "checkpoint"]:
		var p: Array = d.get(k, [])
		if p.size() == 3:
			var cx := roundf(float(p[0]) / was)
			var cz := roundf(float(p[2]) / was)
			d[k] = [float(p[0]) - cx * was + cx * Terrain.SIZE, p[1], float(p[2]) - cz * was + cz * Terrain.SIZE]
	d["zone_size"] = Terrain.SIZE
	return d


## Saves of version 1 (up to 0.39): melee weapons had twice the Damage (Rules.MELEE_DAMAGE); up to
## version 3 a staff left the other hand free for an orb (Items.grow_staff).
const SAVE_VERSION := 5


## Bows moved from the main hand to the ranged slot (before 0.53): worn ones into it, those in
## the bags marked for it. A hunter left with an empty main hand gets the starting hatchet.
static func _reslot(d: Dictionary) -> Dictionary:
	var eq = d.get("equipped", null)
	if eq is Dictionary:
		var main = eq.get("main", null)
		if main is Dictionary and String(main.get("kind", "")) in Items.RANGED:
			eq.erase("main")
			main["slot"] = "ranged"
			if not eq.has("ranged"):
				eq["ranged"] = main
			elif d.get("bag", null) is Array:
				(d.bag as Array).append(main)
			if String(d.get("class", "")) == "hunter":
				eq["main"] = Items.starter_kit("hunter").get("main", {})
	var bag = d.get("bag", null)
	if bag is Array:
		for it in bag:
			if it is Dictionary and String(it.get("slot", "")) == "main" and String(it.get("kind", "")) in Items.RANGED:
				it["slot"] = "ranged"
	return d


## An older save's items brought up to date: version 1's melee weapons (all but bows, off-hand
## daggers too) with their Damage halved; before version 3 the ranged weapons' (bows) too.
static func _rescale(d: Dictionary) -> Dictionary:
	var ver := int(d.get("version", 1))
	if ver >= 4:
		return d
	var walk := func(v: Variant, me: Callable) -> void:
		if v is Dictionary:
			var kind := String(v.get("kind", ""))
			var st = v.get("stats", null)
			var weapon: bool = Items.WEAPONS.has(kind) or kind in Items.OFF_WEAPONS
			if st is Dictionary and st.has("damage") and weapon:
				if kind in Items.RANGED:
					if ver < 3:
						st["damage"] = maxi(1, roundi(float(st.damage) * Rules.RANGED_DAMAGE))
				elif ver < 2:
					st["damage"] = maxi(1, roundi(float(st.damage) * Rules.MELEE_DAMAGE))
			else:
				for k in v:
					me.call(v[k], me)
		elif v is Array:
			for x in v:
				me.call(x, me)
	for k in ["bag", "equipped"]:
		walk.call(d.get(k, null), walk)
		var held = d.get(k, null)
		for it in (held.values() if held is Dictionary else (held if held is Array else [])):
			if it is Dictionary and String(it.get("kind", "")) == "staff":
				Items.grow_staff(it)
	d["version"] = 4
	return d


## Saves before version 5 (0.69 and older) are from a world laid out otherwise: five levels to a
## zone, one town in the middle of each, no stories. The hero stays as he is, with all he has; the
## world starts anew for him, in a zone for his level: of the land he was in if there is one among
## those (ZoneTypes.difficulty_for), else any. Main puts him before its inn ("cell").
## What he had on him for quests of that world goes with them, paid for.
static func _reworld(d: Dictionary) -> Dictionary:
	if int(d.get("version", 1)) >= 5:
		return d
	d["version"] = 5
	var ws := int(d.get("seed", DEFAULT_SEED))
	var hm: Array = d.get("home", [0, 0])
	var was: Array = d.get("pos", [0, 0, 0])
	var keep := ZoneTypes.home
	ZoneTypes.home = Vector2i(int(hm[0]), int(hm[1])) if hm.size() == 2 else Vector2i.ZERO
	var at := Vector2i(roundi(float(was[0]) / Terrain.SIZE), roundi(float(was[2]) / Terrain.SIZE)) if was.size() == 3 else ZoneTypes.home
	var land := ZoneTypes.type_at(at, ws)
	var want := ZoneTypes.difficulty_for(int(d.get("level", 1)))
	var best := ZoneTypes.home
	var low := INF
	for dx in range(-want + 1, want):
		for dy: int in [want - 1 - absi(dx), absi(dx) - want + 1]:
			var c := ZoneTypes.home + Vector2i(dx, dy)
			var t := ZoneTypes.type_at(c, ws)
			if t == "ocean":
				continue
			var cost := Vector2(c - at).length() + (0.0 if t == land else 100.0)
			if cost < low:
				low = cost
				best = c
	ZoneTypes.home = keep
	d["cell"] = [best.x, best.y]
	for k in ["pos", "yaw", "checkpoint", "visited", "chests"]:
		d.erase(k)
	var old: Dictionary = d.get("quests", {})
	var stay := ["cursed_idol", "scarab_amulet"]
	var open: Array = (old.get("active", []) as Array).filter(func(q): return q.has("book") or q.has("lamp") or String(q.get("find", "")) in ["idol", "wrappings"])
	d["quests"] = {"active": open, "books": old.get("books", {})}
	var left := []
	for it: Dictionary in d.get("bag", []):
		if String(it.get("slot", "")) == "quest" and String(it.get("kind", "")) not in stay + ["golden_lamp", "book"]:
			d["money"] = int(d.get("money", 0)) + int(it.get("ilvl", 1)) * 80
			continue
		left.append(it)
	d["bag"] = left
	return d


## Every hero's save, the most recently played first: [{id, class, data, time}].
static func saves() -> Array:
	_migrate()
	var out: Array = []
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		return out
	for file in DirAccess.get_files_at(SAVE_DIR):
		var id := file.get_basename()
		var of_class := class_of(id) if file.get_extension() == "json" else ""
		if of_class != "":
			var path := save_path(id)
			var d = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary:
				out.append({"id": id, "class": of_class, "data": _reslot(_reworld(_rescale(_rezone(d)))), "time": FileAccess.get_modified_time(path)})
	out.sort_custom(func(x, y): return int(x.time) > int(y.time))
	return out


## Writes the hero's state into his save; a temp file renamed over the old one, so a
## crash can't corrupt it.
static func write_save(p: Player) -> void:
	if p == null:
		return
	if test_run and ProjectSettings.get_setting("application/config/name") != "Oldworld3 test":
		return                     # (a test's hero in the player's own saves: never over theirs)
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var d := {
		"version": SAVE_VERSION, "zone_size": Terrain.SIZE, "seed": seed, "class": p.cls, "name": p.hero_name, "help_hidden": p.help_hidden, "home": [home.x, home.y],
		"level": p.stats.level, "xp": p.xp, "money": p.money,
		"bag": p.bag, "equipped": p.equipped, "kit": p.kit_given, "tips": p.tips_shown.keys(), "quests": p.quests.to_save(), "visited": p.visited.keys(), "chests": p.opened_chests.keys(), "played": p.played, "potion_stock": p.potion_stock,
		"time": DayNight.instance.time if DayNight.instance else 0.3,
		"hp": p.stats.hp, "loadout": p.loadout, "known": p.ability_ids(), "passives": p.passive_loadout, "known_passives": p.passives().map(func(ps): return ps[1]),
		"totems": p.totem_loadout, "known_totems": p.totems().map(func(tt): return tt[1]),
		"weapon_enchant": p.weapon_enchant,                # (the shaman's)
		"soiled": p.soiled,                                # (by a bird)
		"aura": p.aura,                                    # (the paladin's)
		"shadowform": p.stats.has_buff("shadowform"),     # (a priest saved in Shadow Form comes back in it)
		"pos": [p.global_position.x, p.global_position.y, p.global_position.z] if World.dungeon == null else [World.dungeon.outside.x, World.dungeon.outside.y, World.dungeon.outside.z],
		"yaw": p.rotation.y if World.dungeon == null else World.dungeon.outside_yaw,
		"checkpoint": [p.checkpoint.x, p.checkpoint.y, p.checkpoint.z],
		"pet": {"kind": p.pet_kind, "state": p.pet_state, "hp": p.pet_hp},     # (the hunter's beast)
	}
	var path := save_path(slot if slot != "" else p.cls)
	_keep_old(path)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d, "  "))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))


## A save of an older world (before version 5) is kept beside the others (save/old/) before it is
## written over in the new one.
static func _keep_old(path: String) -> void:
	var to := "%s/old/%s" % [SAVE_DIR, path.get_file()]
	if not FileAccess.file_exists(path) or FileAccess.file_exists(to):
		return
	var was = JSON.parse_string(FileAccess.get_file_as_string(path))
	if was is Dictionary and int(was.get("version", 1)) < 5:
		DirAccess.make_dir_recursive_absolute(SAVE_DIR + "/old")
		DirAccess.copy_absolute(path, to)


## A hero gone for good, with the mail waiting for him.
static func delete_save(id: String) -> void:
	if has_save(id):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path(id)))
		Mail.drop_box(id)


## Small text over the game (the HUD's lines, hints): a thin black outline and a drop shadow.
## A thick outline (5-6 px at 13-17 px text) filled the gap under the dot of an "i" and it read
## as an "l"; the shadow keeps the contrast a thick outline gave.
static func text_outline(c: Control, size: int) -> void:
	var w := clampi(size / 7, 2, 4)
	c.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	c.add_theme_constant_override("outline_size", w)
	c.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	c.add_theme_constant_override("shadow_offset_x", 1)
	c.add_theme_constant_override("shadow_offset_y", 2)
	c.add_theme_constant_override("shadow_outline_size", w)


## The mouse cursor: a leather gauntlet, its fingertip on the hotspot (tools/icons/make_cursor.py).
## Set from code by the title and the game, and taken off when they go (set in the project
## settings, the engine leaked its texture at every exit).
const CURSOR := "res://assets/ui/cursor.png"
const CURSOR_HOT := Vector2(1, 1)


static func use_cursor(on: bool) -> void:
	if on and ResourceLoader.exists(CURSOR):
		Input.set_custom_mouse_cursor(load(CURSOR), Input.CURSOR_ARROW, CURSOR_HOT)
	else:
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
