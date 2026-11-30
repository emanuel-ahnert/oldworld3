class_name Enemy
extends CharacterBody3D
## An enemy in the world (design/world.md, section 4; design/mechanics.md, section 7):
## idle and wander at its spawn point, aggro by radius, chase and fight in real time, help its
## group, leash home when dragged too far, die, respawn after a while.

enum State { IDLE, CHASE, RETURN, DEAD }

const LEASH := 40.0
## Past LEASH an enemy still follows while the hero keeps hurting it (kiting): it evades only
## after LEASH_GRACE seconds without damage.
const LEASH_GRACE := 6.0
const SOCIAL := 10.0
const RESPAWN := 300.0
const CORPSE := 30.0
const GRAVITY := 20.0

var kind := ""
var data: Dictionary
var stats: Combatant
var home := Vector3.ZERO
var group: Array[Enemy] = []
var state := State.IDLE
var humanoid: Humanoid
var nameplate: Node3D           ## name and health bar over the head (visible in a fight or targeted)
var _plate_name: Label3D
var _plate_bar: MeshInstance3D
static var _plate_mat: ShaderMaterial
const PLATE_W := 1.3                ## m, the narrowest health bar

var _model: Node3D
var _visual: Node3D          ## creature mesh (procedural motion)
var _canim: CreatureAnim     ## the creature's clips when it has a rigged model (else procedural)
var _last_yaw := 0.0
var _base_scale := Vector3.ONE  ## _model's scale when it died (kind, champion), for respawn
var _swing_at := 0.0
var _cooldowns := {}
var _wander_to := Vector3.ZERO
var _wander_at := 0.0
var _died_at := -1.0
var _charge_until := 0.0
var _charge_dir := Vector3.ZERO
var _charge_hit := false
var _howled := false
var _smoked := false
var _phase := 0.0
var _lunge := 0.0
var _flinch := 0.0
var _last_hurt := 0.0
var _sleep := 0
var silenced_until := 0.0    ## Stone Shock: no special abilities until then
var champion := ""           ## the name of a champion, "" for ordinary enemies
var rank := ""               ## dungeons (design/dungeons.md): "champion" (unnamed, champion strength) or "boss"
var no_respawn := false      ## dungeon monsters stay dead (the dungeon is built anew on the next visit)
var modifier := ""           ## champions: Burning, Swift, Shielded, Thorned or Winged
var _aura_at := 0.0
var _steer_dir := Vector3.ZERO   ## the way around an obstacle chosen last (Vector3.ZERO: none)
var _steer_side := 0             ## which side it goes around (1 left, -1 right), kept a while
var _side_until := 0.0
var _steer_frame := 0
var _progress_at := 0.0          ## stuck check: where it was, and when
var _progress_pos := Vector3.ZERO
var _detour_until := 0.0
var _shield_at := 0.0


## champion_name: a named champion of this kind (design/world.md, 7): 2.5× health, +15%
## Attack and Defense, bigger, always drops gear.
func setup(p_kind: String, level: int, pos: Vector3, champion_name := "", p_modifier := "", p_rank := "") -> void:
	kind = p_kind
	rank = p_rank
	data = EnemyData.get_kind(kind)
	home = pos
	champion = champion_name
	modifier = p_modifier
	stats = Combatant.new()
	stats.name = "Stats"
	stats.display_name = data.name if champion == "" else champion
	stats.tier = rank if rank != "" else (data.tier if champion == "" else "champion")
	stats.swing_time = data.swing
	stats.base_crit = data.get("crit", 0.05)
	stats.crit_chance = stats.base_crit
	stats.dodge_chance = data.get("dodge", 0.05)    # slow or bodiless kinds: 0 (enemy_data)
	var strong := champion != "" or rank != ""
	var m := (1.25 if rank == "boss" else 1.15) if strong else 1.0
	var hp_k := (5.0 if rank == "boss" else 2.5) if strong else 1.0
	stats.setup(level, {"hp": float(data.hp) * hp_k, "attack": float(data.attack) * m, "defense": float(data.defense) * m, "resistance": float(data.get("resistance", 8)) * m, "magic": float(data.get("magic", 4)) * m})
	if modifier == "Swift":
		stats.swing_time *= 0.75
	stats.types = data.get("types", ["Physical"])
	stats.affinities = stats.types
	stats.body = self
	add_child(stats)
	stats.died.connect(_on_died)
	stats.damaged.connect(_on_damaged)


var _prepared := false
var _queued := false
const PREPARE_DIST := 170.0      ## m: within this the enemy gets its model (and starts acting)
static var _wait: Array = []     ## enemies come near, waiting for their model (prepare_some)


func _ready() -> void:
	if not _prepared:
		visible = false             # a placeholder until the hero comes near (prepare)
		collision_layer = 0


## Builds waiting enemies' models, nearest first, `budget_ms` worth per frame (ZoneManager).
## Zones hold hundreds of enemies; building all of them (model, animation tree, ~26 ms each)
## took 8 s per zone and their animation cost frames far away, so only those within
## PREPARE_DIST of the hero are built.
static func prepare_some(budget_ms: float) -> void:
	if _wait.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	var p := World.player
	if p:
		_wait.sort_custom(func(a, b): return not is_instance_valid(b) or (is_instance_valid(a) and a.global_position.distance_squared_to(p.global_position) < b.global_position.distance_squared_to(p.global_position)))
	while not _wait.is_empty() and (Time.get_ticks_usec() - t0) / 1000.0 < budget_ms:
		var e = _wait.pop_front()
		if is_instance_valid(e) and e.is_inside_tree() and not e._prepared:
			e.prepare()
			e.visible = true


