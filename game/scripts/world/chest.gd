class_name Chest
extends Node3D
## A treasure chest (design/items.md, 3): walk up to it outside of combat and it opens: money,
## often a potion, often an item of the zone's level. Opened chests stay open (saved by key).
## The minimap shows chests within 40 m.

const OPEN_DIST := 2.4

var key := ""                  ## "x,z:i", unique per zone and chest
var level := 1
var opened := false
var _model: Node3D
var _lie: Node3D                ## holds what is seen, laid along the slope (World.lay)
var _laid := false
var terrain: Terrain
var rich := false              ## a dungeon boss's: an item always, rare or better a third of the time
var locked_by: Enemy           ## a dungeon boss's: locked until he is dead
var _lock: MeshInstance3D
var _lock_hint := 0.0


func setup(p_key: String, p_level: int, p_terrain: Terrain) -> void:
	key = p_key
	level = p_level
	terrain = p_terrain


func _ready() -> void:
	_lie = Node3D.new()
	add_child(_lie)
	opened = World.player != null and World.player.opened_chests.has(key)
	_show()
	if locked_by and not opened:
		# A padlock on its front.
		_lock = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.16, 0.2, 0.06)
		_lock.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.22, 0.2, 0.18)
		m.metallic = 0.7
		m.roughness = 0.45
		_lock.material_override = m
		_lock.position = Vector3(0, 0.42, 0.36)
		_lie.add_child(_lock)


func _show() -> void:
	if _model:
		_model.queue_free()
	var path := "res://assets/props/chest_open.glb" if opened else "res://assets/props/chest.glb"
	if not ResourceLoader.exists(path):
		path = "res://assets/props/crate.glb"
	var scene: Node3D = load(path).instantiate()
	# The open chest's model was made with its front (the hasp) toward +X, the closed one's toward
	# +Z: turned to match, so the chest doesn't turn a quarter round as it opens.
	_model = Node3D.new()
	_model.rotation.y = -PI / 2.0 if path.ends_with("chest_open.glb") else 0.0
	_model.add_child(scene)
	_lie.add_child(_model)
	# Scale to ~1.1 m wide, bottom on the ground.
	var box := AABB()
	var first := true
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var b := (mi as MeshInstance3D).transform * (mi as MeshInstance3D).mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var s := 1.1 / maxf(maxf(box.size.x, box.size.z), 0.01)
	scene.scale = Vector3.ONE * s
	scene.position = Vector3(-box.get_center().x * s, -box.position.y * s, -box.get_center().z * s)
	for gi in _model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).visibility_range_end = 90.0


func _process(_dt: float) -> void:
	# (the heights are those of where the hero is: his dungeon's floor, or the land)
	if not _laid and (World.dungeon == null or World.dungeon.is_ancestor_of(self)):
		_laid = true
		World.lay(_lie, 0.5)
	if opened:
		return
	var p := World.player
	if p == null:
		return
	if p.opened_chests.has(key):
		# Opened in an earlier session (the start zone is built before the save is applied).
		opened = true
		_show()
		return
	if p.stats.dead or p.global_position.distance_to(global_position) >= OPEN_DIST:
		return
	if p.stealthed:
		if Combatant.now() > _lock_hint:
			_lock_hint = Combatant.now() + 4.0
			p.message.emit("You can't open a chest while in stealth")
		return
	if p.stats.in_combat() or _hunted(p):
		if Combatant.now() > _lock_hint:
			_lock_hint = Combatant.now() + 4.0
			p.message.emit("You can't open a chest in combat")
		return
	if is_instance_valid(locked_by) and not locked_by.stats.dead:
		if Combatant.now() > _lock_hint:
			_lock_hint = Combatant.now() + 4.0
			p.message.emit("Locked: slay %s first" % locked_by.champion)
		return
	var need := _room_needed(p)
	if p.bag.size() + need > Items.BAG_SIZE:
		# Nothing taken and nothing lost: the chest stays shut until there is room for all of it.
		if Combatant.now() > _lock_hint:
			_lock_hint = Combatant.now() + 4.0
			var short := p.bag.size() + need - Items.BAG_SIZE
			p.message.emit("Your bags are too full for this chest's treasure: make room for %d more item%s" % [short, "" if short == 1 else "s"])
		return
	_open(p)


## What the chest holds, rolled once (the first time the hero comes up to it), so a full bag
## turning him away doesn't change it: money, and items (a potion, an orb, a piece of gear).
var _loot := {}

func _roll(p: Player) -> Dictionary:
	if not _loot.is_empty():
		return _loot
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var cash := level * rng.randi_range(30, 60)          # (tripled from 10-20)
	var items: Array = []
	if rng.randf() < 0.5 * Items.POTION_DROP:
		items.append(Items.POTION.duplicate(true))
	if rich:
		cash *= 3
	if rich or rng.randf() < 0.7:
		var rarity := Items.roll_rarity("elite", rng)
		if rich:
			rarity = ("epic" if rng.randf() < 0.15 else "rare") if rng.randf() < 0.34 else "uncommon"
		var item := Items.generate(level, rarity, p.cls if rng.randf() < 0.6 else "", rng)
		if rich and rng.randf() < Items.ORB_CHANCE:
			# A dungeon boss's chest: sometimes an enchantment orb as well (design/items.md, 5).
			items.append(Items.orb(Items.ENCHANTS.keys()[rng.randi() % Items.ENCHANTS.size()], level))
		items.append(item)
	_loot = {"cash": cash, "items": items}
	return _loot


## Bag places the treasure takes (a potion joins the hero's stack if he has one).
func _room_needed(p: Player) -> int:
	var n := 0
	for it in _roll(p).items:
		if not (it.slot == "potion" and p.potion_count() > 0):
			n += 1
	return n


## Something is after the hero (chasing, not fleeing in fear) though no blow has landed for a
## while: still a fight, the chest stays shut. (in_combat() alone lapses 5 s after the last hit.)
func _hunted(p: Player) -> bool:
	for e in World.enemies:
		if is_instance_valid(e) and not e.stats.dead and e.state == Enemy.State.CHASE and not e.is_feared() and e.controller == null \
				and e.global_position.distance_to(p.global_position) < 40.0:
			return true
	return false


func _open(p: Player) -> void:
	opened = true
	p.opened_chests[key] = true
	var loot := _roll(p)
	var cash := int(loot.cash)
	p.money += cash
	p.looted.emit("", Color.WHITE, cash)
	if _lock:
		_lock.queue_free()
		_lock = null
	for it: Dictionary in loot.items:
		if p.add_item(it):                 # (room checked before opening)
			p.looted.emit(String(it.name), Items.color(it), 0)
	World.float_text(global_position + Vector3(0, 1.6, 0), "Treasure!", Color(1, 0.85, 0.3), 48)
	Audio.sfx("coins")
	p.inventory_changed.emit()
	p.saved_point.emit()
	_show()
