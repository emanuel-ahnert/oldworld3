class_name Chest
extends Node3D
## A treasure chest (design/items.md, 7): walk up to it outside of combat and it opens: money,
## often a potion, often an item of the zone's level. Opened chests stay open (saved by key).
## The minimap shows chests within 40 m.

const OPEN_DIST := 2.4

var key := ""                  ## "x,z:i", unique per zone and chest
var level := 1
var opened := false
var _model: Node3D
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
		add_child(_lock)


func _show() -> void:
	if _model:
		_model.queue_free()
	var path := "res://assets/props/chest_open.glb" if opened else "res://assets/props/chest.glb"
	if not ResourceLoader.exists(path):
		path = "res://assets/props/crate.glb"
	_model = load(path).instantiate()
	add_child(_model)
	# Scale to ~1.1 m wide, bottom on the ground.
	var box := AABB()
	var first := true
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		var b := (mi as MeshInstance3D).transform * (mi as MeshInstance3D).mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var s := 1.1 / maxf(maxf(box.size.x, box.size.z), 0.01)
	_model.scale = Vector3.ONE * s
	_model.position = Vector3(-box.get_center().x * s, -box.position.y * s, -box.get_center().z * s)
	for gi in _model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).visibility_range_end = 90.0


func _process(_dt: float) -> void:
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
	_open(p)


## Something is after the hero (chasing, not fleeing in fear) though no blow has landed for a
## while: still a fight, the chest stays shut. (in_combat() alone lapses 5 s after the last hit.)
func _hunted(p: Player) -> bool:
	for e in World.enemies:
		if is_instance_valid(e) and not e.stats.dead and e.state == Enemy.State.CHASE and not e.is_feared() \
				and e.global_position.distance_to(p.global_position) < 40.0:
			return true
	return false


func _open(p: Player) -> void:
	opened = true
	p.opened_chests[key] = true
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var cash := level * rng.randi_range(30, 60)          # (tripled from 10-20)
	p.money += cash
	var got := [Items.money_text(cash)]
	if rng.randf() < 0.5 * Items.POTION_DROP and p.add_item(Items.POTION.duplicate(true)):
		got.append("Healing Potion")
	if _lock:
		_lock.queue_free()
		_lock = null
	if rich:
		cash *= 3
		p.money += cash - cash / 3
		got[0] = Items.money_text(cash)
	if rich or rng.randf() < 0.7:
		var rarity := Items.roll_rarity("elite", rng)
		if rich:
			rarity = ("epic" if rng.randf() < 0.15 else "rare") if rng.randf() < 0.34 else "uncommon"
		var item := Items.generate(level, rarity, p.cls if rng.randf() < 0.6 else "", rng)
		if rich and rng.randf() < Items.ORB_CHANCE:
			# A dungeon boss's chest: sometimes an enchantment orb as well (design/items.md, 8).
			var orb := Items.orb(Items.ENCHANTS.keys()[rng.randi() % Items.ENCHANTS.size()], level)
			if p.add_item(orb):
				got.append(orb.name)
		if p.add_item(item):
			got.append(item.name)
	p.message.emit("Treasure! " + ", ".join(got))
	World.float_text(global_position + Vector3(0, 1.6, 0), "Treasure!", Color(1, 0.85, 0.3), 48)
	Audio.sfx("coins")
	p.inventory_changed.emit()
	p.saved_point.emit()
	_show()