## Builds the enemy's nodes (collision, model, nameplate); needs no scene tree.
func prepare() -> void:
	_prepared = true
	BlobShadow.attach(self, float(data.radius) * 1.4 * float(data.get("scale", 1.0)) * (1.2 if champion != "" else 1.0))
	collision_layer = 2      # enemies (picking); they don't block the hero or each other
	collision_mask = 1 | Terrain.BORDER_LAYER       # terrain and trees; the zone's border
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = data.radius
	cap.height = 1.6 * data.get("scale", 1.0) if String(data.model).begins_with("humanoid") else 1.0
	col.shape = cap
	col.position.y = cap.height / 2
	add_child(col)
	floor_max_angle = deg_to_rad(50)
	_model = Node3D.new()
	add_child(_model)
	var m: String = data.model
	if data.get("swarm", false):
		# A swarm of small animated bats (built in code), its health counted in bats.
		_visual = BatSwarm.new()
		_model.add_child(_visual)
	elif m.begins_with("creature:"):
		var path := m.trim_prefix("creature:")
		if not ResourceLoader.exists(path):
			path = data.fallback
		# Rigged and animated version (tools/build_creatures.sh) when there is one.
		var rigged := path.get_basename() + "_rig.glb"
		if ResourceLoader.exists(rigged) and not OS.get_cmdline_user_args().has("--static-creatures"):
			path = rigged
		_visual = load(path).instantiate()
		_matte(_visual, path)
		if GHOSTS.has(path.get_file().get_basename().trim_suffix("_rig")):
			for mi: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF     # (light casts no shadow)
		_visual.rotation.y = PI          # models face +Z; units face -Z
		_model.add_child(_visual)
		_canim = CreatureAnim.attach(_visual, path)
	else:
		humanoid = Humanoid.new()
		_model.add_child(humanoid)
		humanoid.build(_humanoid_cfg(m.trim_prefix("humanoid:")))
		# build: a stockier (or slimmer) body than the shared skeleton's: x wide, y tall, z deep.
		_model.scale = Vector3.ONE * float(data.get("scale", 1.0)) * (data.get("build", Vector3.ONE) as Vector3)
	nameplate = Node3D.new()
	nameplate.position.y = (2.1 * float(data.get("scale", 1.0))) if humanoid else 1.6
	_plate_name = Label3D.new()
	_plate_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_plate_name.font_size = 29
	_plate_name.outline_size = 7
	_plate_name.pixel_size = 0.005
	_plate_name.no_depth_test = true
	_plate_name.render_priority = 2
	_plate_name.outline_render_priority = 1
	_plate_name.text = plate_name()
	if champion != "" or rank != "":
		var big := 1.45 if rank == "boss" else (1.2 if champion != "" else 1.1)
		nameplate.position.y *= big
		_model.scale *= big
		if modifier == "Burning":
			var glow := OmniLight3D.new()
			glow.light_color = Color(1, 0.5, 0.15)
			glow.light_energy = 2.5
			glow.omni_range = 5.0
			glow.position.y = 1.2
			add_child(glow)
	_plate_name.modulate = Color(1, 1, 1)           # white on the bar; the bar's colour tells friend from foe
	nameplate.add_child(_plate_name)
	if _plate_mat == null:
		_plate_mat = ShaderMaterial.new()
		_plate_mat.shader = load("res://shaders/nameplate.gdshader")
	_plate_bar = MeshInstance3D.new()
	# The bar as wide as the name needs (at least PLATE_W m), the name on it.
	var font: Font = _plate_name.font if _plate_name.font else ThemeDB.fallback_font
	var text_w := font.get_string_size(_plate_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _plate_name.font_size).x * _plate_name.pixel_size
	var bar := Vector2(maxf(PLATE_W, text_w + 0.24), 0.2)
	_plate_w = bar.x
	var quad := QuadMesh.new()
	quad.size = bar
	_plate_bar.mesh = quad
	_plate_bar.set_instance_shader_parameter("size", bar)
	_plate_bar.material_override = _plate_mat
	_plate_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plate_bar.position.y = 0.0
	_plate_bar.set_instance_shader_parameter("color", plate_color())
	nameplate.add_child(_plate_bar)
	_debuff_row = Node3D.new()
	_debuff_row.position.y = 0.28
	nameplate.add_child(_debuff_row)
	nameplate.visible = false
	add_child(nameplate)
	for gi in _model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).visibility_range_end = 140.0
	_wander_at = Combatant.now() + randf_range(3, 12)
	rotation.y = randf() * TAU


static var _matted := {}
const FURRED := ["wolf", "direwolf", "snowwolf", "bear", "boar", "bats", "spider"]
const HAIRY := ["wolf", "direwolf", "snowwolf", "bear", "boar"]     ## shaders/fur


## The generated models come with a metal map (metallic 1.0): fur and hide then shine like
## steel in the moonlight. Creatures are never metal; furred ones are fully rough (matte).
## Once per model (the materials are shared by all its instances).
## Spirits: see-through bodies of light in their element's colour (shaders/ghost).
## (The wisp a deeper blue and denser: pale blue on snow was hardly there.) Glow colour, core alpha.
const GHOSTS := {"wisp": [Color(0.25, 0.5, 1.0), 0.55], "ember": [Color(1.0, 0.45, 0.12), 0.3], "windspirit": [Color(0.62, 0.95, 0.95), 0.3]}


static func _matte(n: Node, path: String) -> void:
	if _matted.has(path):
		return
	_matted[path] = true
	var kind := path.get_file().get_basename().trim_suffix("_rig")
	if GHOSTS.has(kind):
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null:
				continue
			var box := mi.mesh.get_aabb()
			for i in mi.mesh.get_surface_count():
				var old := mi.mesh.surface_get_material(i) as StandardMaterial3D
				var g := ShaderMaterial.new()
				g.shader = preload("res://shaders/ghost.gdshader")
				g.set_shader_parameter("glow", GHOSTS[kind][0])
				g.set_shader_parameter("core_alpha", GHOSTS[kind][1])
				if old and old.albedo_texture:
					g.set_shader_parameter("albedo_tex", old.albedo_texture)
					g.set_shader_parameter("has_tex", true)
				g.set_shader_parameter("bottom", box.position.y)
				g.set_shader_parameter("height", maxf(box.size.y, 0.1))
				mi.mesh.surface_set_material(i, g)
		return
	var furred := FURRED.has(kind)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if mat == null:
				continue
			if HAIRY.has(kind) and mat.albedo_texture:
				# Fur: the painted sheen flattened, hair strands drawn over it (shaders/fur).
				var fur := ShaderMaterial.new()
				fur.shader = preload("res://shaders/fur.gdshader")
				fur.set_shader_parameter("albedo_tex", mat.albedo_texture)
				fur.set_shader_parameter("scale", mi.mesh.get_aabb().size.z / 1.3)
				mi.mesh.surface_set_material(i, fur)
				continue
			mat.metallic = 0.0
			mat.metallic_texture = null
			mat.metallic_specular = 0.25 if furred else 0.4
			if furred:
				mat.roughness_texture = null
				mat.roughness = 1.0


## Debuff icons over the nameplate (Rend, poisons, stuns, slows; WoW style): a row of
## billboards above the bar, at most DEBUFF_MAX, left-aligned. Crowd control (CC: polymorph,
## fear, stun) gets its own row above it with icons twice the size.
const DEBUFF_MAX := 6
const DEBUFF_SIZE := 0.27          ## m per icon
const CC := ["polymorph", "fear", "stunned", "gouge", "sap"]
var _debuff_row: Node3D            ## turned to the camera; holds the two rows
var _row_small: Node3D
var _row_cc: Node3D
var _debuff_t := 0.0
var _plate_w := 1.0                ## the nameplate bar's width (m)


func _show_debuffs() -> void:
	var small: Array = []
	var cc: Array = []
	for a: Dictionary in stats.auras():
		if a.debuff and Icons.get_icon(String(a.id)) != null:
			(cc if String(a.id) in CC else small).append(a)
	if _row_small == null:
		_row_small = Node3D.new()
		_row_cc = Node3D.new()
		_debuff_row.add_child(_row_small)
		_debuff_row.add_child(_row_cc)
	_fill_row(_row_small, small.slice(0, DEBUFF_MAX), 1.0)
	_fill_row(_row_cc, cc, 2.0)
	# The CC row sits on the small one (or on the bar when there is none), its bottom edge level
	# with where the small row's would be.
	_row_cc.position.y = (DEBUFF_SIZE * 0.5 + 0.04 + DEBUFF_SIZE) if not small.is_empty() else DEBUFF_SIZE * 0.5


func _fill_row(row: Node3D, list: Array, size: float) -> void:
	while row.get_child_count() < list.size():
		var mi := MeshInstance3D.new()
		mi.mesh = _debuff_quad()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		row.add_child(mi)
	for i in row.get_child_count():
		var mi := row.get_child(i) as MeshInstance3D
		mi.visible = i < list.size()
		if not mi.visible:
			continue
		var a: Dictionary = list[i]
		mi.material_override = _debuff_mat(String(a.id))
		mi.scale = Vector3.ONE * size
		var total := float(a.get("total", -1.0))
		mi.set_instance_shader_parameter("elapsed", clampf(1.0 - float(a.left) / total, 0.0, 1.0) if total > 0.0 and float(a.left) >= 0.0 else -1.0)
		# Left-aligned over the bar: the first icon at the bar's left edge.
		var w := DEBUFF_SIZE * size
		mi.position.x = -_plate_w / 2.0 + w / 2.0 + i * (w + 0.03)


