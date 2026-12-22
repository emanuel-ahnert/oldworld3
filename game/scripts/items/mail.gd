class_name Mail
extends RefCounted
## Items sent between the player's characters (design/items.md, 6): every town's mailbox (Mailbox)
## leads to the same post. Each character has SLOTS places for incoming mail, kept beside the saves
## in one file: {version, zone_size, boxes: {class: [{item, from, class}, ...]}}, oldest first.

const SLOTS := 5
const PATH := "user://save/mail.json"

static var _boxes: Dictionary = {}
static var _read := false


## The mail waiting for `cls`'s character: [{item, from (its sender's name), class}].
static func waiting(cls: String) -> Array:
	_load()
	return _boxes.get(cls, [])


static func full(cls: String) -> bool:
	return waiting(cls).size() >= SLOTS


## The characters `cls` can write to: every other saved one, [{class, name, level}].
static func others(cls: String) -> Array:
	var out := []
	for s: Dictionary in Game.saves():
		if s["class"] != cls:
			out.append({"class": s["class"], "name": String(s.data.get("name", s["class"])), "level": int(s.data.get("level", 1))})
	return out


## Whether an item can be sent: all but quest items.
static func sendable(item: Dictionary) -> bool:
	return not item.is_empty() and String(item.slot) != "quest"


## Puts the item in `to`'s mailbox; false when it is full or the file can't be written.
static func send(item: Dictionary, to: String, from_name: String, from_cls: String) -> bool:
	if full(to) or not sendable(item):
		return false
	if not _boxes.has(to):
		_boxes[to] = []
	_boxes[to].append({"item": item, "from": from_name, "class": from_cls})
	if not _write():
		_boxes[to].pop_back()
		return false
	return true


## Takes letter i out of `cls`'s mailbox.
static func take(cls: String, i: int) -> bool:
	var box := waiting(cls)
	if i < 0 or i >= box.size():
		return false
	var letter: Dictionary = box[i]
	box.remove_at(i)
	if not _write():
		box.insert(i, letter)
		return false
	return true


static func _load() -> void:
	if _read:
		return
	_read = true
	_boxes = {}
	if not FileAccess.file_exists(PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if d is Dictionary and d.get("boxes", null) is Dictionary:
		for cls: String in d.boxes:
			# (its items brought up to date like a save's bags: Game._rescale)
			var letters: Array = (d.boxes[cls] as Array).filter(func(l): return l is Dictionary and l.get("item", null) is Dictionary)
			Game._rescale({"version": d.get("version", 1), "bag": letters.map(func(l): return l.item)})
			_boxes[cls] = letters


## A temp file renamed over the old one, as the saves are written. A test's hero never writes
## into the player's own post.
static func _write() -> bool:
	if Game.test_run and ProjectSettings.get_setting("application/config/name") != "Oldworld3 test":
		return true
	DirAccess.make_dir_recursive_absolute(Game.SAVE_DIR)
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"version": Game.SAVE_VERSION, "boxes": _boxes}, "  "))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH + ".tmp"), ProjectSettings.globalize_path(PATH)) == OK