## The debuff icons' quad and their materials (one per icon, shared by all enemies; the clock
## is a per-instance parameter).
static var _dq: QuadMesh
static var _dmats := {}


static func _debuff_quad() -> QuadMesh:
	if _dq == null:
		_dq = QuadMesh.new()
		_dq.size = Vector2(DEBUFF_SIZE, DEBUFF_SIZE)
	return _dq


static func _debuff_mat(id: String) -> ShaderMaterial:
	if not _dmats.has(id):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/aura_clock_3d.gdshader")
		m.set_shader_parameter("icon", Icons.get_icon(id))
		m.render_priority = 3
		_dmats[id] = m
	return _dmats[id]


## How wide a hold round the feet is drawn (Frost Ring's ice, Grasping Roots).
func foot_size() -> float:
	return clampf(float(data.get("radius", 0.5)) / 0.5, 0.7, 2.2)


## Polymorph (mage): turned into a sheep for `duration` s. It wanders slowly at random and
## can't attack; any damage (or the end of the time) turns it back, angry.
var _sheep: Node3D
var _sheep_until := 0.0
var _sheep_to := Vector3.ZERO
var _sheep_turn := 0.0
var _sheep_heal := 0.0


func polymorph(duration: float) -> void:
	if stats.dead:
		return
	if _sheep == null:
		_sheep = Sheep.new()
		add_child(_sheep)
	_sheep.visible = true
	_sheep.scale = Vector3.ONE * clampf(float(data.get("scale", 1.0)) * (1.0 if humanoid else 1.1), 0.8, 1.4)
	_model.visible = false
	_sheep_until = Combatant.now() + duration
	_sheep_to = global_position
	_sheep_turn = 0.0
	stats.add_buff("polymorph", duration, {"attack_speed": 0.0})
	if _canim:
		_canim.move(0.0)
	SpellFx.puff(global_position + Vector3(0, 0.6, 0), Color(1.0, 0.6, 0.95))


## Fear (warlock): runs about at random for `seconds`, no attacks, no abilities; humanoids
## with their arms up in panic. Kept as the buff "fear" (its timer and icon).
var _fear_from := Vector3.ZERO
var _fear_dir := Vector3.ZERO
var _fear_turn := 0.0
const FEAR_ROAM := 14.0             ## m: past this from where it was feared it turns back


func fear(seconds: float) -> void:
	if stats.dead:
		return
	stats.add_buff("fear", seconds, {"attack_speed": 0.0})
	_fear_from = global_position
	_fear_turn = 0.0
	engage()


var cc_at := 0.0                     ## when the last Gouge or Sap landed (swings begun before it don't break it)


## Gouge (rogue): out of the fight for `seconds` (held like a stun); any damage ends it.
func gouge(seconds: float) -> void:
	if stats.dead:
		return
	stats.add_buff("gouge", seconds, {"attack_speed": 0.0})
	cc_at = Combatant.now()
	stats.stun_until = maxf(stats.stun_until, Combatant.now() + seconds)
	engage()


## Sap (rogue, from stealth): out for `seconds` without noticing anyone (no fight starts); any
## damage ends it (and then it fights).
func sap(seconds: float) -> void:
	if stats.dead:
		return
	stats.add_buff("sap", seconds, {"attack_speed": 0.0})
	cc_at = Combatant.now()
	stats.stun_until = maxf(stats.stun_until, Combatant.now() + seconds)


func is_feared() -> bool:
	return stats.has_buff("fear")


## The way a feared enemy runs: a new random direction every second or so, back toward where it
## was feared when it strays too far.
func _fear_move(t: float) -> Vector3:
	if t >= _fear_turn:
		_fear_turn = t + randf_range(0.8, 1.6)
		var a := randf() * TAU
		_fear_dir = Vector3(cos(a), 0, sin(a))
		var back := _fear_from - global_position
		back.y = 0.0
		if back.length() > FEAR_ROAM:
			_fear_dir = (back.normalized() + _fear_dir * 0.5).normalized()
	return _fear_dir


func is_sheep() -> bool:
	return _sheep != null and _sheep.visible


func end_polymorph() -> void:
	if _sheep == null or not _sheep.visible:
		return
	_sheep.visible = false
	_model.visible = true
	stats.buffs.erase("polymorph")
	SpellFx.puff(global_position + Vector3(0, 0.6, 0), Color(1.0, 0.6, 0.95))
	if not stats.dead:
		state = State.IDLE
		engage()


func _sheep_process(dt: float, t: float) -> void:
	if t >= _sheep_until:
		end_polymorph()
		return
	# A sheep mends fast: 20% of its health a second (WoW-like: sheeping heals, so it is for
	# taking one enemy out of a fight, not for free damage).
	_sheep_heal += float(stats.max_hp) * 0.2 * dt
	if _sheep_heal >= 1.0 and stats.hp < stats.max_hp:
		var add := int(_sheep_heal)
		_sheep_heal -= add
		stats.hp = mini(stats.max_hp, stats.hp + add)
	_sheep_turn -= dt
	if _sheep_turn <= 0.0 or Vector2(_sheep_to.x - global_position.x, _sheep_to.z - global_position.z).length() < 0.4:
		_sheep_turn = randf_range(1.5, 4.0)
		var a := randf() * TAU
		_sheep_to = global_position + Vector3(cos(a), 0, sin(a)) * randf_range(1.0, 3.5)
		if randf() < 0.35:
			_sheep_to = global_position             # stands and grazes a moment
	var w := _sheep_to - global_position
	w.y = 0
	var moving := w.length() > 0.3
	var v := w.normalized() * 1.1 if moving else Vector3.ZERO
	velocity.x = v.x
	velocity.z = v.z
	velocity.y = velocity.y - 20.0 * dt if not is_on_floor() else 0.0
	if moving:
		rotation.y = lerp_angle(rotation.y, atan2(-v.x, -v.z), 1.0 - exp(-6.0 * dt))
	move_and_slide()
	(_sheep as Sheep).walking = moving


func plate_name() -> String:
	if rank == "boss":
		return "%s  (%s Boss)" % [champion, modifier] if modifier != "" else "%s  (Boss)" % champion
	if rank == "champion":
		return data.name + "  (Champion)"
	if champion != "":
		return "%s  (%s Champion)" % [champion, modifier] if modifier != "" else "%s  (Champion)" % champion
	return data.name + ("  (Elite)" if data.tier == "elite" else "")


func _humanoid_cfg(outfit: String) -> Dictionary:
	var dir := "res://assets/characters/%s/" % outfit
	var cfg := {"pick": [1, 1, 1, 1, 1], "outfit": dir + outfit}
	if not ResourceLoader.exists(dir + outfit + "_color.png"):
		# No outfit generated yet: the base body, tinted.
		cfg.pick = [0, 0, 0, 0, 0]
		cfg.tint_a = data.get("tint", Color(0.55, 0.75, 0.45) if outfit == "goblin" else Color(0.7, 0.6, 0.55))
	var w := "res://assets/weapons/%s.glb" % data.get("weapon", "dagger")
	if data.has("weapon") and ResourceLoader.exists(w):
		cfg.weapon = w
	if data.get("shield", false):
		cfg.shield = "res://assets/weapons/shield.glb"
	for k in ["tatter", "skin", "legs", "head_size", "head_egg", "ears", "build", "fur", "fur_color", "skin_hands", "head_tint"]:
		if data.has(k):
			cfg[k] = data[k]
	if data.has("head_tint"):
		cfg.pick = [0] + Array(cfg.pick).slice(1)     # the base body's face, recoloured
	return cfg


func _physics_process(dt: float) -> void:
	if not _prepared:
		# Far away: no model yet, nothing to do. Near the hero: wait in line for the model.
		var pl := World.player
		if not _queued and pl and Engine.get_physics_frames() % 15 == get_instance_id() % 15 \
				and pl.global_position.distance_to(global_position) < PREPARE_DIST:
			_queued = true
			_wait.append(self)
		return
	# Far off and idle (or dead): the model is parked, its animation, skeleton and bone scripts
	# stop (they ran on for every enemy the hero had ever come near: the frame rate sank the
	# longer one played). Checked every 15 frames.
	if Engine.get_physics_frames() % 15 == get_instance_id() % 15:
		_park_check()
	if _parked and state != State.DEAD:
		return
	var t := Combatant.now()
	if state == State.DEAD:
		_dead_process(t)
		return
	var p := World.player
	var to_player := (p.global_position - global_position) if p else Vector3.ZERO
	var dist := Vector2(to_player.x, to_player.z).length()
	# Far away and idle: sleep (no physics), check again now and then.
	if state == State.IDLE and dist > 70.0:
		_sleep += 1
		if _sleep % 15 != 0:
			return
	_sleep = 0
	if _sheep != null and _sheep.visible:
		_sheep_process(dt, t)
		return
	if humanoid and humanoid.panicking != is_feared():
		humanoid.set_panic(is_feared())
	var want := Vector3.ZERO
	var speed := 0.0
	match state:
		State.IDLE:
			if stats.stunned():
				_wander_to = global_position     # sapped: stands, notices no one
			elif p and not p.stats.dead and _aggro_radius() > 0.0 and dist < _aggro_radius():
				engage()
			elif t > _wander_at:
				_wander_at = t + randf_range(6, 16)
				_wander_to = _wander_spot()
				_wander_check = t + 1.5
				_wander_from = global_position
			var w := _wander_to - global_position
			w.y = 0
			if _wander_to != Vector3.ZERO and w.length() > 0.8:
				want = w.normalized()
				speed = 1.6
				# Stuck (against a wall, a tree): no headway in 1.5 s, it gives up and stands.
				if t > _wander_check:
					if global_position.distance_to(_wander_from) < 0.4:
						_wander_to = global_position
					_wander_check = t + 1.5
					_wander_from = global_position
		State.CHASE:
			stats.check_wading(global_position)
			if is_feared():
				stats.mark_combat()
				if not stats.stunned():
					want = _fear_move(t)
					speed = data.speed * stats.move_factor() * 0.85
			elif _fighting_guard():
				# A town guard struck it: it turns on him instead of the hero (Villager._strike),
				# for as long as he keeps after it. (Guards have no health to lose: the blows only show.)
				stats.mark_combat()
				var tg := guard_foe.global_position - global_position
				tg.y = 0.0
				speed = data.speed * stats.move_factor()
				if stats.stunned():
					speed = 0.0
				elif tg.length() > float(data.reach) + 0.9:
					want = tg.normalized()
				else:
					speed = 0.0
					_face(tg, dt, 10.0)
					if t >= _swing_at:
						_swing_at = t + stats.swing_time
						_strike()
						if humanoid:
							humanoid.anim.play_shot(["attack1", "attack2", "attack3"][randi() % 3])
			elif p == null or p.stats.dead or (global_position.distance_to(home) > LEASH and t - _last_hurt > LEASH_GRACE):
				_go_home()
			else:
				stats.mark_combat()
				var reach: float = data.reach + 0.45
				speed = data.speed * stats.move_factor() * (1.4 if modifier == "Swift" else 1.0)
				_champion_process(t, dist)
				if t < _charge_until:
					want = _charge_dir
					speed = 15.0
					if not _charge_hit and dist < reach + 0.3:
						_charge_hit = true
						_charge_until = 0.0
						_hit_player(55.0, "Tusk Charge")
						p.knockback(_charge_dir * 6.0)
				elif not stats.stunned():
					_use_abilities(t, dist)
					var ranged: float = data.get("ranged", 0.0)
					if ranged > 0.0:
						reach = ranged
					if dist > reach:
						want = Vector3(to_player.x, 0, to_player.z).normalized()
					else:
						# In reach: face the hero and swing (or shoot) on the swing timer.
						speed = 0.0
						_face(to_player, dt, 10.0)
						if t >= _swing_at:
							_swing_at = t + stats.swing_time / stats.buff_mult("attack_speed")
							_auto_attack()
					# Spread out around the hero instead of stacking on one spot.
					var sep := _separation(to_player, dist)
					if sep.length() > 0.05:
						want = (want * (1.0 if speed > 0.0 else 0.0) + sep).normalized()
						speed = maxf(speed, 2.5)
				else:
					speed = 0.0
		State.RETURN:
			var h := home - global_position
			h.y = 0
			if h.length() < 1.0:
				state = State.IDLE
				_clear_guard_hit()
				stats.hp = stats.max_hp
				stats.dots.clear()
				stats.buffs.clear()
			else:
				want = h.normalized()
				speed = data.speed * 1.2
	if want != Vector3.ZERO and speed > 0.5 and steering:
		want = _steer(want, speed, t)
	if want != Vector3.ZERO:
		_face(want, dt, 8.0)
	velocity.x = want.x * speed
	velocity.z = want.z * speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * dt
	move_and_slide()
	# Enemies stand on the ground only: pressing against a crate, the tent or a rock in a fight
	# the capsule slid up onto its edge, and the attacker rose into the air mid-swing.
	# Only when clearly standing on something (a crate: 20 cm and more): on slopes the collision
	# surface lies a few cm above the interpolated height, and pressing them down onto that
	# pushed them into the hill, where they stuck.
	var ground := World.height_at(global_position.x, global_position.z)
	if global_position.y > ground + 0.2:
		global_position.y = ground
		velocity.y = 0.0
	if not data.get("float", 0.0) and World.player and global_position.distance_squared_to(World.player.global_position) < 3600.0:
		Wake.stir(self, Vector2(velocity.x, velocity.z).length())     # wading through a lake
	_animate(dt, speed)
	nameplate.visible = state == State.CHASE or (p != null and p.target == self)
	if nameplate.visible:
		_plate_bar.set_instance_shader_parameter("fill", float(stats.hp) / stats.max_hp)
		_debuff_t -= dt
		if _debuff_t <= 0.0:
			_debuff_t = 0.1
			_show_debuffs()
		# The row faces the camera like the bar does (its "left" is the screen's left).
		var view_cam := get_viewport().get_camera_3d()
		if view_cam and _debuff_row.get_child_count() > 0:
			_debuff_row.global_basis = view_cam.global_basis.orthonormalized().scaled_local(nameplate.global_basis.get_scale())
		# About the same size on screen near and far (like WoW's nameplates).
		var cam := get_viewport().get_camera_3d()
		if cam:
			var d := cam.global_position.distance_to(nameplate.global_position)
			nameplate.scale = Vector3.ONE * clampf(d * 0.13, 0.45, 4.0) / maxf(scale.x, 0.01)


## Going around obstacles (tree trunks, houses, crates, cliffs): probes ahead along `want`;
## when blocked, takes the clear direction closest to it, going around on one side and keeping
## that side for a while (no dithering at a wall). When it still makes no headway for half a
## second, it sidesteps along the wall for a moment. Probes run every third frame.
const PROBE_ANGLES := [30.0, 55.0, 80.0, 110.0, 140.0]
static var steering := true           ## off: straight at the goal (test: --no-steer)


func _steer(want: Vector3, speed: float, t: float) -> Vector3:
	# Stuck check: less than a quarter of the expected way in half a second.
	if t - _progress_at > 0.5:
		var moved := Vector2(global_position.x - _progress_pos.x, global_position.z - _progress_pos.z).length()
		if _progress_at > 0.0 and moved < speed * 0.5 * 0.25 and t > _detour_until:
			if _steer_side == 0:
				_steer_side = 1 if randf() < 0.5 else -1
			_side_until = t + 2.0
			_detour_until = t + 0.8
		_progress_at = t
		_progress_pos = global_position
	if t < _detour_until:
		var d := want.rotated(Vector3.UP, deg_to_rad(80.0) * _steer_side)
		return d if _clear(d) else want.rotated(Vector3.UP, deg_to_rad(120.0) * _steer_side)
	_steer_frame += 1
	if _steer_frame % 3 != 0 and _steer_dir != Vector3.ZERO:
		# Between probes keep the way found, turned with the goal.
		return _steer_dir
	if _clear(want):
		_steer_dir = Vector3.ZERO
		if t > _side_until:
			_steer_side = 0
		return want
	var sides := [_steer_side] if _steer_side != 0 else [1, -1]
	if _steer_side == 0:
		sides.shuffle()
	for a: float in PROBE_ANGLES:
		for side: int in sides:
			var d := want.rotated(Vector3.UP, deg_to_rad(a) * side)
			if _clear(d):
				_steer_side = side
				_side_until = t + 2.0
				_steer_dir = d
				return d
	# Boxed in on the committed side: try the other one next time.
	_steer_side = -_steer_side if _steer_side != 0 else 1
	_steer_dir = Vector3.ZERO
	return want


## Nothing that blocks within reach along `dir` (horizontal rays at knee height in the middle
## and at both shoulders); walkable slopes don't count.
func _clear(dir: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var r: float = data.radius
	var from := global_position + Vector3(0, 0.6, 0)
	var side := Vector3(-dir.z, 0, dir.x) * r * 0.8
	var reach := r + 1.4
	for off: Vector3 in [Vector3.ZERO, side, -side]:
		var q := PhysicsRayQueryParameters3D.create(from + off, from + off + dir * reach, 1, [get_rid()])
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit.normal as Vector3).y < 0.6:
			return false
	return true


func _separation(to_player: Vector3, dist: float) -> Vector3:
	var sep := Vector3.ZERO
	var me: float = data.radius
	for o in World.enemies:
		if o == self or o.state != State.CHASE:
			continue
		var d := global_position - o.global_position
		d.y = 0.0
		var l := d.length()
		var min_d: float = me + float(o.data.radius) + 0.3
		if l < min_d:
			sep += (d / l if l > 0.01 else Vector3(randf() - 0.5, 0, randf() - 0.5)) * (min_d - l)
	var keep := me + 0.5
	if dist < keep:
		sep -= Vector3(to_player.x, 0, to_player.z).normalized() * (keep - dist) * 2.0
	return sep


func _aggro_radius() -> float:
	var base: float = EnemyData.AGGRO[data.behavior]
	if base <= 0.0:
		return 0.0
	var diff := World.player.stats.level - stats.level
	var r := maxf(4.0, base - diff)
	if Combatant.now() < World.player.horn_until:
		r *= Player.HORN_AGGRO                        # Battle Horn: heard further off
	return 0.0 if World.player.stealthed else r          # a rogue in stealth: never noticed


func _face(dir: Vector3, dt: float, rate: float) -> void:
	var yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-rate * dt))


## Starts fighting the hero and pulls group members nearby along.
func engage() -> void:
	if state == State.CHASE or state == State.DEAD:
		return
	state = State.CHASE
	stats.mark_combat()
	_swing_at = Combatant.now() + 0.6
	Audio.sfx("alert", -8.0)
	for m in _social_peers():
		m.engage()


## Who joins when this one is pulled: its group within SOCIAL m; in a dungeon every monster
## within SOCIAL m, of any kind, with open way between them (not through the rock from the
## next tunnel). Never one that is sapped or a sheep: it sleeps on, and calls no one.
func _social_peers() -> Array:
	var out: Array = []
	var pool: Array = group.duplicate()
	var dg: Dungeon = World.dungeon
	var inside := dg != null and dg.enemies.has(self)
	if inside:
		pool = dg.enemies
	for m in pool:
		if m == self or not is_instance_valid(m) or m.state != State.IDLE or m.global_position.distance_to(global_position) >= SOCIAL:
			continue
		if m.stats.has_buff("sap") or m.is_sheep():
			continue
		if inside and not dg.open_between(global_position, m.global_position):
			continue
		out.append(m)
	return out


func _go_home() -> void:
	if state != State.RETURN:
		World.float_text(global_position + Vector3(0, 2.0, 0), "Evade", Color(0.85, 0.85, 0.85), 32, self)
	state = State.RETURN
	# Evading: the hero lets go of it (target and auto-attack), like in WoW.
	var p := World.player
	if p and p.target == self:
		p.set_target(null)


func _use_abilities(t: float, dist: float) -> void:
	if t < silenced_until:
		return
	for a in data.abilities:
		if t < float(_cooldowns.get(a, 0.0)):
			continue
		match a:
			"howl":
				if not _howled:
					_howled = true
					World.float_text(global_position + Vector3(0, 1.6, 0), "Howl", Color(1, 0.6, 0.3), 36, self)
					for m in group:
						if not m.stats.dead:
							m.stats.add_buff("howl", 15.0, {"attack": 1.25})
			"tusk_charge":
				if dist > 8.0 and dist < 20.0:
					_cooldowns[a] = t + 12.0
					_charge_until = t + 1.4
					_charge_hit = false
					var d := World.player.global_position - global_position
					_charge_dir = Vector3(d.x, 0, d.z).normalized()
					World.float_text(global_position + Vector3(0, 1.4, 0), "Tusk Charge", Color(1, 0.6, 0.3), 36, self)
			"sling_stone":
				if dist > 10.0 and dist < 25.0:
					_cooldowns[a] = t + 8.0
					_throw_stone()
			"poisoned_blade":
				if dist < float(data.reach) + 0.6:
					_cooldowns[a] = t + 12.0
					var p := World.player
					p.stats.add_dot("poison", 15.0, 0.04, stats)
					if humanoid:
						humanoid.anim.play_shot("attack2")
					_hit_later(CharAnimator.impact("attack2") if humanoid else _strike(), 20.0, "Poisoned Blade")
			"hard_shell", "shield_wall":
				if stats.hp < stats.max_hp * 0.6 and not stats.has_buff(a):
					_cooldowns[a] = t + 20.0
					stats.add_buff(a, 8.0, {"defense": 2.0})
					World.float_text(global_position + Vector3(0, 2.0, 0), "Hard Shell" if a == "hard_shell" else "Shield Wall", Color(0.8, 0.8, 1.0), 36, self)
			"pistol_shot":
				if dist > 4.0 and dist < 25.0:
					_cooldowns[a] = t + 30.0
					World.float_text(global_position + Vector3(0, 2.0, 0), "Pistol Shot", Color(1, 0.7, 0.4), 36, self)
					Audio.sfx("crit", -6.0)
					_hit_player(60.0, a)
			"dark_pact":
				if not stats.has_buff(a):
					stats.add_buff(a, 30.0, {"attack": 1.25, "magic": 1.25})
					World.float_text(global_position + Vector3(0, 2.0, 0), "Dark Pact", Color(0.7, 0.3, 0.9), 36, self)
			"life_drain":
				if dist < 20.0:
					_cooldowns[a] = t + 15.0
					World.player.stats.add_dot("life_drain", 12.0, 0.04, stats, false, true)
					World.float_text(global_position + Vector3(0, 2.2, 0), "Life Drain", Color(0.8, 0.2, 0.3), 36, self)
			"mesmerize":
				if dist < 10.0 and stats.hp < stats.max_hp * 0.8:
					_cooldowns[a] = t + 25.0
					World.player.stats.stun_until = t + 2.0
					World.float_text(World.player.global_position + Vector3(0, 2.2, 0), "Mesmerized", Color(0.8, 0.3, 0.9), 40, World.player)
			"venom_bite", "fire_brand", "savage_bite", "infected_bite":
				if dist < float(data.reach) + 0.6:
					_cooldowns[a] = t + (16.0 if a == "infected_bite" else 10.0)
					var p := World.player
					var dot: String = {"venom_bite": "poison", "fire_brand": "burn", "savage_bite": "bleed", "infected_bite": "disease"}[a]
					if a == "infected_bite":
						p.stats.add_dot(dot, Combatant.DISEASE_TIME, 0.025, stats)     # longer, weaker; halves healing
					else:
						p.stats.add_dot(dot, 15.0, 0.04, stats)
					World.float_text(global_position + Vector3(0, 1.6, 0), String(a).replace("_", " ").capitalize(), Color(0.6, 1, 0.4) if a == "venom_bite" else Color(0.7, 0.8, 0.35) if a == "infected_bite" else Color(1, 0.55, 0.2), 32, self)
					var delay := _strike()
					if humanoid:
						humanoid.anim.play_shot("attack2")
						delay = CharAnimator.impact("attack2")
					_hit_later(delay, 30.0 if a == "venom_bite" else 35.0, a)
			"troll_smash", "cleave":
				if dist < float(data.reach) + 0.6:
					_cooldowns[a] = t + (8.0 if a == "troll_smash" else 7.0)
					var delay := 0.3
					if humanoid:
						humanoid.anim.play_shot("strike")
						delay = CharAnimator.impact("strike")
					else:
						delay = _strike()
					World.float_text(global_position + Vector3(0, 2.4, 0), "Troll Smash" if a == "troll_smash" else "Cleave", Color(1, 0.6, 0.3), 36, self)
					_hit_later(delay, 60.0 if a == "troll_smash" else 55.0, a)
			"berserk":
				if stats.hp < stats.max_hp * 0.5 and not stats.has_buff("berserk"):
					stats.add_buff("berserk", 30.0, {"attack": 1.5, "defense": 0.75})
					World.float_text(global_position + Vector3(0, 2.4, 0), "Berserk!", Color(1, 0.3, 0.2), 44, self)
			"web":
				# Giant Spider: a web from up to 15 m roots the hero for 3 s.
				if dist > 4.0 and dist < 15.0:
					_cooldowns[a] = t + 18.0
					_strike()
					var pl := World.player
					SpellFx.web_shot(global_position + Vector3(0, 0.5, 0) - global_basis.z * 0.6, pl, func() -> void:
						if pl.stats.dead:
							return
						pl.stats.root_until = Combatant.now() + 3.0
						SpellFx.bind_feet(pl, 3.0, "web")
						World.float_text(pl.global_position + Vector3(0, 2.2, 0), "Webbed", Color(0.9, 0.9, 0.85), 38, pl))
			"wrap":
				# Mummy: bandages slow the hero by 30% for 5 s.
				if dist < float(data.reach) + 0.6:
					_cooldowns[a] = t + 12.0
					World.player.stats.slow(5.0, 0.7)
					World.float_text(global_position + Vector3(0, 2.0, 0), "Wrap", Color(0.9, 0.85, 0.6), 36, self)
					if humanoid:
						humanoid.anim.play_shot("attack2")
					_hit_later(CharAnimator.impact("attack2") if humanoid else _strike(), 40.0, a)
			"ancient_curse":
				# Mummy: the hero's Attack drops by a quarter for 10 s.
				if dist < 15.0 and not World.player.stats.has_buff(a):
					_cooldowns[a] = t + 20.0
					World.player.stats.add_buff(a, 10.0, {"attack": 0.75})
					World.float_text(World.player.global_position + Vector3(0, 2.2, 0), "Ancient Curse", Color(0.6, 0.4, 0.8), 36, World.player)
					if humanoid:
						humanoid.anim.play_shot("cast")
			"sun_strike":
				# Tomb Guardian: a Holy melee blow.
				if dist < float(data.reach) + 0.6:
					_cooldowns[a] = t + 8.0
					var r := stats.roll_damage_elem(World.player.stats, 50.0, "Holy")
					World.player.stats.take_damage(r.amount, r.crit, stats)
					World.float_text(global_position + Vector3(0, 2.4, 0), "Sun Strike", Color(1, 0.9, 0.4), 36, self)
					if humanoid:
						humanoid.anim.play_shot("strike")
			"sacred_ward":
				if stats.hp < stats.max_hp * 0.5 and not stats.has_buff(a):
					_cooldowns[a] = t + 25.0
					stats.add_buff(a, 10.0, {"defense": 1.5})
					World.float_text(global_position + Vector3(0, 2.4, 0), "Sacred Ward", Color(1, 0.9, 0.5), 36, self)
			"smoke_screen":
				if not _smoked and stats.hp < stats.max_hp * 0.7:
					_smoked = true
					World.add_smoke(global_position, 5.0, 9.0)
					World.float_text(global_position + Vector3(0, 2.0, 0), "Smoke Screen", Color(0.8, 0.8, 0.8), 36, self)


func _throw_stone() -> void:
	var p := World.player
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	ball.mesh = sm
	World.root.add_child(ball)
	var from := global_position + Vector3(0, 1.2, 0)
	ball.global_position = from
	var tw := ball.create_tween()
	tw.tween_property(ball, "global_position", p.global_position + Vector3(0, 1.2, 0), 0.45)
	tw.tween_callback(func():
		ball.queue_free()
		if not stats.dead and not p.stats.dead:
			_hit_player(30.0, "")
			p.stats.slow(4.0, 0.7))
	if humanoid:
		humanoid.anim.play_shot("attack1")


func _auto_attack() -> void:
	if data.has("ranged"):
		# Casters shoot a bolt instead of hitting (Frost Wisp: ice shard).
		var p := World.player
		Projectile.spell(global_position + Vector3(0, float(data.get("float", 1.0)), 0), p, String(data.get("element", "Ice")), func():
			if stats.dead or p.stats.dead:
				return
			var r := stats.roll_spell(p.stats, Rules.swing_power(stats.swing_time), String(data.get("element", "Ice")))
			p.stats.take_damage(r.amount, r.crit, stats))
		return
	var delay := _strike()
	if humanoid:
		var clip: String = ["attack1", "attack2", "attack3"][randi() % 3]
		humanoid.anim.play_shot(clip)
		delay = CharAnimator.impact(clip)
	_hit_later(delay, Rules.swing_power(stats.swing_time), "")


## A creature's blow: its attack clip, or the procedural lunge. Returns when it lands (s).
func _strike() -> float:
	if _canim:
		_canim.shot("attack")
		return _canim.impact("attack")
	_lunge = 1.0
	return 0.17                          # the lunge's furthest point


## A blow that lands `delay` s from now (at the swing's impact), if both are still standing
## and the hero is still in reach (else a whoosh).
func _hit_later(delay: float, power: float, label: String) -> void:
	get_tree().create_timer(delay, false).timeout.connect(func():
		var p := World.player
		if stats.dead or state != State.CHASE or p == null or p.stats.dead or stats.stunned():
			return
		if p.global_position.distance_to(global_position) > float(data.reach) + 2.5:
			Audio.sfx("miss", -8.0)
			return
		_hit_player(power, label))


func _hit_player(power: float, label: String) -> void:
	var p := World.player
	if p == null or p.stats.dead:
		return
	var r := stats.roll_damage(p.stats, power, label == "")
	p.stats.take_damage(r.amount, r.crit, stats)
	Audio.hit(hit_sound(), r.crit, -3.0, p.surface())


## What this enemy's blows sound like: a humanoid's weapon (fists: a club's thud), a beast's
## claws or bite.
## What a blow on this enemy lands on (Audio.hit): flesh by default (beasts; leather, hides
## and cloth), armor, bone, an insect's shell, or a spirit's body of light.
const SURFACES := {"hoplite": "metal", "tomb_guardian": "metal", "mummy": "bone",
	"spider": "chitin", "scorpion": "chitin", "scarab": "chitin", "crab": "chitin",
	"frost_wisp": "spirit", "ember_spirit": "spirit", "wind_spirit": "spirit"}


func surface() -> String:
	return String(SURFACES.get(kind, "flesh"))


func hit_sound() -> String:
	if humanoid:
		return String(data.get("weapon", "club"))
	return "claw" if kind in ["bear", "scorpion", "crab"] else "bite"


## Champion modifiers in a fight (Oldworld2 world.md 3.1).
func _champion_process(t: float, dist: float) -> void:
	match modifier:
		"Burning":
			# A fire aura: the hero takes Fire damage every 3 s within 5 m.
			if dist < 5.0 and t >= _aura_at:
				_aura_at = t + 3.0
				var r := stats.roll_spell(World.player.stats, 20.0, "Fire")
				World.player.stats.take_damage(r.amount, r.crit, stats)
				World.float_text(World.player.global_position + Vector3(0, 2.4, 0), "Burning", Color(1, 0.5, 0.2), 32, World.player)
		"Shielded":
			# A shield absorbing a quarter of the health, renewed every 30 s.
			if t >= _shield_at:
				_shield_at = t + 30.0
				stats.absorb = roundi(stats.max_hp * 0.25)
				World.float_text(global_position + Vector3(0, 2.6, 0), "Shield", Color(0.7, 0.85, 1.0), 36, self)


## Winged champions and flying creatures dodge half of all melee hits.
func is_flying() -> bool:
	return data.get("flying", false) or modifier == "Winged"


func _on_damaged(amount: int, crit: bool, source: Combatant) -> void:
	_swarm_count()
	if _sheep != null and _sheep.visible and amount > 0:
		end_polymorph()                  # any damage breaks it
	for cc in ["gouge", "sap"]:
		if amount > 0 and stats.buffs.has(cc):
			stats.buffs.erase(cc)            # so does any damage a Gouge or a Sap
			stats.stun_until = Combatant.now()
			World.float_text(global_position + Vector3(0, 2.0, 0), "%s broken" % String(cc).capitalize(), Color(0.85, 0.85, 0.85), 28, self)
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("DMG %d %s t=%.2f" % [amount, "white" if stats.last_hit_auto else "yellow", Combatant.now()])      # test
	_last_hurt = Combatant.now()
	if modifier == "Thorned" and source and source.body is Player and source.body.global_position.distance_to(global_position) < 4.0:
		# Thorns: 15% of melee damage goes back to the attacker.
		source.take_damage(maxi(1, amount * 15 / 100), false, stats)
	_flinch = 1.0
	World.float_text(global_position + Vector3(0, 1.8 * float(data.get("scale", 1.0)) if humanoid else 1.3, 0), str(amount), Color(1, 1, 1) if stats.last_hit_auto else Color(1, 0.86, 0.15), 70 if crit else 48, self, crit)     # (a crit: bigger and sticky, no "!")
	if state == State.IDLE:
		engage()
	if humanoid and randf() < 0.35:
		humanoid.anim.play_shot("hit")
	elif _canim and randf() < 0.5:
		_canim.shot("hit")


## A bat swarm: one bat per 1/COUNT of its health still flies (the last falls at 0 HP).
func _swarm_count() -> void:
	if _visual is BatSwarm:
		var f := float(stats.hp) / float(maxi(1, stats.max_hp))
		(_visual as BatSwarm).set_alive(0 if stats.dead or stats.hp <= 0 else ceili(f * BatSwarm.COUNT))


## A town guard struck it: its death gives the hero nothing (Villager guards). Its health bar
## turns grey to show it.
var guard_hit := false
var guard_foe: Node3D             ## the guard it fights instead of the hero (Villager), or null


func turn_on_guard(g: Node3D) -> void:
	guard_foe = g
	if state == State.IDLE:
		state = State.CHASE


## Still fighting that guard: he's there and still after it.
func _fighting_guard() -> bool:
	if guard_foe == null:
		return false
	if not is_instance_valid(guard_foe) or guard_foe.get("_foe") != self:
		guard_foe = null
		return false
	return true


## The nameplate bar's colour: yellow for creatures that only defend themselves, orange for
## champions, red for the hostile; grey once the guards have struck it.
func plate_color() -> Color:
	if guard_hit:
		return Color(0.5, 0.5, 0.5)
	if rank == "boss":
		return Color(0.62, 0.12, 0.42)
	return Color(0.85, 0.7, 0.1) if data.behavior == "defensive" else (Color(0.9, 0.42, 0.06) if champion != "" or rank != "" else Color(0.8, 0.1, 0.07))


func mark_guard_hit() -> void:
	if guard_hit:
		return
	guard_hit = true
	if _plate_bar:
		_plate_bar.set_instance_shader_parameter("color", Color(0.5, 0.5, 0.5))


func _clear_guard_hit() -> void:
	if guard_hit:
		guard_hit = false
		if _plate_bar:
			_plate_bar.set_instance_shader_parameter("color", plate_color())


func _on_died(killer: Combatant) -> void:
	state = State.DEAD
	if humanoid:
		humanoid.set_panic(false)
	_swarm_count()
	_base_scale = _model.scale
	_died_at = Combatant.now()
	nameplate.visible = false
	collision_layer = 0
	if humanoid:
		humanoid.anim.set_move("death")
	if _canim:
		_canim.die()
	if killer and killer.body is Player and not guard_hit:
		(killer.body as Player).on_kill(self)
	elif guard_hit:
		World.float_text(global_position + Vector3(0, 2.0, 0), "Guards' kill", Color(0.7, 0.7, 0.7), 32, self)


const PARK_DIST := 155.0          ## m: beyond this an idle or dead enemy's model is parked
var _parked := false


var _wander_check := 0.0
var _wander_from := Vector3.ZERO
const WANDER_R := 8.0             ## m round home an idle monster strolls to
const BOSS_WANDER_R := 2.5        ## a dungeon boss stays in his chamber


## Where an idle monster strolls next: somewhere round its home. In a dungeon only a spot in
## the open, a metre off the walls, with the straight way there clear (it walked into the rock
## and stuck); none found: it stays.
func _wander_spot() -> Vector3:
	var r := BOSS_WANDER_R if rank == "boss" else WANDER_R
	var dg: Dungeon = World.dungeon
	for tries in (8 if dg else 1):
		var to := home + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
		if dg == null:
			return to
		var a: Vector3 = dg.to_local(global_position)
		var b: Vector3 = dg.to_local(to)
		var steps := maxi(2, ceili(Vector2(b.x - a.x, b.z - a.z).length()))
		var clear := true
		for k in range(1, steps + 1):
			var q := a.lerp(b, float(k) / steps)
			if dg.sdf(Vector2(q.x, q.z)) > -1.0:
				clear = false
				break
		if clear:
			return to
	return global_position


func _park_check() -> void:
	var pl := World.player
	if pl == null or _model == null:
		return
	var d := Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z).length()
	var park := d > PARK_DIST + (0.0 if _parked else 10.0) and state in [State.IDLE, State.DEAD] \
			and (state != State.DEAD or Combatant.now() - _died_at > 3.0)
	if park == _parked:
		return
	_parked = park
	_model.process_mode = Node.PROCESS_MODE_DISABLED if park else Node.PROCESS_MODE_INHERIT
	_model.visible = not park


func _dead_process(t: float) -> void:
	var since := t - _died_at
	# Lying on a hill: the body tilted with the slope (upright, its downhill side hung in the air).
	if since < 2.0 and data.get("float", 0.0) == 0.0:
		var r: float = clampf(float(data.radius) * 1.6, 0.6, 1.4)
		var want := World.tilt_to(World.ground_normal(global_position.x, global_position.z, r), rotation.y)
		var k := clampf(since / 0.6, 0.0, 1.0)
		rotation.x = want.x * k
		rotation.z = want.y * k
	var fl: float = data.get("float", 0.0)
	if _visual is BatSwarm:
		pass                                   # the bats fall one by one (BatSwarm)
	elif _visual and fl > 0.0:
		# Flying creatures drop out of the air, tumbling, and land on their side. Bats lie there
		# like any corpse; spirits and wisps (no body) then shrink away.
		var fall := clampf(since / 0.7, 0.0, 1.0)
		_visual.position.y = lerpf(fl, 0.15, fall * fall)
		_visual.rotation.x = fall * 1.3
		_model.rotation.z = lerpf(0.0, PI / 2, fall)
		if not data.get("flying", false):
			var gone := clampf((since - 2.0) / 1.2, 0.0, 1.0)
			_model.scale = _base_scale * maxf(0.001, 1.0 - gone)
	elif _visual and _canim == null and since < 1.0:
		# Creatures: the blow jerks the head up and the body hops, then the legs give and it
		# drops onto its side (falling faster and faster), bounces once and lies still.
		var side := 1.0 if (get_instance_id() % 2) == 0 else -1.0
		var r := clampf(since / 0.14, 0.0, 1.0)
		var f := clampf((since - 0.1) / 0.36, 0.0, 1.0)
		var b := clampf((since - 0.46) / 0.3, 0.0, 1.0)
		var bounce := sin(b * PI) * (1.0 - b) * 0.22
		_model.rotation.z = side * (PI / 2 * f * f - bounce)
		_model.rotation.x = -0.35 * sin(r * PI)
		_model.position.y = 0.1 * sin(r * PI) + 0.15 * f * f + bounce * 0.15
	# Corpses lie until the hero looks away (never vanishing in sight), then go.
	if visible and since > CORPSE and not _in_view(global_position):
		visible = false
	if since > RESPAWN and not no_respawn and World.player.global_position.distance_to(home) > 60.0 and not _in_view(home):
		_respawn()


## Whether p could be on screen: in the camera's view and not too far off (behind hills counts
## as seen, which is the safe side).
static func _in_view(p: Vector3) -> bool:
	var cam := World.player.get_viewport().get_camera_3d() if World.player else null
	if cam == null:
		return false
	if cam.global_position.distance_to(p) > 150.0:
		return false
	# A little margin around the frustum: a body at the screen's edge still counts.
	var up := Vector3(0, 1.0, 0)
	return cam.is_position_in_frustum(p) or cam.is_position_in_frustum(p + up) or cam.is_position_in_frustum(p + cam.global_basis.x * 2.0) or cam.is_position_in_frustum(p - cam.global_basis.x * 2.0)


func _process(dt: float) -> void:
	if _canim:
		_canim.tick(dt, global_position)


func _respawn() -> void:
	stats.revive()
	rotation.x = 0.0
	rotation.z = 0.0
	_clear_guard_hit()
	state = State.IDLE
	visible = true
	collision_layer = 2
	global_position = home + Vector3(0, 0.5, 0)
	_model.rotation = Vector3.ZERO
	_model.position = Vector3.ZERO
	if _visual:
		_model.scale = _base_scale
		_visual.rotation.x = 0.0
	if _visual is BatSwarm:
		(_visual as BatSwarm).reset()
	_howled = false
	_smoked = false
	if humanoid:
		humanoid.anim.set_move("idle")
	if _canim:
		_canim.reset()


func _animate(dt: float, speed: float) -> void:
	_lunge = maxf(0.0, _lunge - dt * 3.0)
	_flinch = maxf(0.0, _flinch - dt * 5.0)
	# Sapped: knocked senseless, swaying slowly from side to side (each in its own time), the
	# arms hanging in the idle pose; upright again when it wears off.
	var sapped := stats.buffs.has("sap") and not stats.dead
	if sapped or absf(_model.rotation.z) > 0.002:
		var sway := sin(Combatant.now() * 1.7 + float(get_instance_id() % 97)) * 0.1 if sapped else 0.0
		_model.rotation.z = lerpf(_model.rotation.z, sway, 1.0 - exp(-5.0 * dt))
		if humanoid and sapped:
			humanoid.anim.set_move("idle", 0.6)
			return
	if humanoid:
		var st := "idle"
		var rate := 1.0
		if speed > 2.2:
			st = "run"
			rate = speed / float(CharAnimator.CLIP_SPEED.run)
		elif speed > 0.1:
			st = "walk"
			rate = speed / float(CharAnimator.CLIP_SPEED.walk)
		else:
			# Turning on the spot (facing the hero): shuffling steps.
			var turn := absf(angle_difference(_last_yaw, rotation.y)) / maxf(dt, 0.001)
			if turn > 0.8:
				st = "walk"
				rate = clampf(turn / 3.0, 0.4, 1.0) * 0.9
		_last_yaw = rotation.y
		if st == "idle" and state == State.CHASE:
			st = "ready"          # fighting: the combat stance
		humanoid.anim.set_move(st, rate)
		return
	if _canim:
		# Rigged creature: its clips. Turning on the spot (facing the hero) walks slowly.
		var turn := absf(angle_difference(_last_yaw, rotation.y)) / maxf(dt, 0.001)
		_last_yaw = rotation.y
		_canim.move(speed if speed > 0.1 or turn < 0.8 else 0.6)
		return
	# Creatures: a trot bob while moving, a lunge forward when biting, a flinch when hit.
	_phase += dt * speed * 2.2
	var moving := speed > 0.1
	var fl: float = data.get("float", 0.0)
	if fl > 0.0:
		_swarm_count()                  # healing (out of combat) brings fallen bats back up
		_phase += dt * 2.0
		_visual.position.y = fl + sin(_phase) * 0.2
		_visual.rotation.y = PI + sin(_phase * 0.5) * 0.4
		return
	_visual.position.y = (absf(sin(_phase)) * 0.06) if moving else 0.0
	_visual.rotation.x = (sin(_phase * 2.0) * 0.04) if moving else 0.0
	_visual.position.z = -sin(_lunge * PI) * 0.45 + _flinch * 0.12
