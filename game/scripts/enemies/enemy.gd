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
var leash := LEASH               ## m from home (a farm's raiders follow much farther: Farm)
var leash_grace := LEASH_GRACE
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
var _breath_until := 0.0     ## a dragon breathing (DragonBreath): it stands, turning slowly after the hero
var _charge_dir := Vector3.ZERO
var _charge_hit := false
var _howled := false
var _phase := 0.0
var _lunge := 0.0
var _flinch := 0.0
var _last_hurt := 0.0
var _sleep := 0
var _locked := {}            ## school (element) -> until when it can't cast it (interrupt)
var champion := ""           ## the name of a champion, "" for ordinary enemies
var rank := ""               ## dungeons (design/dungeons.md): "champion" (unnamed, champion strength) or "boss"
var look_n := 0              ## which of its kind's looks (EnemyData "mh_look", a list: the pirates)
var no_respawn := false      ## dungeon monsters stay dead (the dungeon is built anew on the next visit)
var modifier := ""           ## champions: Burning, Swift, Shielded, Thorned or Winged
var champion_slot := -1      ## a zone's champion: its place among them (Spawner.CHAMPIONS; Quests.champion_gen)
var _aura_at := 0.0
var _steer_dir := Vector3.ZERO   ## the way around an obstacle chosen last (Vector3.ZERO: none)
var _steer_side := 0             ## which side it goes around (1 left, -1 right), kept a while
var _side_until := 0.0
var _steer_frame := 0
var _progress_at := 0.0          ## stuck check: where it was, and when
var _progress_pos := Vector3.ZERO
var _detour_until := 0.0
var _steer_goal := Vector3.INF   ## where it is going this frame (the hero, home), for LocalPath
var _path := PackedVector3Array() ## the way round obstacles found (LocalPath.find), next point first
var _path_goal := Vector3.ZERO
var _path_next := 0.0            ## no new search before then
var _path_check := 0.0           ## when to look again whether the straight way is free
var _steer_last := 0.0            ## when it last steered (moving): a pause restarts the stuck check
var _shield_at := 0.0


## champion_name: a named champion of this kind (design/world.md, 7): 3.5× health, +15%
## Attack and Defense, bigger, always drops gear.
func setup(p_kind: String, level: int, pos: Vector3, champion_name := "", p_modifier := "", p_rank := "") -> void:
	kind = p_kind
	rank = p_rank
	data = EnemyData.get_kind(kind)
	if look_n == 0 and data.get("mh_look") is Array:
		look_n = posmod(hash(Vector2i(roundi(pos.x * 10.0), roundi(pos.z * 10.0))), (data.mh_look as Array).size())     # (its spot decides: the same one looks the same again)
	home = pos
	champion = champion_name
	modifier = p_modifier
	stats = Combatant.new()
	stats.name = "Stats"
	stats.display_name = data.name if champion == "" else champion
	stats.tier = rank if rank != "" else (data.tier if champion == "" else "champion")
	stats.diminishing = rank == "boss"           # (dungeon bosses and kings: diminishing returns on crowd control)
	stats.swing_time = data.swing
	if data.has("spell_k"):
		# Spells know no rank by themselves (blows do: roll_damage); a kind that lives by them gets it here.
		stats.spell_mult = float(data.spell_k) * float(Rules.TIER_DAMAGE.get(stats.tier, 1.0))
	if rank == "boss":
		stats.damage_bonus = float(data.get("boss_damage", 1.0))      # (all he deals: the necromancer bosses')
	stats.base_crit = data.get("crit", 0.05)
	stats.crit_chance = stats.base_crit
	stats.dodge_chance = data.get("dodge", 0.05)    # slow or bodiless kinds: 0 (enemy_data)
	var strong := champion != "" or rank != ""
	var m := (1.25 if rank == "boss" else 1.15) if strong else 1.0
	var hp_k := (6.5 if rank == "boss" else 3.5) if strong else 1.0     # (champions: 2.5, +40%)
	if stats.tier == "elite":
		hp_k *= 1.4                                # (elites: +40%)
	hp_k *= float(data.get("hp_k", 1.0))       # (a dragon: twice a boss's)
	stats.setup(level, {"hp": float(data.hp) * hp_k, "attack": float(data.attack) * m, "defense": float(data.defense) * m, "resistance": float(data.get("resistance", 8)) * m, "magic": float(data.get("magic", 4)) * m,
		"mana": _mana_pool()})
	if modifier == "Swift":
		stats.swing_time *= 0.75
	stats.types = data.get("types", ["Physical"])
	stats.affinities = stats.types
	stats.body = self
	add_child(stats)
	stats.died.connect(_on_died)
	stats.damaged.connect(_on_damaged)
	stats.dot_ended.connect(_on_dot_ended)


var _prepared := false
var _queued := false
const PREPARE_DIST := 170.0      ## m: within this the enemy gets its model (and starts acting)
static var _wait: Array = []     ## enemies come near, waiting for their model (prepare_some)


func _ready() -> void:
	if not _prepared:
		visible = false             # a placeholder until the hero comes near (prepare)
		collision_layer = 0
		set_physics_process(false)
		_unmade.append(self)


static var _unmade: Array = []     ## placeholders: no model yet
static var _look := 0              ## the next one of them to look at


## The placeholders the hero has come near wait in line for their model (prepare_some): a 15th of
## them looked at a frame. (Each looked for itself in _physics_process: with the two or more zones
## round the hero, over a thousand of them, 1-2 ms of every physics step went into asking.)
static func look_near() -> void:
	if World.player == null:
		return
	var vp := World.view_pos()
	for k in ceili(_unmade.size() / 15.0):
		if _unmade.is_empty():
			return
		_look = _look % _unmade.size()
		var e = _unmade[_look]
		var gone: bool = not is_instance_valid(e) or e._prepared or e._queued
		if not gone and e.is_inside_tree() and vp.distance_to(e.global_position) < PREPARE_DIST:
			e._queued = true
			_wait.append(e)
			gone = true
		if gone:
			_unmade[_look] = _unmade[-1]
			_unmade.pop_back()
		else:
			_look += 1


## Builds waiting enemies' models, nearest first, `budget_ms` worth per frame (ZoneManager).
## Zones hold hundreds of enemies; building all of them (model, animation tree, ~26 ms each)
## took 8 s per zone and their animation cost frames far away, so only those within
## PREPARE_DIST of the hero are built.
static func prepare_some(budget_ms: float) -> void:
	if _wait.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	# Enemies of a zone unloaded meanwhile are freed: out of the queue first (sorting and
	# keeping freed objects about was one suspect of a crash, 0.29).
	var live: Array = []
	for e in _wait:
		if is_instance_valid(e):
			live.append(e)
	_wait = live
	if World.player:
		var vp := World.view_pos()
		_wait.sort_custom(func(a, b): return not is_instance_valid(b) or (is_instance_valid(a) and a.global_position.distance_squared_to(vp) < b.global_position.distance_squared_to(vp)))
	while not _wait.is_empty() and (Time.get_ticks_usec() - t0) / 1000.0 < budget_ms:
		var e = _wait.pop_front()
		if is_instance_valid(e) and e.is_inside_tree() and not e._prepared:
			e.prepare()
			e.visible = true


## Builds the enemy's nodes (collision, model, nameplate); needs no scene tree.
func prepare() -> void:
	_prepared = true
	set_physics_process(true)
	BlobShadow.attach(self, float(data.radius) * 1.4 * float(data.get("scale", 1.0)) * (1.2 if champion != "" else 1.0))
	collision_layer = 2      # enemies (picking); they don't block the hero or each other
	collision_mask = 1 | Terrain.BORDER_LAYER | Terrain.FOE_LAYER | Terrain.LOW_LAYER       # terrain and trees; the zone's border; gravestones
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = data.radius
	cap.height = 1.6 * data.get("scale", 1.0) if String(data.model).begins_with("humanoid") else 1.0
	col.shape = cap
	col.position.y = cap.height / 2
	add_child(col)
	floor_max_angle = deg_to_rad(50)
	safe_margin = World.BODY_MARGIN
	_model = Node3D.new()
	add_child(_model)
	var m: String = data.model
	if data.get("swarm", false):
		# A swarm of small animated bats (built in code), its health counted in bats.
		_visual = BatSwarm.new()
		_model.add_child(_visual)
	elif m == "serpent" or m == "serpent:sand":
		# A long snake built in code that slithers straight (Serpent): the cobra, and the sand
		# snake in pale sand colours without a hood (the generated ones were all coiled up).
		var sn := Serpent.new()
		if m == "serpent:sand":
			sn.band = Color(0.74, 0.6, 0.38)
			sn.dark_band = Color(0.5, 0.36, 0.2)
			sn.belly = Color(0.88, 0.8, 0.62)
			sn.hooded = false
			sn.pattern = 1                 # (dark saddles edged pale, spots down its flanks)
			sn.slit = true
			sn.rear_height = 0.12
		_visual = sn
		_visual.rotation.y = PI          # (built facing +Z like the generated creatures)
		_visual.scale = Vector3.ONE * (1.4 if m == "serpent" else 1.1)    # (a giant cobra: the old model stood 1.5 m tall reared up)
		_model.add_child(_visual)
	elif m == "worm":
		_visual = WormBody.new()           # (Sandworm moves it)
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
		if EnemyData.TALES.has(kind):
			# (a story's beast of a known kind: bigger, in another colour)
			_model.scale = Vector3.ONE * float(data.get("scale", 1.0))
			if data.has("tint"):
				for mi: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
					for i in mi.mesh.get_surface_count():
						var sm := mi.get_active_material(i)
						if sm is BaseMaterial3D:
							var tm: BaseMaterial3D = sm.duplicate()
							tm.albedo_color *= data.tint as Color
							mi.set_surface_override_material(i, tm)
	else:
		humanoid = Humanoid.new()
		_model.add_child(humanoid)
		humanoid.build(_humanoid_cfg(m.trim_prefix("humanoid:")))
		if data.has("crown"):
			var cr: Dictionary = data.crown
			humanoid.attach_node("Head", Crown.make(cr), cr.get("at", Vector3(0, 0.17, 0)), Vector3(-float(cr.get("tilt", 8.0)), 0, 0))
		if data.get("fire_body", false):
			_fire_body()
		if data.get("djinn", false):
			_djinn_body()
		if data.get("statue", false):
			# The statue's club and shield of the same marble.
			var stone := StandardMaterial3D.new()
			stone.albedo_color = Color(0.7, 0.69, 0.67)
			stone.roughness = 0.9
			for k in humanoid._held:
				for mi: MeshInstance3D in (humanoid._held[k] as Node).find_children("*", "MeshInstance3D", true, false):
					mi.material_override = stone
		# build: a stockier (or slimmer) body than the shared skeleton's: x wide, y tall, z deep.
		_model.scale = Vector3.ONE * float(data.get("scale", 1.0)) * (data.get("build", Vector3.ONE) as Vector3)
	nameplate = Node3D.new()
	nameplate.position.y = (2.1 if humanoid else 1.6) * float(data.get("scale", 1.0))
	if data.get("djinn", false):
		nameplate.position.y += DJINN_HOVER * float(data.get("scale", 1.0))      # (hovering)
	if not humanoid and _visual and float(data.get("float", 0.0)) <= 0.0 and _visual_top() > 2.0:
		nameplate.position.y = _visual_top() + 0.3          # (a giant: over his head, not his knees)
	if float(data.get("float", 0.0)) > 0.0 and not humanoid and _visual:
		# Floating creatures (wisps, spirits, bats) hover at `float` m (bobbing 0.2): the plate
		# over the top of their own model there (a tall wind spirit's went through its middle).
		nameplate.position.y = float(data.float) + _visual_top() * _model.scale.y + 0.2
	_plate_name = Label3D.new()
	_plate_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_plate_name.font_size = 29
	_plate_name.outline_size = 7
	_plate_name.pixel_size = 0.005
	_plate_name.no_depth_test = true
	_plate_name.render_priority = 5
	_plate_name.outline_render_priority = 4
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
		_plate_mat.render_priority = 2         # (over light lying on the ground: Consecration, BodyAura)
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
	if stats.max_mana > 0.0:
		# A caster: its mana under the health, and under that the spell it is casting.
		_mana_bar = _plate_quad(Vector2(bar.x, MANA_H), -(bar.y + MANA_H) * 0.5 + 0.022, Color(0.16, 0.38, 0.95))
		var cast_y := -bar.y * 0.5 - MANA_H - CAST_H * 0.5 + 0.03
		_cast_bar = _plate_quad(Vector2(bar.x, CAST_H), cast_y, CAST_COLOR)
		_cast_bar.visible = false
		_cast_label = _plate_name.duplicate()
		_cast_label.modulate = Color.WHITE
		_cast_label.font_size = 23
		_cast_label.outline_size = 6
		_cast_label.offset.y = cast_y / _cast_label.pixel_size
		_cast_label.visible = false
		nameplate.add_child(_cast_label)
	_debuff_row = Node3D.new()
	_debuff_row.position.y = 0.28
	nameplate.add_child(_debuff_row)
	nameplate.visible = false
	add_child(nameplate)
	_plate_y0 = nameplate.position.y
	for gi in _model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).visibility_range_end = 140.0
	_wander_at = Combatant.now() + randf_range(3, 12)
	rotation.y = randf() * TAU


## The top of the creature's model (its meshes, in the visual's own space, the visual's own
## offset left out): how tall it is.
## Long four-legged creatures (wolves, boars, bears, spiders...) lean with the slope under them,
## along the body and sideways: level, the legs on one side hung in the air on a hillside. Only those
## longer than tall (humanoids and tall things stand upright); flyers and serpents have their own.
## The ground taken at the nose and the tail and under both flanks, the lean eased in.
var _body_len := -1.0        ## m along its facing, as scaled (0: not a leaner)
var _body_wid := 0.0
var _roll := 0.0             ## the sideways lean (_animate adds the sway of a sapped one)


func _slope_pitch(dt: float) -> void:
	if _body_len < 0.0:
		_body_len = 0.0
		if not humanoid and _visual and not (_visual is Serpent) and float(data.get("float", 0.0)) == 0.0:
			var bb := _visual_bounds()
			if bb.size.z > bb.size.y * 1.15:
				_body_len = bb.size.z * _model.scale.z
				_body_wid = bb.size.x * _model.scale.x
	if _body_len <= 0.0:
		return
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var half := _body_len * 0.45
	var p := global_position
	var hf := World.height_at(p.x + fwd.x * half, p.z + fwd.z * half)
	var hb := World.height_at(p.x - fwd.x * half, p.z - fwd.z * half)
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var side := maxf(_body_wid * 0.45, 0.35)          # (narrow ones: not every bump between the feet)
	var hr := World.height_at(p.x + right.x * side, p.z + right.z * side)
	var hl := World.height_at(p.x - right.x * side, p.z - right.z * side)
	var n := Vector3((hl - hr) / (side * 2.0), 1.0, (hf - hb) / (half * 2.0)).normalized()
	var want := World.tilt_to(n, 0.0)
	var k := 1.0 - exp(-8.0 * dt)
	_model.rotation.x = lerpf(_model.rotation.x, want.x, k)
	_roll = lerpf(_roll, want.y, k)
	# Set down on the ground: the round collision shape rides up on a slope (20 cm on a steep one).
	# Not where something else carries it (a bridge, a floor over the terrain), nor in the air.
	if Combatant.now() < _rising_until:
		return                           # (climbing out of the ground)
	var gap := (hf + hb + hr + hl) * 0.25 - p.y
	_model.position.y = lerpf(_model.position.y, gap if is_on_floor() and absf(gap) < 0.35 else 0.0, k)


## The creature model's bounds in _model's space (unscaled by it).
func _visual_bounds() -> AABB:
	var out := AABB()
	var first := true
	for mi: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var xf := mi.transform
		var n := mi.get_parent()
		var loose := mi.top_level              # (a swarm's fallen bat: its place is the world's, not the swarm's)
		while n != _visual and n is Node3D:
			loose = loose or (n as Node3D).top_level
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		if loose:
			continue
		var b := _visual.transform * xf * mi.mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


## Where spells aim at it (Drain Life's ray): in the upper part of its body, not the very top
## (about 70% of its height: a humanoid's chest, a beast's back and shoulders), with its size.
var _aim_h := -1.0


func aim_point() -> Vector3:
	if _aim_h < 0.0:
		if humanoid:
			_aim_h = 1.85 * 0.7 * _model.scale.y
		elif _visual:
			_aim_h = _visual_top() * 0.7 * _model.scale.y + float(data.get("float", 0.0)) * _model.scale.y
		else:
			return global_position + Vector3(0, 0.8, 0)
	return _model.global_position + Vector3(0, _aim_h, 0)


## Where combat text over it starts (World.text_point): just over its name plate, whatever
## its height (a giant's, a floating spirit's), not in it or under it.
const TEXT_OVER_PLATE := 0.3
func text_point() -> Vector3:
	if nameplate:
		return nameplate.global_position + Vector3(0, TEXT_OVER_PLATE, 0)
	return global_position + Vector3(0, 2.0, 0)


## Where its head is, for effects on the mind (Mind Pain, Mind Blast, Mind Flay): a humanoid's
## head; on a creature near the top and toward its front (a beast's head, not its back).
func head_point() -> Vector3:
	var a := aim_point()
	if humanoid:
		return a + Vector3(0, 1.85 * 0.22 * _model.scale.y, 0)
	var top := (a.y - _model.global_position.y) / 0.7
	return a + Vector3(0, top * 0.15, 0) - global_basis.z * float(data.get("radius", 0.5)) * 0.6


func _visual_top() -> float:
	var top := 0.6
	var first := true
	for mi: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var xf := mi.transform
		var n := mi.get_parent()
		var loose := mi.top_level              # (a swarm's fallen bat: its place is the world's, not the swarm's)
		while n != _visual and n is Node3D:
			loose = loose or (n as Node3D).top_level
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		if loose:
			continue
		var b := Transform3D(_visual.transform.basis, Vector3.ZERO) * xf * mi.mesh.get_aabb()
		top = b.end.y if first else maxf(top, b.end.y)
		first = false
	return top


const FURRED := ["wolf", "direwolf", "snowwolf", "bear", "boar", "bats", "spider"]
const HAIRY := ["wolf", "direwolf", "snowwolf", "bear", "boar"]     ## shaders/fur


## The generated models come with a metal map (metallic 1.0): fur and hide then shine like
## steel in the moonlight. Creatures are never metal; furred ones are fully rough (matte).
## Once per mesh (the materials are shared by all its instances): marked on the mesh itself,
## not remembered by the file: once no instance was left the model was freed, loaded again
## glossy, and a path "done" skipped it (dire wolves shone at night after a zone change).
## Spirits: see-through bodies of light in their element's colour (shaders/ghost).
## (The wisp a deeper blue and denser: pale blue on snow was hardly there.) Glow colour, core alpha.
const GHOSTS := {"wisp": [Color(0.25, 0.5, 1.0), 0.55], "ember": [Color(1.0, 0.45, 0.12), 0.3], "windspirit": [Color(0.62, 0.95, 0.95), 0.3]}


static func _matte(n: Node, path: String) -> void:
	var kind := path.get_file().get_basename().trim_suffix("_rig")
	if GHOSTS.has(kind):
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or mi.mesh.has_meta("matte"):
				continue
			mi.mesh.set_meta("matte", true)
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
		if mi.mesh == null or mi.mesh.has_meta("matte"):
			continue
		mi.mesh.set_meta("matte", true)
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
const CC := ["polymorph", "fear", "gouge", "sap"]      ## (and what auras() marks "cc": a stun, with its ability's icon)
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
			(cc if a.get("cc", false) or String(a.id) in CC else small).append(a)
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
		m.render_priority = 6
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
	duration = stats.diminish("incap", duration, "Polymorph")
	if duration <= 0.0:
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
	seconds = stats.diminish("fear", seconds, "Fear")
	if seconds <= 0.0:
		engage()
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
	seconds = stats.diminish("incap", seconds, "Gouge")
	if seconds <= 0.0:
		engage()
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
	seconds = stats.diminish("incap", seconds, "Sap")
	if seconds <= 0.0:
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
		elif World.dungeon:
			# Below: only along open floor (the route grid's), so the fear doesn't drive it in
			# behind a coffin or a cross, where it stuck once the fear was over.
			for k in 8:
				var d := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
				if World.dungeon.open_way(global_position, global_position + d * 3.0):
					_fear_dir = d
					break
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


## A new champion in this one's place (its bounty handed in: Quests.sync_champion): the name.
func rename_champion(n: String) -> void:
	champion = n
	stats.display_name = n
	if _plate_name:
		_plate_name.text = plate_name()


## Back soon (a new champion here after its bounty): its respawn time already past, so it rises
## as soon as the hero is away and not looking (_dead_process).
func respawn_soon() -> void:
	if stats.dead:
		_died_at = minf(_died_at, Combatant.now() - RESPAWN - 1.0)


## A farm's pig's own name (Spawner, Farm: "Herbert"): its nameplate and target frame.
var pet_name := ""
var farm_i := -1                  ## a farm's pig: the farm's index in its zone (Zone.farms)


func set_pet_name(n: String) -> void:
	pet_name = n
	stats.display_name = n if n != "" else String(data.name)
	if _plate_name:
		_plate_name.text = plate_name()


func plate_name() -> String:
	if pet_name != "":
		return pet_name
	if pet_of:
		return "%s  (Pet)" % data.name
	if rank == "boss":
		return "%s  (%s Boss)" % [champion, modifier] if modifier != "" else "%s  (Boss)" % champion
	if rank == "champion":
		return data.name + "  (Champion)"
	if champion != "":
		return "%s  (%s Champion)" % [champion, modifier] if modifier != "" else "%s  (Champion)" % champion
	return data.name + ("  (Elite)" if data.tier == "elite" else "")


## A weapon's model: assets/weapons, the sword the warrior's own.
static func _weapon_path(w: String) -> String:
	return "res://assets/characters/warrior/sword.glb" if w == "sword" else "res://assets/weapons/%s.glb" % w


## The shield's model: `shield` true for the round one, or a model's path.
func _shield_path() -> String:
	var sh: Variant = data.get("shield", false)
	return String(sh) if sh is String and ResourceLoader.exists(String(sh)) else "res://assets/weapons/shield.glb"


func _humanoid_cfg(outfit: String) -> Dictionary:
	if data.has("mh_look"):
		# Dressed on the MakeHuman body like the heroes (the baked outfit's head came out smeared).
		var ml: Dictionary = ((data.mh_look[look_n % (data.mh_look as Array).size()] if data.mh_look is Array else data.mh_look) as Dictionary).duplicate()
		var wp := _weapon_path(String(data.get("weapon", "")))
		if data.has("weapon") and ResourceLoader.exists(wp):
			ml["weapon"] = wp
		if data.get("shield", false):
			ml["shield"] = _shield_path()
		if data.get("bow", false):
			ml["bow"] = "res://assets/weapons/bow.glb"
		if data.has("head_model"):
			ml["head_model"] = data.head_model
		return ml
	var dir := "res://assets/characters/%s/" % outfit
	var cfg := {"pick": [1, 1, 1, 1, 1], "outfit": dir + outfit}
	if not ResourceLoader.exists(dir + outfit + "_color.png"):
		# No outfit generated yet: the base body, tinted.
		cfg.pick = [0, 0, 0, 0, 0]
		cfg.tint_a = data.get("tint", Color(0.55, 0.75, 0.45) if outfit == "goblin" else Color(0.7, 0.6, 0.55))
	var w := _weapon_path(String(data.get("weapon", "dagger")))
	if data.has("weapon") and ResourceLoader.exists(w):
		cfg.weapon = w
	if data.get("shield", false):
		cfg.shield = _shield_path()
	if data.get("bow", false):
		cfg.bow = "res://assets/weapons/bow.glb"
	for k in ["tatter", "skin", "legs", "head_size", "head_egg", "ears", "build", "fur", "fur_color", "skin_hands", "head_tint", "head_model", "head_metal", "bones"]:
		if data.has(k):
			cfg[k] = data[k]
	if data.has("head_tint"):
		cfg.pick = [0] + Array(cfg.pick).slice(1)     # the base body's face, recoloured
	return cfg


func _physics_process(dt: float) -> void:
	if not _prepared:
		return                      # (no model yet: look_near)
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
	_steer_goal = Vector3.INF
	if not _cast.is_empty():
		_check_cast(t)
	if humanoid and _mana_bar:
		humanoid.anim.set_cast(not _cast.is_empty(), dt, _gesture_loop())
	var p := World.player
	var to_player := (p.global_position - global_position) if p else Vector3.ZERO
	var dist := Vector2(to_player.x, to_player.z).length()
	# Far away and idle: sleep (no physics), check again now and then.
	if state == State.IDLE and dist > 70.0 and (p == null or p.eye == null or World.view_pos().distance_to(global_position) > 70.0):
		_sleep += 1
		if _sleep % 15 != 0:
			return
	_sleep = 0
	# Idle some way off: every second step, twice as far.
	var stride := 1.0
	if state == State.IDLE and dist > 32.0 and World.view_pos().distance_to(global_position) > 32.0 and World.dungeon == null:
		if (Engine.get_physics_frames() + get_instance_id()) % 2 == 0:
			return
		stride = 2.0
		dt *= 2.0
	if commander != null:
		_command_check(t)
	if _sheep != null and _sheep.visible:
		_sheep_process(dt, t)
		return
	if humanoid and humanoid.panicking != is_feared():
		humanoid.set_panic(is_feared())
	if pet_of and state != State.CHASE:
		state = State.CHASE                       # (a pet is always at its hunter's side: no idling, no going home)
	var want := Vector3.ZERO
	var speed := 0.0
	match state:
		State.IDLE:
			if stats.stunned():
				_wander_to = global_position     # sapped: stands, notices no one
			elif p and not p.stats.dead and _aggro_radius() > 0.0 and dist < _aggro_radius() \
					and (World.dungeon == null or _sees_player(t)):
				engage()                        # (in a dungeon only seen: not through the rock to the next corridor)
			elif not patrol.is_empty():
				# A patrol: to one end, a short look round, back to the other.
				var goal: Vector3 = patrol[_patrol_i]
				if Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < 0.9:
					if _patrol_wait <= 0.0:
						_patrol_wait = t + randf_range(2.0, 4.0)
					elif t > _patrol_wait:
						_patrol_wait = 0.0
						_patrol_i = 1 - _patrol_i
				_wander_to = patrol[_patrol_i]
				if t > _wander_check:
					# No headway (a crate, a boulder in the way): back the other way.
					if global_position.distance_to(_wander_from) < 0.3 and _patrol_wait <= 0.0:
						_patrol_i = 1 - _patrol_i
						_wander_to = patrol[_patrol_i]
					_wander_check = t + 1.5
					_wander_from = global_position
			elif t > _wander_at:
				_wander_at = t + randf_range(6, 16)
				_wander_to = _wander_spot()
				_wander_check = t + 1.5
				_wander_from = global_position
			var w := _wander_to - global_position
			w.y = 0
			if _wander_to != Vector3.ZERO and w.length() > 0.8:
				want = w.normalized()
				speed = 1.6 if t > _run_until else float(data.speed) * 0.9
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
			elif controller != null:
				# Mind Control (priest): it fights for him (_mc_move).
				var mv := _mc_move(dt, t)
				want = mv[0]
				speed = mv[1]
			elif commander != null:
				# Dark Command (priest): it goes for one of its own (_command_move).
				var cv := _command_move(dt, t)
				want = cv[0]
				speed = cv[1]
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
						_swing_at = t + stats.swing_time / maxf(stats.buff_mult("attack_speed"), 0.1)
						var lands := _strike()
						if guard_foe is Imp or guard_foe is Totem:
							# An imp or a totem has health: the blow lands on it.
							var imp: Node3D = guard_foe
							get_tree().create_timer(lands, false).timeout.connect(func():
								if is_instance_valid(imp) and not imp.stats.dead and not stats.dead:
									var r := stats.roll_damage(imp.stats, Rules.swing_power(stats.swing_time), true)
									imp.stats.take_damage(r.amount, r.crit, stats))
						elif guard_foe is Enemy:
							# One under the priest's Mind Control: the blow lands on it.
							var en := guard_foe as Enemy
							get_tree().create_timer(lands, false).timeout.connect(func():
								if is_instance_valid(en) and not en.stats.dead and not stats.dead:
									var r := stats.roll_damage(en.stats, Rules.swing_power(stats.swing_time), true)
									en.stats.take_damage(r.amount, r.crit, stats)
									Audio.hit(hit_sound(), r.crit, -6.0, en.surface()))
						if humanoid:
							humanoid.anim.play_shot(_attack_clip())
			elif p == null or p.stats.dead or (global_position.distance_to(home) > leash and t - _last_hurt > leash_grace \
					and not (World.dungeon and World.dungeon.enemies.has(self))):      # (in a dungeon no evading: it follows)
				_go_home()
			else:
				stats.mark_combat()
				var reach: float = data.reach + 0.45
				speed = data.speed * stats.move_factor() * (1.4 if modifier == "Swift" else 1.0)
				_champion_process(t, dist)
				if _rush > 0:
					# Bull Rush: pawing the ground (the path marked), then a run along it.
					if _rush == 1:
						_face(_rush_dir, dt, 12.0)
						if stats.stunned():
							_rush_end()
						elif t >= _rush_t:
							_rush = 2
							_rush_t = t + RUSH_TIME
							Audio.sfx("battle_cry", -4.0)
					else:
						want = _rush_dir
						speed = RUSH_SPEED
						var ahead := Vector3(to_player.x, 0, to_player.z).dot(_rush_dir)
						var off := (Vector3(to_player.x, 0, to_player.z) - _rush_dir * ahead).length()
						if not _charge_hit and ahead > -0.3 and ahead < float(data.reach) + 0.8 and off < float(data.radius) + 0.9:
							_rush_hit_player()
						elif t > _rush_t:
							_rush_end()
				elif t < _breath_until:
					speed = 0.0
					_face(to_player, dt, 0.9)          # (slow: a step aside gets out of the stream)
				elif t < _charge_until:
					want = _charge_dir
					speed = 15.0
					if not _charge_hit and dist < reach + 0.3:
						_charge_hit = true
						_charge_until = 0.0
						_hit_player(55.0, "Tusk Charge")
						p.knockback(_charge_dir * 6.0)
				elif not _cast.is_empty():
					speed = 0.0
					_face(to_player, dt, 10.0)
					if t >= float(_cast.end):
						_finish_cast(t)
				elif not stats.stunned():
					_use_abilities(t, dist)
					var ranged: float = data.ranged if shoots() else 0.0      # (bolts locked, or no mana: into melee)
					if ranged > 0.0:
						reach = ranged
						if dist > float(data.reach) + 0.6 and not _sees_player(t):
							reach = float(data.reach) + 0.45      # no clear shot (a wall between): come round it
					if dist > reach:
						want = Vector3(to_player.x, 0, to_player.z).normalized()
						_steer_goal = global_position + to_player
						_way_used = t
						if World.dungeon:
							want = _maze_way(p.global_position, t)       # round the walls and the props (Dungeon.way_to)
					else:
						# In reach: face the hero and swing (or shoot) on the swing timer.
						speed = 0.0
						_face(to_player, dt, 10.0)
						if t >= _swing_at:
							_swing_at = t + stats.swing_time / stats.buff_mult("attack_speed")
							if _casts_bolts() and shoots():
								if not _smoke_cut():
									_begin_cast("bolt", minf(BOLT_CAST, (_swing_at - t) * 0.6), dist)
							else:
								_auto_attack()
					# Spread out around the hero instead of stacking on one spot.
					var sep := _separation(to_player, dist, speed == 0.0)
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
				stats.mana = stats.max_mana
				stats.dots.clear()
				stats.buffs.clear()
			else:
				want = h.normalized()
				_steer_goal = home
				_way_used = t
				if World.dungeon:
					want = _maze_way(home, t)          # home round the walls and the props
				speed = data.speed * 1.2
	if data.get("statue", false):
		_statue_process(t)
		if _statue_still:
			want = Vector3.ZERO
			speed = 0.0
	if want != Vector3.ZERO and speed > 0.5 and steering and _rush != 2:
		want = _steer(want, speed, t)
	if want != Vector3.ZERO:
		_face(want, dt, 8.0)
	velocity.x = want.x * speed * stride
	velocity.z = want.z * speed * stride
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * dt
	if state == State.IDLE and velocity == Vector3.ZERO and randi() % 20 != 0:
		# Standing about on the ground: nothing to collide with (a camp's people all pushed
		# against the ground every step, 0.2 ms each).
		_animate(dt, speed)
		_update_plate(dt, t, (p != null and p.target == self) \
				or (plates_all and p != null and global_position.distance_to(p.global_position) < 30.0))
		return
	move_and_slide()
	if speed > 0.5 and want != Vector3.ZERO and t - _way_used < 0.1:
		_unwedge(t)                      # (on its way somewhere: not jostling round the hero in reach)
	if World.dungeon and is_inside_tree():
		World.dungeon.keep_off_walls(self, minf(float(data.radius), 0.9))
	if _rush == 2:
		for i in get_slide_collision_count():
			var c := get_slide_collision(i)
			if c.get_normal().dot(_rush_dir) < -0.5:
				if c.get_collider() == World.player:
					if not _charge_hit:
						_rush_hit_player()
				else:
					_rush_impact(c.get_collider())
				break
	# Enemies stand on the ground only: pressing against a crate, the tent or a rock in a fight
	# the capsule slid up onto its edge, and the attacker rose into the air mid-swing.
	# Only when clearly standing on something (a crate: 20 cm and more): on slopes the collision
	# surface lies a few cm above the interpolated height, and pressing them down onto that
	# pushed them into the hill, where they stuck.
	var ground := World.height_at(global_position.x, global_position.z)
	if global_position.y > ground + 0.2:
		global_position.y = ground
		velocity.y = 0.0
		if World.dungeon == null and _overlapping(global_position):
			# Snapped down into the crate it had ridden up onto: out beside it instead (a zealot
			# stood stuck in a camp's crate).
			var free := _free_spot(global_position)
			if free.is_finite():
				global_position = free
	elif global_position.y < ground - 0.5:
		# Under the ground (pushed out of a rock's or a tree's collision downward, through the
		# terrain, which holds only from above): back on top (a spider fell on through the world).
		global_position.y = ground + 0.1
		velocity.y = 0.0
	if not data.get("float", 0.0) and World.player and global_position.distance_squared_to(World.player.global_position) < 3600.0:
		Wake.stir(self, Vector2(velocity.x, velocity.z).length())     # wading through a lake
	_animate(dt, speed)
	_update_plate(dt, t, state == State.CHASE or (p != null and p.target == self) \
			or (plates_all and p != null and global_position.distance_to(p.global_position) < 30.0))


## The name plate, `shown` or not: its bars and debuffs, turned to the camera, about the same size near and far.
func _update_plate(dt: float, t: float, shown: bool) -> void:
	nameplate.visible = shown
	if nameplate.visible:
		_plate_bar.set_instance_shader_parameter("fill", float(stats.hp) / stats.max_hp)
		if _mana_bar:
			_mana_bar.set_instance_shader_parameter("fill", stats.mana / stats.max_mana)
			_show_cast(t)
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
		if not _plates_shown.has(self):
			_plates_shown.append(self)
	elif _plate_lift != 0.0:
		_plate_lift = 0.0
		nameplate.position.y = _plate_y0
	if Engine.get_process_frames() != _plates_frame:
		_plates_frame = Engine.get_process_frames()
		_layout_plates(dt)


## Nameplates kept apart on screen: once a frame the shown ones are laid out, the nearest first
## where they are; one that would overlap a plate already placed rises just above it (eased in,
## so they don't jump about), its combat numbers and cast name with it.
var _plate_y0 := 0.0                 ## the nameplate's own height (local, before any lift)
var _plate_lift := 0.0               ## m it is raised by now (world)
static var _plates_shown: Array[Enemy] = []
static var _plates_frame := -1
static var plates_all := false       ## test (--plates-all): every nameplate within 30 m shown
const PLATE_H := 0.34                ## the bar and the name on it, with a little gap (m at plate scale 1)
const PLATE_GAP_PX := 3.0


static func _layout_plates(dt: float) -> void:
	var list := _plates_shown.filter(func(e): return is_instance_valid(e) and e.nameplate.visible)
	_plates_shown.clear()
	if list.size() < 2:
		for e: Enemy in list:
			e._ease_plate(0.0, dt)
		return
	var cam: Camera3D = (list[0] as Enemy).get_viewport().get_camera_3d()
	if cam == null:
		return
	var vh := float((list[0] as Enemy).get_viewport().get_visible_rect().size.y)
	var k := 2.0 * tan(deg_to_rad(cam.fov) * 0.5)
	var items := []
	for e: Enemy in list:
		var base := e.to_global(Vector3(0, e._plate_y0, 0))
		if cam.is_position_behind(base):
			e._ease_plate(0.0, dt)
			continue
		var d := maxf(cam.global_position.distance_to(base), 0.1)
		var px_m := vh / (d * k)                         # pixels per metre at its distance
		var sc := e.nameplate.global_basis.get_scale().x
		var at: Vector2 = cam.unproject_position(base)
		items.append({"e": e, "d": d, "x": at.x, "y": at.y, "w": e._plate_w * sc * px_m, "h": PLATE_H * sc * px_m,
			"low": (MANA_H + CAST_H if e._mana_bar else 0.0) * sc * px_m, "px_m": px_m})
	items.sort_custom(func(a, b): return a.d < b.d)
	# Each plate's span on screen: from its bar's bottom up to its top, and over it the row of
	# debuff icons when it has one.
	var placed := []
	for it in items:
		var e: Enemy = it.e
		# (A caster's mana and cast bar under it: the cast bar's place kept free all the time, or
		# the plates above would hop at every spell.)
		var up: float = it.h * (1.0 + e._row_above() / PLATE_H) + it.low
		var rest: float = it.y + it.h * 0.5 + it.low
		var bottom := rest
		for _i in 12:
			var moved := false
			for p in placed:
				if absf(it.x - p.x) < (it.w + p.w) * 0.5 and bottom > p.top and bottom - up < p.bottom:
					bottom = p.top - PLATE_GAP_PX
					moved = true
			if not moved:
				break
		placed.append({"x": it.x, "w": it.w, "bottom": bottom, "top": bottom - up})
		if OS.get_cmdline_user_args().has("--plate-log") and Engine.get_process_frames() % 30 == 0:
			print("LAYOUT %s d %.1f at %.0f,%.0f w %.0f up %.0f -> %.0f" % [e.kind, it.d, it.x, it.y, it.w, up, bottom - it.low - it.h * 0.5])     # test
		e._ease_plate((rest - bottom) / it.px_m, dt)


## How far the debuff icons shown reach above the plate's own span (m at plate scale 1).
func _row_above() -> float:
	var top := 0.0
	if _row_cc and _row_cc.get_children().any(func(c): return c.visible):
		top = _debuff_row.position.y + _row_cc.position.y + DEBUFF_SIZE
	elif _row_small and _row_small.get_children().any(func(c): return c.visible):
		top = _debuff_row.position.y + DEBUFF_SIZE * 0.5
	return maxf(top - PLATE_H * 0.5, 0.0)


func _ease_plate(lift: float, dt: float) -> void:
	_plate_lift = lerpf(_plate_lift, lift, 1.0 - exp(-12.0 * dt))
	if absf(_plate_lift - lift) < 0.005:
		_plate_lift = lift
	nameplate.position.y = _plate_y0 + _plate_lift / maxf(scale.y, 0.01)


## Going around obstacles (tree trunks, houses, crates, cliffs): probes ahead along `want`;
## when blocked, takes the clear direction closest to it, going around on one side and keeping
## that side for a while (no dithering at a wall). When it still makes no headway for half a
## second, it sidesteps along the wall for a moment. Probes run every third frame.
const PROBE_ANGLES := [30.0, 55.0, 80.0, 110.0, 140.0]
static var steering := true           ## off: straight at the goal (test: --no-steer)


func _steer(want: Vector3, speed: float, t: float) -> Vector3:
	var stuck := false
	# Stuck check: less than a quarter of the expected way in half a second. Counted from when
	# it set off: after standing (idle, or in reach of the hero) the last check was long ago at
	# the same spot, which looked like being stuck, and every start began with a sidestep (a
	# little circle before running at the hero; into the wall in a narrow cave).
	if t - _steer_last > 0.2:
		_progress_at = t
		_progress_pos = global_position
	_steer_last = t
	if t - _progress_at > 0.5:
		var moved := Vector2(global_position.x - _progress_pos.x, global_position.z - _progress_pos.z).length()
		if _progress_at > 0.0 and moved < speed * 0.5 * 0.25 and t > _detour_until:
			stuck = true
			if _steer_side == 0:
				_steer_side = 1 if randf() < 0.5 else -1
			_side_until = t + 2.0
			_detour_until = t + 0.8
			if OS.get_cmdline_user_args().has("--detour-log"):
				var hits: Array = []
				for ci in get_slide_collision_count():
					var sc := get_slide_collision(ci)
					hits.append("%s n%s" % [(sc.get_collider() as Node).get_path() if sc.get_collider() is Node else "?", sc.get_normal().snapped(Vector3.ONE * 0.01)])
				print("DETOUR %s moved %.2f in %.1f s (state %d) at %s vel %s floor %s hits %s" % [kind, moved, t - _progress_at, state, global_position.snapped(Vector3.ONE * 0.1), velocity.snapped(Vector3.ONE * 0.1), is_on_floor(), hits])      # test
		_progress_at = t
		_progress_pos = global_position
	# A way round found on the grid (LocalPath): followed while there is one.
	if _steer_goal.is_finite() and pathing and World.dungeon == null:
		var pd := _path_steer(want, t, stuck)
		if pd != Vector3.ZERO:
			return pd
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


## Round the obstacles on a planned way (LocalPath): searched when the way ahead is blocked or
## it made no headway; followed point by point; searched again when the goal has moved off,
## given up when the straight way to the goal is free. Zero: steer as before (the probes).
static var pathing := true            ## off: probes only (test: --no-path)


func _path_steer(want: Vector3, t: float, stuck: bool) -> Vector3:
	var r: float = data.radius
	var to_goal := Vector2(_steer_goal.x - global_position.x, _steer_goal.z - global_position.z).length()
	if stuck and not _path.is_empty():
		# On its way and still stuck: a sidestep first (the probes), then a new search (at once,
		# the same way was found again and again, and it stood there).
		_path.clear()
		_path_next = t + 0.8
		return Vector3.ZERO
	if _path.is_empty():
		# (Not right by the goal: there the hero's own body blocked the probes.)
		if t < _path_next or to_goal < 3.0 or (not stuck and _clear(want)):
			return Vector3.ZERO
		_search_path(r, t)
		if _path.is_empty():
			return Vector3.ZERO
	elif t >= _path_check:
		_path_check = t + 0.3
		if LocalPath.line_free(global_position, _steer_goal, r):
			_path.clear()
			return Vector3.ZERO
		if Vector2(_steer_goal.x - _path_goal.x, _steer_goal.z - _path_goal.z).length() > 2.0 and t >= _path_next:
			_search_path(r, t)            # (the goal moved off)
	while not _path.is_empty() and Vector2(_path[0].x - global_position.x, _path[0].z - global_position.z).length() < 0.45:
		_path.remove_at(0)
	if _path.is_empty():
		return Vector3.ZERO
	var d := _path[0] - global_position
	d.y = 0.0
	return d.normalized()


func _search_path(r: float, t: float) -> void:
	var us := Time.get_ticks_usec()
	var res := LocalPath.find(global_position, _steer_goal, r)
	if not res.ok:
		return                            # (no budget this frame: next one)
	_path = res.pts
	_path_goal = _steer_goal
	_path_check = t + 0.3
	# No way at all (walled in, or the goal on a roof): not again for a while.
	_path_next = t + (0.5 if res.found or not _path.is_empty() else 2.0)
	if OS.get_cmdline_user_args().has("--detour-log"):
		print("PATH %s %d points (found %s), %.1f ms, %.1f m" % [kind, _path.size(), res.found, (Time.get_ticks_usec() - us) / 1000.0, global_position.distance_to(_steer_goal)])     # test


## Nothing that blocks within reach along `dir` (horizontal rays at knee height in the middle
## and at both shoulders); walkable slopes don't count.
func _clear(dir: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var r: float = data.radius
	var from := global_position + Vector3(0, 0.6, 0)
	var side := Vector3(-dir.z, 0, dir.x) * r * 0.8
	var reach := r + 1.4
	for off: Vector3 in [Vector3.ZERO, side, -side]:
		var q := PhysicsRayQueryParameters3D.create(from + off, from + off + dir * reach, 1 | Terrain.LOW_LAYER, [get_rid()])      # (gravestones too)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit.normal as Vector3).y < 0.6:
			return false
		if World.dungeon == null:
			# And along the ground, low: downhill of it a crate stood under the level ray, and it
			# ran against it on and on.
			q.from = global_position + off + Vector3(0, LocalPath.LOW + 0.05, 0)
			q.to = from + off + dir * reach
			q.to.y = World.height_at(q.to.x, q.to.z) + LocalPath.LOW + 0.05
			hit = space.intersect_ray(q)
			if not hit.is_empty() and (hit.normal as Vector3).y < 0.6:
				return false
	return true


## The way toward `goal` through the maze (Dungeon.way_to), asked again every 0.3 s.
var _way_at := 0.0
var _way := Vector3.ZERO


var _way_used := -1.0              ## when _maze_way last steered it (on its way: _unwedge)
var _way_goal := Vector3.INF       ## where it was going then


func _maze_way(goal: Vector3, t: float) -> Vector3:
	_way_used = t
	_way_goal = goal
	if t >= _way_at:
		_way_at = t + 0.3
		_way = World.dungeon.way_to(global_position, goal)
	var d := _way - global_position
	d.y = 0.0
	if d.length() < 1.8:
		_way_at = t                       # there (near enough: an altar or a column may stand in a cell's middle): the next stretch
		d = goal - global_position if World.dungeon.way_to(global_position, goal) == goal else _way - global_position
		d.y = 0.0
	return d.normalized()


## Wedged (in a dungeon): trying to move for UNWEDGE_TIME s and getting nowhere (behind a
## coffin's dais, between a cross and the wall, where the way round on the route grid starts
## out of reach): it steps over to the nearest open spot of the grid (Dungeon.open_spot_near).
const UNWEDGE_TIME := 2.5
var _wedge_at := 0.0
var _wedge_pos := Vector3.INF


func _unwedge(t: float) -> void:
	if t - _wedge_at > UNWEDGE_TIME + 1.0 or not _wedge_pos.is_finite():
		_wedge_at = t                    # (a pause since: counted afresh)
		_wedge_pos = global_position
		return
	if t - _wedge_at < UNWEDGE_TIME:
		return
	var moved := Vector2(global_position.x - _wedge_pos.x, global_position.z - _wedge_pos.z).length()
	if moved < 0.6:
		# In a dungeon: the route grid's nearest open spot; outside: only when inside a prop (a
		# crate, a tent), the nearest spot clear of it.
		var to := Vector3.INF
		if World.dungeon:
			to = World.dungeon.open_spot_near(global_position)
			if to.is_finite() and to.distance_to(global_position) < 0.3 and _way_goal.is_finite():
				# On the open grid already, its body too big for the gap ahead (a block of ice
				# across from the rock): a step on along the way instead of standing there.
				to = World.dungeon.route_step(global_position, _way_goal, 1.6)
		elif _overlapping(global_position):
			to = _free_spot(global_position)
		if to.is_finite() and to.distance_to(global_position) < 2.0:
			if OS.get_cmdline_user_args().has("--dungeon"):
				print("UNWEDGE %s %.1f m to %s" % [kind, to.distance_to(global_position), to.snapped(Vector3.ONE * 0.1)])     # test
			global_position = Vector3(to.x, global_position.y, to.z)
			_way_at = 0.0
	_wedge_at = t
	_wedge_pos = global_position


## Whether its body would stand inside something solid at p (a crate, a tent, a rock; the
## ground itself not: the test body starts a little above it, so a slope doesn't count).
func _overlapping(p: Vector3) -> bool:
	var r := float(data.radius) * 0.9
	var lift := 0.35
	var cap := CapsuleShape3D.new()
	cap.radius = r
	cap.height = maxf(r * 2.0 + 0.05, 1.2 * float(data.get("scale", 1.0)) - lift)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), p + Vector3(0, lift + cap.height / 2.0, 0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## The nearest spot round p (rings out to 3 m) where its body stands free, on the ground; INF if
## none.
func _free_spot(p: Vector3) -> Vector3:
	for ring: float in [0.6, 1.0, 1.5, 2.0, 2.5, 3.0]:
		for k in 12:
			var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 12.0) * ring
			var q := p + d
			q.y = World.height_at(q.x, q.z)
			if not _overlapping(q):
				return q
	return Vector3.INF


## A clear line from this monster to the hero (no wall, rock or the dungeon's rock between),
## checked every 0.25 s: ranged monsters shoot only then.
var _sight_at := 0.0
var _sight := true


func _sees_player(t: float) -> bool:
	if t < _sight_at:
		return _sight
	_sight_at = t + 0.25
	var p := World.player
	if p == null:
		_sight = false
		return false
	var a := global_position + Vector3(0, 1.2, 0)
	var b := p.global_position + Vector3(0, 1.2, 0)
	if _smoke_cut():
		_sight = false                   # (Smoke Screen: no shot in or out; it comes in close)
	elif World.dungeon:
		_sight = World.dungeon.open_between(a, b)
	else:
		var q := PhysicsRayQueryParameters3D.create(a, b, 1, [get_rid()])
		_sight = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	return _sight


const SPACING := 0.6                ## of two enemies' radii together they keep apart at least
## ...and what they would rather keep, both radii and this (as before 0.31): standing at the hero
## they drift apart to it, gently, so their nameplates don't overlap; on the way in (a corridor,
## a crowd round the hero) only SPACING holds and they squeeze past each other.
const SPACING_PREFER := 0.3
const PREFER_PUSH := 0.5


func _separation(to_player: Vector3, dist: float, standing := false) -> Vector3:
	var sep := Vector3.ZERO
	var me: float = data.radius
	for o in World.enemies:
		if o == self or o.state != State.CHASE:
			continue
		var d := global_position - o.global_position
		d.y = 0.0
		var l := d.length()
		# Shoulder to shoulder: their bodies are slimmer than the hit radius (which stays as it
		# is, for the fight); kept apart by both radii and more, two blocked a maze corridor
		# with room to spare.
		var min_d: float = (me + float(o.data.radius)) * SPACING
		var away := d / l if l > 0.01 else Vector3(randf() - 0.5, 0, randf() - 0.5)
		if l < min_d:
			sep += away * (min_d - l)
		if standing:
			var pref: float = me + float(o.data.radius) + SPACING_PREFER
			if l < pref:
				sep += away * (pref - l) * PREFER_PUSH
	var keep := me + 0.5
	if dist < keep:
		sep -= Vector3(to_player.x, 0, to_player.z).normalized() * (keep - dist) * 2.0
	return sep


const AGGRO_PER_LEVEL := 0.05    ## the aggro radius's share lost per level the hero is above the enemy
const AGGRO_LEAST := 0.5         ## ... down to this share of it


func _aggro_radius() -> float:
	var base: float = EnemyData.AGGRO[data.behavior]
	if base <= 0.0:
		return 0.0
	var diff := World.player.stats.level - stats.level
	# The hero above it: 5% less a level, down to half (a flat 1 m a level took a normal one's
	# 12 m down to 7 m only 5 levels up, a passive one's to the floor at 2); below it: 1 m
	# further a level.
	var r := base * maxf(AGGRO_LEAST, 1.0 - AGGRO_PER_LEVEL * diff) if diff > 0 else base - diff
	r = maxf(4.0, r)
	if Combatant.now() < World.player.horn_until:
		r *= Player.HORN_AGGRO                        # Battle Horn: heard further off
	return 0.0 if World.player.stealthed else r          # a rogue in stealth: never noticed


func _face(dir: Vector3, dt: float, rate: float) -> void:
	var yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-rate * dt))


## Starts fighting the hero and pulls group members nearby along. Only the one pulled calls:
## those it calls don't call theirs in turn (a chain ran down a crypt corridor, ten at once).
func engage(call_others := true) -> void:
	if state == State.CHASE or state == State.DEAD:
		return
	state = State.CHASE
	stats.mark_combat()
	_swing_at = Combatant.now() + 0.6
	Audio.sfx("alert", -8.0)
	if call_others:
		for m in _social_peers():
			m.engage(false)


## Who joins when this one is pulled: its group within SOCIAL m; in a dungeon every monster
## within SOCIAL m, of any kind, with open way between them (not through the rock from the
## next tunnel). Never one that is sapped or a sheep: it sleeps on, and calls no one.
func _social_peers() -> Array:
	var out: Array = []
	if data.get("loner", false):
		return []                        # (a farm's pig: struck, the others root on)
	var pool: Array = group.duplicate()
	var dg: Dungeon = World.dungeon
	var inside := dg != null and dg.enemies.has(self)
	if inside:
		pool = dg.enemies
	elif data.has("faction"):
		# A faction (the cultists: acolytes and zealots) comes to each other's call, whatever the
		# group or the kind.
		for o in World.enemies:
			if o != self and not pool.has(o) and o.data.get("faction", "") == data.faction:
				pool.append(o)
	for m in pool:
		var reach := SOCIAL
		if m == self or not is_instance_valid(m) or m.state != State.IDLE or m.global_position.distance_to(global_position) >= reach:
			continue
		if m.stats.has_buff("sap") or m.is_sheep():
			continue
		if inside and m.rank == "boss" and rank != "boss":
			continue                     # (a boss is fought on its own: its guards are pulled without it)
		if inside and not dg.open_between(global_position, m.global_position):
			continue
		out.append(m)
	return out


## The hero vanished (the rogue's Vanish): it lost him and goes back where it came from, the
## way it does when it gives up a chase (no "Evade", the hero keeps it targeted).
func lose_hero() -> void:
	if pet_of:
		return
	_rush_end()
	state = State.RETURN


func _go_home() -> void:
	if pet_of:
		return
	_rush_end()
	if state != State.RETURN:
		World.float_text(text_point(), "Evade", Color(0.85, 0.85, 0.85), 32, self)
	state = State.RETURN
	# Evading: the hero lets go of it (target and auto-attack), like in WoW.
	var p := World.player
	if p and p.target == self:
		p.set_target(null)


## The abilities aimed at the hero from afar (Smoke Screen stops them at its edge).
const RANGED_ABILITIES := ["sling_stone", "pistol_shot", "life_drain", "mesmerize", "web", "ancient_curse", "deep_chill"]


## Smoke Screen between it and the hero (one inside the cloud, the other not).
func _smoke_cut() -> bool:
	var p := World.player
	return p != null and not World.smokes.is_empty() and World.smoke_blocks(global_position, p.global_position)


## Interrupted (Stone Shock): the spell it is casting breaks off, and it can't cast any of that
## spell's school for `duration` s. Its other schools go on; one that isn't casting only takes the hit.
func interrupt(duration: float, by: String) -> void:
	if _cast.is_empty() or stats.dead:
		return
	var school := _school(_cast.id)
	_locked[school] = Combatant.now() + duration
	_break_cast(Combatant.now(), true)
	stats.add_buff(Icons.id_of(by), duration, {"locked": 0.0})      # (its icon over the nameplate)
	World.float_text(text_point(), "Interrupted", Color(0.75, 0.85, 1.0), 32, self)
	if OS.get_cmdline_user_args().has("--cast-log"):
		print("CAST %s: %s locked for %.1f s" % [stats.display_name, school, duration])      # test


## The school (element) of a spell ("bolt": its own element).
func _school(id: String) -> String:
	return String(data.get("element", "Ice")) if id == "bolt" else String(SPELLS[id][2])


func _locked_out(id: String) -> bool:
	return Combatant.now() < float(_locked.get(_school(id), 0.0))


## Whether it attacks with bolts from afar now (a caster, its school not locked).
## Out of mana it comes into melee as well.
func shoots() -> bool:
	return data.has("ranged") and (not _casts_bolts() or (stats.mana >= SPELL_COST and not _locked_out("bolt")))


## Spells: cast over a moment (the bar under the nameplate) for SPELL_COST mana, and broken off by a
## stun, fear, Stone Shock... Everything else (bites, blows, roars, breaths) is free and at once.
const SPELLS := {      ## id: name, s to cast, school (short ones: a warning on the ground follows)
	"dark_pact": ["Dark Pact", 1.0, "Dark"], "life_drain": ["Life Drain", 1.5, "Dark"], "mesmerize": ["Mesmerize", 1.5, "Dark"],
	"ancient_curse": ["Ancient Curse", 1.2, "Dark"], "sacred_ward": ["Sacred Ward", 1.0, "Holy"], "sandstorm": ["Sandstorm", 1.2, "Air"],
	"avalanche": ["Avalanche", 1.0, "Ice"], "ring_of_fire": ["Ring of Fire", 1.0, "Fire"], "death_and_decay": ["Death and Decay", 1.0, "Dark"],
	"blood_moon": ["Blood Moon", 1.0, "Dark"], "blizzard": ["Blizzard", 1.0, "Ice"], "raise_dead": ["Raise Dead", 1.5, "Dark"],
	"summon": ["Summon", 1.5, "Dark"], "meteor_rain": ["Meteor Rain", 1.2, "Fire"], "toxic_cloud": ["Toxic Cloud", 1.2, "Nature"],
	"searing_light": ["Searing Light", 1.2, "Holy"], "golden_renewal": ["Golden Renewal", 2.0, "Holy"], "frost_nova": ["Frost Nova", 1.0, "Ice"],
}
const BOLTS := {"Dark": "Shadow Bolt", "Ice": "Ice Bolt", "Fire": "Fire Bolt", "Air": "Wind Bolt"}
const BOLT_CAST := 1.5             ## s at most (else 0.6 of its swing: the bolts come as often as ever)
const SPELL_COST := 20.0
const SPELL_COUNT := {"champion": 10, "boss": 15}      ## spells from full mana; any other caster 5
const BROKEN_WAIT := 3.0           ## s before it tries a broken-off spell again
const MANA_H := 0.1                ## m, the mana and cast bars' heights (at plate scale 1)
const CAST_H := 0.17
const CAST_COLOR := Color(0.95, 0.68, 0.12)
var _cast := {}                    ## the spell being cast: id, name, start, end, dist (to the hero at its start)
var _broken_until := 0.0           ## the cast bar shows "Interrupted" until then
var _mana_bar: MeshInstance3D      ## (casters only, as the two below)
var _cast_bar: MeshInstance3D
var _cast_label: Label3D


func _casts_bolts() -> bool:
	return data.has("ranged") and not data.get("spit", false)


func _abilities() -> Array:
	return data.abilities + (data.get("boss_abilities", []) as Array if rank == "boss" else [])


## Its mana: enough for SPELL_COUNT spells (none: it has no spell). It doesn't come back in a
## fight, only at home (or when it rises again).
func _mana_pool() -> float:
	if not _casts_bolts() and not _abilities().any(func(a): return SPELLS.has(a)):
		return 0.0
	return SPELL_COST * int(SPELL_COUNT.get(stats.tier, 5)) * (float(data.get("boss_mana", 1.0)) if stats.tier == "boss" else 1.0)


## Whether it would cast this spell now (the same conditions as in _use_abilities).
func _spell_wanted(a: String, t: float, dist: float) -> bool:
	match a:
		"dark_pact":
			return not stats.has_buff(a)
		"life_drain":
			return dist < 20.0
		"mesmerize":
			return dist < 10.0 and stats.hp < stats.max_hp * 0.8
		"ancient_curse":
			return dist < 15.0 and not World.player.stats.has_buff(a)
		"sacred_ward":
			return stats.hp < stats.max_hp * 0.5 and not stats.has_buff(a)
		"golden_renewal":
			return stats.hp < stats.max_hp * 0.5
		"sandstorm":
			return dist < SANDSTORM_R + 1.0
		"avalanche":
			return dist < 18.0
		"ring_of_fire":
			return dist < 14.0
		"frost_nova":
			return dist < FROST_NOVA_RADIUS - 1.0
		"meteor_rain", "toxic_cloud", "searing_light":
			return dist < 30.0
		"death_and_decay", "blood_moon", "blizzard":
			if dist < 16.0 and not _cooldowns.has(a):
				_cooldowns[a] = t + (3.0 if a == "death_and_decay" else 4.0)      # (not at the first blow)
				return false
			return dist < 16.0
		"raise_dead", "summon":
			return dist < 24.0 and _raised < RAISE_MAX * _raise_k() and _minions.filter(func(m): return is_instance_valid(m) and not m.stats.dead).is_empty()
	return false


func _begin_cast(id: String, time: float, dist: float) -> void:
	var t := Combatant.now()
	var title: String = BOLTS.get(String(data.get("element", "Ice")), "Bolt") if id == "bolt" else SPELLS[id][0]
	if id == "summon":
		title = String((data.get("summon", {}) as Dictionary).get("name", title))
	_cast = {"id": id, "name": title, "start": t, "end": t + time, "dist": dist}
	_broken_until = 0.0


## Broken off (no mana spent): stunned, afraid, a sheep, turned to another foe, the hero gone.
func _check_cast(t: float) -> void:
	var held := stats.stunned() or is_feared() or is_sheep()
	if not held and state == State.CHASE and controller == null and commander == null and not _fighting_guard():
		return
	_break_cast(t, held)


func _break_cast(t: float, held: bool) -> void:
	if held:
		_broken_until = t + 0.8
	if _cast.id != "bolt":
		_cooldowns[_cast.id] = t + BROKEN_WAIT
	if OS.get_cmdline_user_args().has("--cast-log"):
		print("CAST %s broken off: %s, mana %d" % [stats.display_name, _cast.name, stats.mana])      # test
	_cast = {}


## How it stands while it casts (CastClips).
func _gesture_loop() -> String:
	var id := String(_cast.get("id", ""))
	return CastClips.loop_of("bolt_" + String(data.get("element", "Ice")) if id == "bolt" else id)


func _finish_cast(t: float) -> void:
	var c := _cast
	_cast = {}
	if c.id == "bolt":
		if _smoke_cut() or not _sees_player(t):
			return                           # (the hero got behind something: no shot, no mana spent)
		if humanoid:
			humanoid.anim.play_shot(CastClips.shot_of("bolt_" + String(data.get("element", "Ice"))))
		_auto_attack()
	else:
		_use_abilities(t, float(c.dist), c.id)
	stats.mana = maxf(0.0, stats.mana - SPELL_COST)
	if OS.get_cmdline_user_args().has("--cast-log"):
		print("CAST %s: %s in %.2f s, mana %d/%d" % [stats.display_name, c.name, t - float(c.start), stats.mana, stats.max_mana])      # test


## A bar of the nameplate, `y` m above its middle (on screen, whatever the camera's tilt).
func _plate_quad(bar: Vector2, y: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = bar
	mi.mesh = quad
	mi.material_override = _plate_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0
	mi.set_instance_shader_parameter("size", bar)
	mi.set_instance_shader_parameter("shift", y)
	mi.set_instance_shader_parameter("color", color)
	nameplate.add_child(mi)
	return mi


func _show_cast(t: float) -> void:
	var broken := _cast.is_empty() and t < _broken_until
	var on := broken or not _cast.is_empty()
	_cast_bar.visible = on
	_cast_label.visible = on
	if not on:
		return
	_cast_label.text = "Interrupted" if broken else String(_cast.name)
	_cast_bar.set_instance_shader_parameter("color", Color(0.75, 0.12, 0.08) if broken else CAST_COLOR)
	_cast_bar.set_instance_shader_parameter("fill", 1.0 if broken else clampf(inverse_lerp(_cast.start, _cast.end, t), 0.0, 1.0))


## `cast`: only this spell, its cast just done; else whatever it is time for (a spell: its cast begins).
func _use_abilities(t: float, dist: float, cast := "") -> void:
	if t < _breath_until:
		return                               # (breathing: nothing else meanwhile)
	for a in ([cast] if cast != "" else _abilities()):
		if t < _breath_until:
			break                            # (a breath began: nothing else with it)
		if t < float(_cooldowns.get(a, 0.0)):
			continue
		if a in RANGED_ABILITIES and _smoke_cut():
			continue                         # (the rogue's Smoke Screen between: no shot)
		if cast == "" and SPELLS.has(a):
			if stats.mana >= SPELL_COST and not _locked_out(a) and _spell_wanted(a, t, dist):
				_begin_cast(a, SPELLS[a][1], dist)
				return
			continue
		match a:
			"howl":
				if not _howled:
					_howled = true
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
					callout("Tusk Charge", Color(1, 0.6, 0.3))
			"sling_stone":
				if dist > 10.0 and dist < 25.0:
					_cooldowns[a] = t + 8.0
					_throw_stone()
			"poisoned_blade":
				if dist < float(data.reach) + 0.6:
					_cooldowns[a] = t + 12.0
					var p := World.player
					_dot_on(p, "poison", 15.0, DOT_POWER)
					if humanoid:
						humanoid.anim.play_shot("attack2")
					_hit_later(CharAnimator.impact("attack2") if humanoid else _strike(), 20.0, "Poisoned Blade")
			"hard_shell", "shield_wall":
				if stats.hp < stats.max_hp * 0.6 and not stats.has_buff(a):
					_cooldowns[a] = t + 20.0
					stats.add_buff(a, 8.0, {"defense": 2.0})
			"pistol_shot":
				if dist > 4.0 and dist < 25.0:
					_cooldowns[a] = t + 30.0
					Audio.sfx("crit", -6.0)
					_hit_player(60.0, a, false)
			"dark_pact":
				if not stats.has_buff(a):
					stats.add_buff(a, 30.0, {"attack": 1.25, "magic": 1.25})
			"life_drain":
				if dist < 20.0:
					_cooldowns[a] = t + 15.0
					_dot_on(World.player, "life_drain", 12.0, DOT_POWER, "Dark", true)
			"mesmerize":
				if dist < 10.0 and stats.hp < stats.max_hp * 0.8:
					_cooldowns[a] = t + 25.0
					World.player.stats.stun(2.0, "Mesmerized")
			"venom_bite", "fire_brand", "savage_bite", "infected_bite", "beak_strike":
				if dist < float(data.reach) + 0.6:
					_cooldowns[a] = t + (16.0 if a == "infected_bite" else 10.0)
					var p := World.player
					var dot: String = {"venom_bite": "poison", "fire_brand": "burn", "savage_bite": "bleed", "infected_bite": "disease", "beak_strike": "bleed"}[a]
					if a == "infected_bite":
						_dot_on(p, dot, Combatant.DISEASE_TIME, DOT_POWER * 0.7)     # weaker; halves healing
					else:
						_dot_on(p, dot, 15.0, DOT_POWER, "Fire" if dot == "burn" else "")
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
					_hit_later(delay, 60.0 if a == "troll_smash" else 55.0, a)
			"thunder_clap":
				# Cyclops: a stamp of his foot shakes the ground; within 8 m the hero is hurt (no
				# dodging it) and slowed by 40% for 5 s.
				if dist < 6.0:
					_cooldowns[a] = t + 14.0
					var delay := 0.4
					if _canim and _canim.player.has_animation("stomp"):
						_canim.shot("stomp")
						delay = _canim.impact("stomp")
					else:
						delay = _strike()
					get_tree().create_timer(delay, false).timeout.connect(func():
						if stats.dead or stats.stunned():
							return
						SpellFx.quake(global_position, THUNDER_CLAP_RADIUS)
						Audio.sfx("stone_crash", -2.0, 0.6)
						var p := World.player
						if p == null or p.stats.dead or p.global_position.distance_to(global_position) > THUNDER_CLAP_RADIUS:
							return
						_hit_player(45.0, "Thunder Clap", false)
						p.stats.slow(5.0, 0.6, "Thunder Clap"))
			"dragon_breath":
				# A dragon breathes its element over the ground before it (DragonBreath), standing:
				# at a hero up to DragonBreath.RANGE away (kiting it is no escape).
				if dist < DragonBreath.RANGE:
					_cooldowns[a] = t + 15.0
					var el := String(data.get("breath", "Fire"))
					callout({"Fire": "Fire Breath", "Nature": "Poison Breath", "Holy": "Searing Breath", "Dark": "Shadow Breath", "Ice": "Frost Breath"}.get(el, "Breath"), SpellFx.color(el))
					var delay := 0.6
					# A fighter at its feet (under the jaws): it breathes down on them, head bent.
					var clip := "breath_low" if DragonBreath.close(self) else "breath"
					if _canim and _canim.player.has_animation(clip):
						_canim.shot(clip)
						delay = _canim.impact(clip)
					_breath_until = t + delay + DragonBreath.TIME
					Audio.sfx("dragon_roar", -2.0, randf_range(0.9, 1.0))
					get_tree().create_timer(delay, false).timeout.connect(func():
						if stats.dead or stats.stunned():
							_breath_until = 0.0
							return
						Audio.sfx("dragon_breath", 0.0)
						DragonBreath.start(self, el))
			"meteor_rain":
				# The red dragon: meteors on the hero's spot; a ring of embers warns a second before.
				if dist < 30.0:
					_cooldowns[a] = t + 20.0
					callout("Meteor Rain", SpellFx.color("Fire"))
					var at := World.player.global_position
					var ring := SpellFx.area_marker(METEOR_RADIUS)
					World.root.add_child(ring)
					ring.global_position = at
					var rt := ring.create_tween()
					rt.tween_interval(1.1)
					rt.tween_callback(ring.queue_free)          # (its own: gone even if the dragon is)
					get_tree().create_timer(1.1, false).timeout.connect(_meteor_rain.bind(at))
			"toxic_cloud":
				# The green dragon: a poison fog where the hero stands (DragonBreath.ToxicCloud).
				if dist < 30.0:
					_cooldowns[a] = t + 18.0
					callout("Toxic Cloud", SpellFx.color("Nature"))
					var at := World.player.global_position
					at.y = World.height_at(at.x, at.z)
					DragonBreath.ToxicCloud.spawn(at, self)
			"searing_light":
				# The golden dragon: a column of light on the hero, dazzling him for a moment.
				if dist < 30.0:
					_cooldowns[a] = t + 14.0
					callout("Searing Light", SpellFx.color("Holy"))
					var pl := World.player
					SpellFx.beam(pl.global_position, "Holy")
					var r := stats.roll_spell(pl.stats, 70.0, "Holy")
					pl.stats.take_damage(r.amount, r.crit, stats)
					pl.stats.stun(1.5, "Dazzled")
			"golden_renewal":
				# The golden dragon, sorely hurt, mends itself (once in a while).
				if stats.hp < stats.max_hp * 0.5:
					_cooldowns[a] = t + 45.0
					callout("Golden Renewal", SpellFx.color("Holy"))
					SpellFx.beam(global_position, "Holy")
					stats.heal(roundi(stats.max_hp * 0.12))
					Audio.sfx("heal", -2.0, 0.7)
			"terrify":
				# The black dragon: a roar that leaves the hero frozen in terror.
				if dist < 25.0:
					_cooldowns[a] = t + 24.0
					callout("Terrifying Roar", SpellFx.color("Dark"))
					Audio.sfx("dragon_roar", 2.0, 0.75)
					SpellFx.puff(global_position + Vector3(0, 2.0, 0), SpellFx.color("Dark"))
					World.player.stats.stun(3.0, "Terrified")
			"frost_nova":
				# The blue dragon: frost bursts out round it, freezing the hero to the ground.
				# Frost creeps out over the ground first (FROST_NOVA_WARN s): out of it in time and
				# the nova misses.
				if dist < FROST_NOVA_RADIUS - 1.0:
					_cooldowns[a] = t + 16.0
					callout("Frost Nova", SpellFx.color("Ice"))
					var at := global_position
					at.y = World.height_at(at.x, at.z)
					SpellFx.frost_warning(at, FROST_NOVA_RADIUS, FROST_NOVA_WARN)
					get_tree().create_timer(FROST_NOVA_WARN, false).timeout.connect(_frost_nova.bind(at))
			"berserk":
				if stats.hp < stats.max_hp * 0.5 and not stats.has_buff("berserk"):
					stats.add_buff("berserk", 30.0, {"attack": 1.5, "defense": 0.75})
			"web":
				# Giant Spider: a web from up to 15 m roots the hero for 3 s.
				if dist > 4.0 and dist < 15.0:
					_cooldowns[a] = t + 18.0
					_strike()
					var pl := World.player
					SpellFx.web_shot(global_position + Vector3(0, 0.5, 0) - global_basis.z * 0.6, pl, func() -> void:
						if pl.stats.dead:
							return
						pl.stats.root(3.0, "Webbed")
						SpellFx.bind_feet(pl, 3.0, "web"))
			"wrap":
				# Mummy: bandages slow the hero by 30% for 5 s.
				if dist < float(data.reach) + 0.6:
					_cooldowns[a] = t + 12.0
					World.player.stats.slow(5.0, 0.7, "Wrapped")
					if humanoid:
						humanoid.anim.play_shot("attack2")
					_hit_later(CharAnimator.impact("attack2") if humanoid else _strike(), 40.0, a)
			"ancient_curse":
				# Mummy: the hero's Attack drops by a quarter for 10 s.
				if dist < 15.0 and not World.player.stats.has_buff(a):
					_cooldowns[a] = t + 20.0
					World.player.stats.add_buff(a, 10.0, {"attack": 0.75})
					if humanoid:
						humanoid.anim.play_shot(CastClips.shot_of(a, "cast"))
			"sun_strike":
				# Tomb Guardian: a Holy melee blow.
				if dist < float(data.reach) + 0.6:
					_cooldowns[a] = t + 8.0
					var r := stats.roll_damage_elem(World.player.stats, 50.0, "Holy")
					r.amount = World.player.holy_block(r.amount, self)
					stats.melee_hit = true
					World.player.stats.take_damage(r.amount, r.crit, stats)
					stats.melee_hit = false
					if humanoid:
						humanoid.anim.play_shot("strike")
			"sandstorm":
				# Anubite Warden: a whirl of sand round him for SANDSTORM_TIME s; within
				# SANDSTORM_R m the hero is slowed and loses health every second (walk out of it).
				if dist < SANDSTORM_R + 1.0:
					_cooldowns[a] = t + 20.0
					_sandstorm()
					callout("Sandstorm", Color(0.95, 0.8, 0.5))
					if humanoid:
						humanoid.anim.play_shot(CastClips.shot_of(a, "cast"))
			"avalanche":
				# Frost Giant Jarl: icicles fall on three marked spots (the hero's and two near
				# it) after AVALANCHE_WARN s; step out from under them.
				if dist < 18.0:
					_cooldowns[a] = t + 13.0
					_avalanche()
					callout("Avalanche", Color(0.7, 0.9, 1.0))
					if humanoid:
						humanoid.anim.play_shot(CastClips.shot_of(a, "cast"))
			"deep_chill":
				# Frost Giant Jarl: every second the hero stands (nearly) still within 25 m of
				# him he chills further, slower by 10% a step up to CHILL_MAX; moving thaws him
				# two steps a second. (It froze him solid at the top: that stun came while the
				# Avalanche's rings were still growing, and looked like theirs. Only the
				# icicles freeze now, when they land.)
				if dist < 25.0:
					_cooldowns[a] = t + 1.0
					_deep_chill(t)
			"bull_rush":
				# Minotaur: paws the ground, the way he will run marked on it, then charges along
				# it: the hero in his way is thrown aside; a column or a wall at its end leaves
				# him dazed (MazePillar: the column cracks).
				if dist < 18.0:
					_cooldowns[a] = t + 9.0
					_rush_start(t)
			"ring_of_fire":
				# Efreet: a ring of fire round the hero, one gap in it; inside it burns, and the
				# flames themselves burn more (leave by the gap).
				if dist < 14.0:
					_cooldowns[a] = t + 17.0
					FireRing.spawn(self, World.player.global_position)
					callout("Ring of Fire", Color(1.0, 0.55, 0.2))
					if humanoid:
						humanoid.anim.play_shot(CastClips.shot_of(a, "cast"))
			"death_and_decay":
				# Death knight bosses: the ground round the hero rots, a red pentagram burning on
				# it; standing in it hurts (out of it, and draw him out after).
				if dist < 16.0:
					if not _cooldowns.has(a):
						_cooldowns[a] = t + 3.0          # (not at the first blow)
						continue
					_cooldowns[a] = t + 13.0
					DeathAndDecay.spawn(self, World.player.global_position)
					callout("Death and Decay", Color(1.0, 0.25, 0.15))
					if humanoid:
						humanoid.anim.play_shot(CastClips.shot_of(a, "cast"))
			"blood_moon", "blizzard":
				# The Vampire King's Blood Moon (it heals him by what it drains) and the Frost
				# Giant King's Blizzard (it slows): Death and Decay in their colours.
				if dist < 16.0:
					if not _cooldowns.has(a):
						_cooldowns[a] = t + 4.0
						continue
					_cooldowns[a] = t + 14.0
					DeathAndDecay.spawn(self, World.player.global_position, "blood" if a == "blood_moon" else "frost")
					callout("Blood Moon" if a == "blood_moon" else "Blizzard", Color(1.0, 0.15, 0.25) if a == "blood_moon" else Color(0.7, 0.9, 1.0))
					if humanoid:
						humanoid.anim.play_shot(CastClips.shot_of(a, "cast"))
			"raise_dead", "summon":
				# Necromancer: skeletons claw their way out of the ground between him and the
				# hero, two at a time, again once those are down (RAISE_MAX in a life; a boss
				# with "boss_raise" that many times as many). The kings
				# call their own (data "summon": kind, name, colour, whether they rise).
				if dist < 24.0 and _raised < RAISE_MAX * _raise_k() and _minions.filter(func(m): return is_instance_valid(m) and not m.stats.dead).is_empty():
					var sd: Dictionary = data.get("summon", {})
					_cooldowns[a] = t + float(sd.get("every", 18.0))
					_raise_dead(sd)
					callout(String(sd.get("name", "Raise Dead")), sd.get("color", Color(0.6, 1.0, 0.45)))
					if humanoid:
						humanoid.anim.play_shot(CastClips.shot_of(a, "cast"))
			"sacred_ward":
				if stats.hp < stats.max_hp * 0.5 and not stats.has_buff(a):
					_cooldowns[a] = t + 25.0
					stats.add_buff(a, 10.0, {"defense": 1.5})


const RAISE_MAX := 6
const RAISE_KIND := "skeleton"


## How many times the usual number it raises, at a time and in all (data "boss_raise", bosses only).
func _raise_k() -> int:
	return int(data.get("boss_raise", 1)) if rank == "boss" else 1


var _raised := 0                   ## skeletons this necromancer raised (since it last rose)
var _minions: Array = []
var lamp: Node                     ## the djinn's lamp (GoldenLamp): told when he falls to the hero
## A side quest's own enemy (SideQuests: the caravan's raiders, a farm's attackers, the
## kidnappers, the mine's guards...): "type@x,z", counted by its quest (Quests "tag").
var quest_tag := ""
## Told when it falls to the hero (SideQuests: the mummy's servant leaves the scarab).
var on_slain: Callable
var summoned := false              ## raised by a necromancer: never respawns


## Two skeletons rise from the ground a few metres toward the hero, in a puff of sickly
## green; they join the fight at once and stay dead when killed. `sd` (data "summon"): another
## kind, its colour, whether it climbs out of the ground ("rise") or appears in a burst.
func _raise_dead(sd: Dictionary = {}) -> void:
	var host := get_parent()
	var pl := World.player
	if host == null or pl == null:
		return
	var to := pl.global_position - global_position
	to.y = 0.0
	var fwd := to.normalized() if to.length() > 0.5 else -global_basis.z
	var side := fwd.cross(Vector3.UP)
	var reach := clampf(to.length() * 0.5, 2.5, 6.0)
	var made: Array[Enemy] = []
	for k in 2 * _raise_k():
		# In pairs, each further pair nearer to him and closer together.
		var row := k / 2
		var p := global_position + fwd * reach * (1.0 - 0.45 * row) + side * (2.0 - 0.7 * row) * (1.0 if k % 2 == 0 else -1.0)
		p.y = global_position.y if World.dungeon else World.height_at(p.x, p.z)
		var e := Enemy.new()
		e.setup(String(sd.get("kind", RAISE_KIND)), maxi(1, stats.level - 1), p)
		e.no_respawn = true
		e.summoned = true
		e.prepare()
		host.add_child(e)
		e.global_position = p
		e.home = p
		e.rotation.y = atan2(-fwd.x, -fwd.z) + PI
		made.append(e)
		_minions.append(e)
		_raised += 1
		# Registered where the others are: the dungeon's list is World.enemies inside, the
		# zone's leaves World.enemies with the zone.
		var dg: Dungeon = World.dungeon
		if dg and dg.enemies.has(self):
			dg.enemies.append(e)
		else:
			if host is Spawner:
				(host as Spawner).zone.enemies.append(e)
			World.enemies.append(e)
		SpellFx.Shatter.burst(p + Vector3(0, 0.3, 0), sd.get("color", Color(0.55, 0.95, 0.35)), 1.1)
		if sd.get("rise", true):
			e.rise_from_ground()
		else:
			SpellFx.puff(p + Vector3(0, 1.0, 0), sd.get("color", Color(0.55, 0.95, 0.35)))
	for e in made:
		e.group = made
		e.engage(false)


## Out of the ground: the model starts buried and climbs up over RISE_TIME s.
const RISE_TIME := 1.1
var _rising_until := 0.0
func rise_from_ground() -> void:
	if _model == null:
		return
	var y := _model.position.y
	_rising_until = Combatant.now() + RISE_TIME
	_model.position.y = y - 1.9
	var tw := create_tween()
	tw.tween_property(_model, "position:y", y, RISE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## An ability's name over him, above the nameplate (apart from the combat numbers, which
## rise and stack below it): what he's doing, the one thing to read in a fight. Only for what
## the hero can answer (step out of, aside from, away from: a charge, Sandstorm, Avalanche,
## Ring of Fire, Bull Rush, Smoke Screen); plain blows (bites, smashes, Cleave) go unsaid. Pops in, holds,
## fades; a new one replaces the last.
var _callout: Label3D

func callout(text: String, color: Color) -> void:
	if OS.get_cmdline_user_args().has("--callout-log"):
		print("CALLOUT %s: %s, hero %d/%d" % [stats.display_name, text, World.player.stats.hp, World.player.stats.max_hp])     # test
	if _callout and is_instance_valid(_callout):
		_callout.queue_free()
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.font_size = 46
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true                 # readable near or far, like the combat text
	l.pixel_size = 0.0012
	l.render_priority = 7
	l.outline_render_priority = 6
	l.offset = Vector2(0, 46)           # (label px) clear above the name, the bar and the debuff row
	l.position = nameplate.position + Vector3(0, 0.45, 0)
	add_child(l)
	_callout = l
	l.scale = Vector3.ONE * 1.6
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


## Bull Rush (the Minotaur): 0 none, 1 winding up, 2 running.
const RUSH_WIND := 1.15
const RUSH_SPEED := 16.0
const RUSH_TIME := 1.5
const RUSH_DAZE := 4.0           ## s dazed after running into a column (a wall: 2.5)
var _rush := 0
var _rush_t := 0.0
var _rush_dir := Vector3.ZERO
var _rush_mark: Node3D


func _rush_start(t: float) -> void:
	var d := World.player.global_position - global_position
	_rush_dir = Vector3(d.x, 0, d.z).normalized()
	if _rush_dir == Vector3.ZERO:
		return
	_rush = 1
	_rush_t = t + RUSH_WIND
	_charge_hit = false
	callout("Bull Rush", Color(1.0, 0.45, 0.25))
	if humanoid:
		humanoid.anim.play_shot("cast")
	# The way he will run: his stamping cracks the floor ahead of him, a crack running out from
	# his hooves up to what stops him (a column, a wall), grit jumping from it; it reaches its
	# end as he sets off.
	var from := global_position + Vector3(0, 0.8, 0)
	var reach := RUSH_SPEED * RUSH_TIME
	var q := PhysicsRayQueryParameters3D.create(from, from + _rush_dir * reach, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		reach = from.distance_to(hit.position)
	reach = maxf(reach - 0.4, 1.0)
	var mark := Node3D.new()
	get_parent().add_child(mark)
	mark.global_transform = Transform3D(Basis(Vector3.UP, atan2(_rush_dir.x, _rush_dir.z)), global_position + Vector3(0, 0.03, 0))
	_rush_mark = mark
	var crack := _RushCrack.new(reach)
	mark.add_child(crack)
	var tw := mark.create_tween()
	mark.set_meta("tw", tw)
	tw.tween_method(crack.grow, 0.0, 1.0, RUSH_WIND * 0.85).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	var n := maxi(1, ceili(reach / 1.6))
	for i in n:
		var z := (i + 0.5) * reach / n
		get_tree().create_timer(RUSH_WIND * 0.85 * (i + 0.3) / n, false).timeout.connect(func() -> void:
			if is_instance_valid(mark) and _rush_mark == mark:
				mark.add_child(_rush_grit(Vector3(0, 0.02, z), reach / n * 0.5, Vector3.UP)))
	mark.add_child(_rush_grit(Vector3(0, 0.02, -0.4), 0.3, Vector3(0, 0.7, -1)))       # kicked back by his hooves


## Small stones and grit hopping from the floor (a stretch of half-length hz along his run).
func _rush_grit(at: Vector3, hz: float, dir: Vector3) -> CPUParticles3D:
	var d := CPUParticles3D.new()
	d.position = at
	d.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	d.emission_box_extents = Vector3(0.25, 0.01, hz)
	d.direction = dir
	d.amount = 12
	d.lifetime = 0.55
	d.spread = 25.0
	d.initial_velocity_min = 1.2
	d.initial_velocity_max = 2.6
	d.gravity = Vector3(0, -12, 0)
	d.scale_amount_min = 0.5
	d.scale_amount_max = 1.2
	d.color = Color(0.34, 0.29, 0.23)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var qm := QuadMesh.new()
	qm.size = Vector2(0.06, 0.06)
	qm.material = m
	d.mesh = qm
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.emitting = true
	return d


## The crack his stamping runs across the floor: a jagged dark line, widest at his hooves,
## with short branches; grow(f) shows it out to f of its length.
class _RushCrack extends MeshInstance3D:
	var pts: Array[Vector3] = []      ## the main line, then branches (each a pair start..end)
	var widths: Array[float] = []
	var branches: Array = []          ## [index on the main line, end point]
	var mat: StandardMaterial3D

	func _init(length: float) -> void:
		var z := 0.0
		var x := 0.0
		while z < length:
			pts.append(Vector3(x, 0, z))
			widths.append(lerpf(0.13, 0.035, z / length))
			z += randf_range(0.3, 0.6)
			x = clampf(x + randf_range(-0.22, 0.22), -0.35, 0.35)
			if randf() < 0.3 and z > 0.6:
				var side := 1.0 if randf() < 0.5 else -1.0
				branches.append([pts.size() - 1, Vector3(x + side * randf_range(0.25, 0.6), 0, z + randf_range(-0.1, 0.4))])
		pts.append(Vector3(x, 0, length))
		widths.append(0.02)
		mesh = ImmediateMesh.new()
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.06, 0.045, 0.035, 0.9)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 1.0

	func grow(f: float) -> void:
		var im: ImmediateMesh = mesh
		im.clear_surfaces()
		var upto := f * pts[pts.size() - 1].z
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
		var any := false
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			if a.z >= upto:
				break
			if b.z > upto:
				b = a.lerp(b, (upto - a.z) / (b.z - a.z))
			_seg(im, a, b, widths[i], widths[i + 1])
			any = true
		for br in branches:
			var a: Vector3 = pts[br[0]]
			if a.z + 0.3 < upto:
				_seg(im, a, br[1], widths[br[0]] * 0.6, 0.01)
		if not any:
			_seg(im, Vector3.ZERO, Vector3(0, 0, 0.01), 0.0, 0.0)
		im.surface_end()

	func _seg(im: ImmediateMesh, a: Vector3, b: Vector3, wa: float, wb: float) -> void:
		var side := Vector3(b.z - a.z, 0, a.x - b.x).normalized()
		var v := [a - side * wa, a + side * wa, b + side * wb, b - side * wb]
		for k in [0, 1, 2, 0, 2, 3]:
			im.surface_set_normal(Vector3.UP)
			im.surface_add_vertex(v[k])

	func fade(t: float) -> void:
		mat.albedo_color.a = 0.9 * (1.0 - t)


func _rush_end() -> void:
	_rush = 0
	if _rush_mark and is_instance_valid(_rush_mark):
		# The dust settles; the crack fades away over a few seconds.
		var m := _rush_mark
		var tw: Tween = m.get_meta("tw", null)
		if tw and tw.is_valid():
			tw.kill()
		var t2 := m.create_tween()
		for c in m.get_children():
			if c is CPUParticles3D:
				c.emitting = false
			elif c is _RushCrack:
				t2.tween_method(c.fade, 0.0, 1.0, 3.0).set_delay(1.5)
		t2.tween_callback(m.queue_free)
	_rush_mark = null


func _rush_hit_player() -> void:
	_charge_hit = true
	if OS.get_cmdline_user_args().has("--dungeon"):
		print("RUSH hit the hero")      # test
	var p := World.player
	_hit_player(75.0, "Bull Rush")
	var side := Vector3(-_rush_dir.z, 0, _rush_dir.x)
	if side.dot(p.global_position - global_position) < 0.0:
		side = -side
	p.knockback((_rush_dir + side * 0.8).normalized() * 9.0)
	p.stats.stun(1.0, "Knocked Down")
	_rush_end()


## Ran into something: a column cracks (MazePillar), he stands dazed (defense lower).
func _rush_impact(col: Object) -> void:
	var pillar: MazePillar = col.get_meta("pillar") if col and col.has_meta("pillar") else null
	var dir := _rush_dir
	_rush_end()
	var daze := RUSH_DAZE if pillar else 2.5
	stats.stun_until = Combatant.now() + daze
	stats.stun_name = "Stunned"
	stats.add_buff("dazed", daze, {"defense": 0.6})
	Audio.sfx("stone_crash", 2.0)
	if pillar:
		pillar.crash(self, dir)
	if OS.get_cmdline_user_args().has("--dungeon"):
		print("RUSH impact: %s (pillar hits %d)" % ["column" if pillar else "wall", pillar.hits if pillar else 0])      # test


## Living statues: they move only while the hero isn't looking (off the screen, or behind a
## wall); seen, they stand frozen mid-step (in a melee with the hero they fight). Idle, they stand like
## the statues they look like.
var _statue_still := false
var _statue_check := 0
var _statue_age := 0


func _statue_process(_t: float) -> void:
	_statue_age += 1
	_statue_check -= 1
	var dist := global_position.distance_to(World.player.global_position) if World.player else 99.0
	# In a melee with the hero (within his weapon's reach of it and a little), it fights even when
	# seen: frozen there, it stood just out of its own reach while the hero hit it from his.
	var melee := state == State.CHASE and dist < Player.MELEE_RANGE + float(data.radius) + 0.5
	if _statue_check <= 0:
		_statue_check = 4
		_statue_still = state == State.IDLE or (state == State.CHASE and not melee and _watched())
	if melee:
		_statue_still = false
	if humanoid and _statue_age > 20:
		humanoid.anim.tree.active = not _statue_still or stats.dead


func _watched() -> bool:
	var cam := get_viewport().get_camera_3d()
	var p := World.player
	if cam == null or p == null or p.stats.dead:
		return false
	if not cam.is_position_in_frustum(global_position + Vector3(0, 1.0, 0)):
		return false
	var dg: Dungeon = World.dungeon
	return dg == null or dg.open_between(p.global_position, global_position)


const AVALANCHE_WARN := 1.6
const CHILL_MAX := 5
var _chill := 0


## The Efreet's body: flames and smoke round the hips and down the legs (a fire genie from the
## waist down).
func _fire_body() -> void:
	for b in [["Hips", 0.7, Vector3(0, -0.1, 0)], ["LeftLowerLeg", 0.5, Vector3.ZERO], ["RightLowerLeg", 0.5, Vector3.ZERO], ["LeftFoot", 0.45, Vector3.ZERO], ["RightFoot", 0.45, Vector3.ZERO]]:
		var f := DungeonEntrance.flames(float(b[1]), [Color(1.0, 0.45, 0.12), Color(0.5, 0.06, 0.02)])
		f.local_coords = false
		var att := humanoid.attach_to_bone(String(b[0]), f, b[2])
		if att == null:
			f.queue_free()
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.5, 0.2)
	glow.light_energy = 2.0
	glow.omni_range = 6.0
	glow.position.y = 1.0
	add_child(glow)


## The djinn (GoldenLamp): a spirit from the waist down. The legs shrink into the hips
## (SpiritLegs) and a wisp of blue smoke tapers down from the waist in their place, curling back
## (shaders/djinn_tail); blue wisps rise off it, the skin glows a little, a blue light round him.
## He hovers DJINN_HOVER m up, bobbing (_animate), and comes apart in blue shards when he falls.
const DJINN_HOVER := 0.4
const DJINN_BLUE := Color(0.4, 0.65, 1.0)
var _tail: MeshInstance3D


func _djinn_body() -> void:
	var sk := humanoid._skel
	var legs := SpiritLegs.new()
	sk.add_child(legs)
	if humanoid._skin_mat:
		humanoid._skin_mat.set_shader_parameter("glow", 0.35)
	# The hips in the humanoid's own space (rest pose): where the smoke starts.
	var xf := Transform3D()
	var n: Node = sk
	while n and n != humanoid:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	var hip := xf * sk.get_bone_global_rest(sk.find_bone("Hips")).origin
	_tail = MeshInstance3D.new()
	_tail.mesh = _djinn_tail_mesh()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/djinn_tail.gdshader")
	_tail.material_override = m
	_tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tail.position = hip
	humanoid.add_child(_tail)
	for k in 2:
		var f := DungeonEntrance.flames(0.32 - 0.08 * k, [Color(0.18, 0.4, 0.95), Color(0.05, 0.12, 0.5)])
		f.local_coords = false
		f.amount = 10
		f.position = Vector3(0, -0.35 - 0.3 * k, 0.05 + 0.08 * k)
		_tail.add_child(f)
	var glow := OmniLight3D.new()
	glow.light_color = DJINN_BLUE
	glow.light_energy = 1.4
	glow.omni_range = 5.0
	glow.position.y = 1.2
	add_child(glow)


## The tail's tube: rings from the waist (a little above the hips, under the sash) down and
## back, narrowing to a point. UV.x round, UV.y down it (0..1).
static func _djinn_tail_mesh() -> ArrayMesh:
	const RINGS := 18
	const SIDES := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in RINGS + 1:
		var t := float(i) / RINGS
		var c := Vector3(sin(t * PI) * 0.05, 0.02 - t * 0.95, t * t * 0.42)      # (down, then curling back)
		var r := 0.23 * pow(1.0 - t, 0.8) + 0.01
		if t < 0.15:
			r *= 0.92 + 0.08 * sin(t / 0.15 * PI * 0.5)                     # (rounded in at the waist)
		for j in SIDES + 1:
			var a := TAU * float(j) / SIDES
			var dir := Vector3(cos(a), 0, sin(a))
			st.set_normal(dir)
			st.set_uv(Vector2(float(j) / SIDES, t))
			st.add_vertex(c + dir * r * Vector3(1.0, 1.0, 0.85))
	for i in RINGS:
		for j in SIDES:
			var a0 := i * (SIDES + 1) + j
			var b0 := a0 + SIDES + 1
			st.add_index(a0)
			st.add_index(b0)
			st.add_index(a0 + 1)
			st.add_index(a0 + 1)
			st.add_index(b0)
			st.add_index(b0 + 1)
	return st.commit()


func _avalanche() -> void:
	var p := World.player
	var spots: Array[Vector3] = [p.global_position]
	for k in 2:
		var a := randf() * TAU
		spots.append(p.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 3.8))
	for q in spots:
		Icicle.drop(self, q, AVALANCHE_WARN)


func _deep_chill(t: float) -> void:
	var p := World.player
	if p == null or p.stats.dead:
		return
	var v := Vector2(p.velocity.x, p.velocity.z).length()
	if p.stats.warded():
		_chill = 0                         # (Divine Shield: the cold starts over after it)
	elif v < 0.8:
		_chill += 1
	else:
		_chill = maxi(0, _chill - 2)
	if _chill <= 0:
		p.stats.buffs.erase("chill")
		return
	_chill = mini(_chill, CHILL_MAX)
	p.stats.add_buff("chill", 1.6, {"speed": 1.0 - 0.1 * _chill})


const SANDSTORM_TIME := 6.0
const SANDSTORM_R := 5.0


## The Anubite Warden's sandstorm: sand whirling round him (SpellFx-like particles on him) and a
## tick every second for its time.
func _sandstorm() -> void:
	var fx := CPUParticles3D.new()
	fx.amount = 320
	fx.lifetime = 1.6
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	fx.emission_ring_axis = Vector3.UP
	fx.emission_ring_radius = SANDSTORM_R * 0.8
	fx.emission_ring_inner_radius = 1.0
	fx.emission_ring_height = 0.4
	fx.direction = Vector3.UP
	fx.spread = 25.0
	fx.gravity = Vector3(0, 0.6, 0)
	fx.initial_velocity_min = 0.5
	fx.initial_velocity_max = 1.6
	fx.orbit_velocity_min = 0.35
	fx.orbit_velocity_max = 0.6
	fx.scale_amount_min = 0.4
	fx.scale_amount_max = 1.3
	var grad := Gradient.new()
	grad.set_color(0, Color(0.46, 0.33, 0.18, 0.0))
	grad.add_point(0.25, Color(0.46, 0.33, 0.18, 0.5))
	grad.set_color(grad.get_point_count() - 1, Color(0.38, 0.27, 0.15, 0.0))
	fx.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.3)                 # streaks of sand, not puffs
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = DungeonEntrance._flame_material().albedo_texture
	q.material = m
	fx.mesh = q
	fx.position.y = 0.3
	add_child(fx)
	for i in int(SANDSTORM_TIME):
		get_tree().create_timer(0.5 + i, false).timeout.connect(_sandstorm_tick)
	get_tree().create_timer(SANDSTORM_TIME, false).timeout.connect(func():
		fx.emitting = false
		get_tree().create_timer(fx.lifetime + 0.1, false).timeout.connect(fx.queue_free))


func _sandstorm_tick() -> void:
	var p := World.player
	if stats.dead or p == null or p.stats.dead or state != State.CHASE:
		return
	var d := Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
	if d > SANDSTORM_R:
		return
	var r := stats.roll_damage_elem(p.stats, 16.0, "Physical")
	p.stats.take_periodic(r.amount, r.crit, stats)
	p.stats.add_buff("sandstorm", 1.3, {"speed": 0.6})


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
			_hit_player(30.0, "", false)
			p.stats.slow(4.0, 0.7))
	if humanoid:
		humanoid.anim.play_shot("attack1")


## The next blow's clip: a spear only thrusts.
func _attack_clip() -> String:
	return "attack3" if data.get("weapon", "") == "spear" else ["attack1", "attack2", "attack3"][randi() % 3]


func _auto_attack() -> void:
	if shoots() and _smoke_cut():
		return                           # (Smoke Screen: no shot in or out of it)
	if shoots():
		# Casters shoot a bolt instead of hitting (Frost Wisp: ice shard).
		var p := World.player
		if data.get("bow", false):
			_shoot_arrow(p)
			return
		if OS.get_cmdline_user_args().has("--dmg-log"):
			print("BOLT t=%.2f %s" % [Combatant.now(), data.name])      # test
		Projectile.spell(global_position + Vector3(0, float(data.get("float", 1.0)), 0), p, String(data.get("element", "Ice")), func():
			if stats.dead or p.stats.dead:
				return
			var r := stats.roll_spell(p.stats, Rules.swing_power(stats.swing_time), String(data.get("element", "Ice")))
			p.stats.take_damage(r.amount, r.crit, stats))
		return
	var delay := _strike()
	if humanoid:
		var clip: String = _attack_clip()
		humanoid.anim.play_shot(clip)
		delay = CharAnimator.impact(clip)
	if data.has("ranged") and OS.get_cmdline_user_args().has("--dmg-log"):
		print("MELEE t=%.2f %s" % [Combatant.now(), data.name])      # test
	_hit_later(delay, Rules.swing_power(stats.swing_time), "")


## An archer's arrow: the string drawn (Humanoid.bow_shot), then it flies; physical, like a blow.
func _shoot_arrow(p: Player) -> void:
	_loose_arrow(p, func(): return p.stats.dead or state != State.CHASE, func():
			if not p.stats.dead and is_instance_valid(stats):
				_hit_player(Rules.swing_power(stats.swing_time), "", false))


## The string drawn, then the arrow off to `at` (not if `off` says so by then, or it is stunned or dead).
func _loose_arrow(at: Node3D, off: Callable, on_hit: Callable) -> void:
	var loose := humanoid.bow_shot() if humanoid else 0.0
	get_tree().create_timer(loose, false).timeout.connect(func():
		if stats.dead or stats.stunned() or not is_instance_valid(at) or off.call():
			return
		Audio.sfx("bow_shot%d" % (randi() % 3 + 1), -8.0)
		Projectile.arrow(global_position + Vector3(0, 1.4, 0) - global_transform.basis.z * 0.5, at, on_hit))


const METEOR_RADIUS := 6.0


## The red dragon's Meteor Rain coming down on `at` (warned by its ring): two waves that hurt the
## hero if he is still inside, and set him burning.
func _frost_nova(at: Vector3) -> void:
	if stats.dead:
		return
	SpellFx.frost_nova(at, FROST_NOVA_RADIUS)
	var pl := World.player
	if pl == null or pl.stats.dead or Vector2(pl.global_position.x - at.x, pl.global_position.z - at.z).length() > FROST_NOVA_RADIUS:
		return
	var r := stats.roll_spell(pl.stats, 45.0, "Ice")
	pl.stats.take_damage(r.amount, r.crit, stats)
	pl.stats.root(FROST_NOVA_HOLD, "Frozen Solid")
	# Frozen solid to be seen: ice crystals up round the hero's legs while it holds.
	SpellFx.bind_feet(pl, FROST_NOVA_HOLD, "ice", 1.5)


func _meteor_rain(at: Vector3) -> void:
	if stats.dead:
		return
	SpellFx.hellfire(at, METEOR_RADIUS, Callable(), 14, 1.4)
	for k in 2:
		get_tree().create_timer(0.5 + 0.7 * k, false).timeout.connect(_meteor_hit.bind(at))


func _meteor_hit(at: Vector3) -> void:
	var pl := World.player
	if stats.dead or pl == null or pl.stats.dead or Vector2(pl.global_position.x - at.x, pl.global_position.z - at.z).length() > METEOR_RADIUS:
		return
	var r := stats.roll_spell(pl.stats, 55.0, "Fire")
	pl.stats.take_damage(r.amount, r.crit, stats)
	_dot_on(pl, "burn", 6.0, DOT_POWER, "Fire")
const FROST_NOVA_RADIUS := 10.0
const FROST_NOVA_WARN := 1.6       ## s of frost creeping over the ground first (7 m/s: out from melee in time)
const FROST_NOVA_HOLD := 3.0


## Damage over time on the hero for others (DragonBreath: the breath's sting, the poison fog).
func dot_on(p: Player, dot: String, duration: float, power: float, element := "") -> void:
	_dot_on(p, dot, duration, power, element)


var _skel: Skeleton3D
var _head_bone := -2
var _head_len := 0.0
var _snout_bone := -1


## Where its mouth is now (a dragon's breath leaves from it): the rig's snout tip (bone "Snout"),
## else past the end of its head bone (its tip a share of the body's length out along it), else in
## front of the body, up high.
func mouth() -> Vector3:
	if _head_bone == -2:
		_head_bone = -1
		if _visual:
			var sks := _visual.find_children("*", "Skeleton3D", true, false)
			if not sks.is_empty():
				_skel = sks[0]
				_snout_bone = _skel.find_bone("Snout")
				_head_bone = _skel.find_bone("Head")
		_head_len = 0.0
	if _skel and is_instance_valid(_skel) and _snout_bone >= 0:
		return (_skel.global_transform * _skel.get_bone_global_pose(_snout_bone)).origin
	if _skel and is_instance_valid(_skel) and _head_bone >= 0:
		var gp := _skel.global_transform * _skel.get_bone_global_pose(_head_bone)
		if _head_len == 0.0:
			_head_len = 0.08 * _model_length()
		return gp.origin + gp.basis.y.normalized() * _head_len
	return global_position + Vector3(0, maxf(1.0, _plate_y0 * 0.7), 0) - global_basis.z * float(data.radius)


## The model's length front to back (m, as shown).
func _model_length() -> float:
	var aabb := AABB()
	var first := true
	for mi: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var b := mi.global_transform * mi.mesh.get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	return maxf(aabb.size.x, aabb.size.z)


## A creature's blow: its attack clip, or the procedural lunge. Returns when it lands (s).
func _strike() -> float:
	if _canim:
		_canim.shot("attack")
		return _canim.impact("attack")
	_lunge = 1.0
	return 0.17                          # the lunge's furthest point


## A blow that lands `delay` s from now (at the swing's impact), if both are still standing
## and the hero is still in reach (else a whoosh).
const THUNDER_CLAP_RADIUS := 8.0


func _hit_later(delay: float, power: float, label: String) -> void:
	get_tree().create_timer(delay, false).timeout.connect(func():
		var p := World.player
		if stats.dead or state != State.CHASE or p == null or p.stats.dead or stats.stunned() or controller != null or commander != null:
			return
		if p.global_position.distance_to(global_position) > float(data.reach) + 2.5:
			Audio.sfx("miss", -8.0)
			return
		_hit_player(power, label))


## Damage over time on the hero (poison, bleeding, burning, disease, Life Drain): each tick a
## set amount, rolled once from this enemy's Attack against his Defense (an element: its Magic
## against his Resistance), no crits. (It was a share of the hero's health: ticks of 1.5-2
## swings, as hard on a plated warrior as on a mage.)
const DOT_POWER := 10.0


func _dot_on(p: Player, dot: String, duration: float, power: float, element := "", drain := false) -> void:
	if p == null or p.stats.dead:
		return
	var r := stats.roll_spell(p.stats, power, element) if element != "" else stats.roll_damage(p.stats, power)
	var amount: int = r.amount
	if r.crit:
		amount = roundi(amount / Rules.CRIT_ABILITY)
	p.stats.add_dot_amount(dot, maxi(1, roundi(duration / Combatant.TICK)), amount, stats, drain)


func _hit_player(power: float, label: String, melee := true) -> void:
	var p := World.player
	if p == null or p.stats.dead:
		return
	if melee and p.stats.has_buff("evasion") and randf() < Player.EVASION:
		# The rogue's Evasion: most blows go past him.
		World.float_text(p.global_position + Vector3(0, 2.0, 0), "Dodge", Color(0.8, 0.8, 0.8), 36, p)
		Audio.sfx("miss", -6.0)
		return
	var r := stats.roll_damage(p.stats, power, label == "")
	# Crushing blow (a white swing from two or more levels above him): half again as hard.
	var lv := stats.level - p.stats.level
	if melee and label == "" and not r.crit and randf() < Combatant.crush_chance(lv):
		r.amount = roundi(r.amount * Combatant.CRUSH_MULT)
		World.float_text(p.global_position + Vector3(0, 2.3, 0), "Crushing", Color(1.0, 0.45, 0.3), 30, p)
	if melee:
		r.amount = p.holy_block(r.amount, self)      # (the paladin's Holy Shield)
	stats.melee_hit = melee
	p.stats.take_damage(r.amount, r.crit, stats)
	stats.melee_hit = false
	Audio.hit(hit_sound(), r.crit, -3.0, p.surface())


## What this enemy's blows sound like: a humanoid's weapon (fists: a club's thud), a beast's
## claws or bite.
## What a blow on this enemy lands on (Audio.hit): flesh by default (beasts; leather, hides
## and cloth), armor, bone, an insect's shell, or a spirit's body of light.
const SURFACES := {"knight": "metal", "baron": "metal", "foot_soldier": "metal", "hoplite": "metal", "living_statue": "bone", "tomb_guardian": "metal", "mummy": "bone",
	"spider": "chitin", "scorpion": "chitin", "sandworm": "chitin", "scarab": "chitin", "crab": "chitin",
	"frost_wisp": "spirit", "ember_spirit": "spirit", "wind_spirit": "spirit"}


func surface() -> String:
	return String(SURFACES.get(kind, "flesh"))


## Weapons that sound like another kind when they hit.
const HIT_AS := {"cutlass": "sword", "scimitar": "sword", "spear": "dagger", "cleaver": "axe"}


func hit_sound() -> String:
	if data.has("hits"):
		return String(data.hits)         # (a creature with a weapon in its rig: the cyclops's club)
	if humanoid:
		var w := String(data.get("weapon", "club"))
		return String(HIT_AS.get(w, w))
	return "claw" if kind in ["bear", "scorpion", "crab"] else "bite"


## Champion modifiers in a fight.
func _champion_process(t: float, dist: float) -> void:
	match modifier:
		"Burning":
			# A fire aura: the hero takes Fire damage every 3 s within 5 m.
			if dist < 5.0 and t >= _aura_at:
				_aura_at = t + 3.0
				var r := stats.roll_spell(World.player.stats, 20.0, "Fire")
				World.player.stats.take_damage(r.amount, r.crit, stats)
		"Shielded":
			# A shield absorbing a quarter of the health, back 30 s after it breaks (it came back
			# full every 30 s, broken or not). A boss's a tenth: its health is far greater, and a
			# quarter of it every 30 s outlasted what a hero of its level could deal.
			if stats.absorb > 0:
				_shield_at = t + 30.0
			elif t >= _shield_at:
				_shield_at = t + 30.0
				stats.absorb = roundi(stats.max_hp * (0.1 if rank == "boss" else 0.25))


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
			World.float_text(text_point(), "%s broken" % String(cc).capitalize(), Color(0.85, 0.85, 0.85), 28, self)
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("DMG %d %s t=%.2f" % [amount, "white" if stats.last_hit_auto else "yellow", Combatant.now()])      # test
	_last_hurt = Combatant.now()
	if modifier == "Thorned" and not stats.reflected and source and source.body is Player and source.body.global_position.distance_to(global_position) < 4.0:
		# Thorns: 6% of melee damage goes back to the attacker.
		source.reflect(maxi(1, amount * 6 / 100), stats)
	_flinch = 1.0
	if stats.text_group != "":
		World.group_text(text_point(), amount, stats.text_group, Color(1, 0.86, 0.15), 48, self)
	else:
		World.float_text(text_point(), str(amount), Color(1, 1, 1) if stats.last_hit_auto else Color(1, 0.86, 0.15), 70 if crit else 48, self, crit)     # (a crit: bigger and sticky, no "!")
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
var guard_foe: Node3D             ## the guard it fights instead of the hero (Villager), or a warlock's imp, a shaman's totem, or null


func turn_on_guard(g: Node3D) -> void:
	guard_foe = g
	if state == State.IDLE:
		state = State.CHASE


## Still fighting that guard: he's there, alive and still after it. (A fallen hunter's beast
## kept its foe, and the monsters went on striking its body: dead, it is let go.)
func _fighting_guard() -> bool:
	if guard_foe == null:
		return false
	if not is_instance_valid(guard_foe) or guard_foe.get("_foe") != self \
			or (guard_foe.get("stats") is Combatant and (guard_foe.get("stats") as Combatant).dead):
		guard_foe = null
		return false
	return true


## The nameplate bar's colour: yellow for creatures that only defend themselves, orange for
## champions, red for the hostile; grey once the guards have struck it.
func plate_color() -> Color:
	if guard_hit:
		return Color(0.5, 0.5, 0.5)
	if controller != null:
		return Color(0.25, 0.75, 0.3)         # under Mind Control: on his side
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
	# Killed by one under the priest's Mind Control: his kill (experience, loot, quests).
	if killer and killer.body is Enemy and (killer.body as Enemy).controller != null:
		killer = (killer.body as Enemy).controller.stats
	elif killer and killer.body is Enemy and is_instance_valid((killer.body as Enemy).commander):
		killer = (killer.body as Enemy).commander.stats          # (by one under his Dark Command too)
	if commander != null:
		if is_instance_valid(commander):
			if commander.has_passive("Mass Psychosis"):
				commander.cooldowns.erase("dark_command")          # dead while it lasted: ready again
		_end_command()
	if pet_of == null:
		_drop_control()
	state = State.DEAD
	_cast = {}
	_rush_end()
	if humanoid:
		humanoid.set_panic(false)
		humanoid.bow_drop()
		humanoid.anim.tree.active = true       # (a living statue frozen mid-step)
	_swarm_count()
	_rage_fx_off(true)                    # (an enraged beast falls at its own size)
	_base_scale = _model.scale if _model else Vector3.ONE   # (an unprepared one, far off)
	_died_at = Combatant.now()
	nameplate.visible = false
	collision_layer = 0
	if humanoid and _tail:
		# The djinn comes apart: blue shards, nothing left lying.
		SpellFx.Shatter.burst(global_position + Vector3(0, 1.4, 0), DJINN_BLUE, 1.6)
		_model.visible = false
	elif humanoid:
		humanoid.anim.set_move("death")
	if _canim:
		_canim.die()
	# Plaguebringer: the hero's Wither and Siphon Life on it pass on to enemies near it (whoever
	# struck the last blow).
	var plague := {}
	for id in Player.WARLOCK_DOTS:
		var dd: Dictionary = stats.dots.get(id, {})
		if not dd.is_empty() and is_instance_valid(dd.source) and dd.source.body is Player:
			plague[dd.source.body] = plague.get(dd.source.body, []) + [id]
	for p: Player in plague:
		p.plague_spread(self, plague[p])
	if killer and killer.body is Player and not guard_hit:
		(killer.body as Player).on_kill(self)
	elif guard_hit:
		World.float_text(text_point(), "Guards' kill", Color(0.7, 0.7, 0.7), 32, self)


## Mind Control (priest, level 7): `controller` the priest it fights for, or null. It goes for
## his target (an enemy), else the nearest enemy in the fight, and keeps near him when there is
## none; an enemy it strikes may turn on it (guard_foe: it has to point back, `_foe`). His blows
## and spells can't hurt it (Combatant.take_damage). When the fight ends (Player._mc_process) it
## is let go and walks back home. Its kills are his.
var controller: Player
var _foe: Enemy
var _mc_fx: Node3D
var _mc_pick := 0.0
const MC_FOLLOW := 3.5              ## m from the priest it keeps, with nothing to fight
const MC_REACH := 30.0              ## m from the priest it looks for enemies
const MC_DRAW := 0.35               ## chance an enemy it strikes turns on it
const MC_POWER := 1.5               ## its damage and attack speed while controlled

## A hunter's tamed beast (Tame Beast, Player.pet): it fights for him as under Mind Control
## (controller), but for good: it follows him everywhere, never goes home or respawns, attacks
## PET_ATTACK_SPEED times as fast, and takes his level and the stats of his gear
## (sync_pet). Dead, it lies until revived (revive_pet).
var pet_of: Player
const PET_GIVE_UP := 6.0
const PET_SPEED := 1.5                ## a hunter's beast runs 50% faster than in the wild
var _pet_foe_was: Enemy
var _pet_busy_at := 0.0
var _pet_shunned := {}               ## instance id: time a beast leaves that foe be till (out of reach)
var pet_order: Enemy                ## a pet: the foe Pet Attack sent it at (till it dies or gets away)
const PET_ATTACK_SPEED := 1.5
## A beast's damage, always (Combatant.damage_bonus: a base factor; buffs such as Beast Master's
## enrage multiply on top of it, never added to it).
const PET_DAMAGE := 1.05               ## (1.5, then -30%)
## Beast Master (hunter passive, level 10): each of the beast's hits has BEAST_RAGE_CHANCE to
## enrage it for BEAST_RAGE_TIME s (another +50% attack speed, double damage); it takes
## BEAST_GUARD times the damage, always.
const BEAST_RAGE_CHANCE := 0.3
const BEAST_RAGE_TIME := 12.0
const BEAST_GUARD := 0.7


func make_pet(p: Player) -> void:
	pet_of = p
	controller = p
	no_respawn = true
	_foe = null
	guard_foe = null
	state = State.CHASE
	stats.swing_time = float(data.swing) / PET_ATTACK_SPEED
	stats.damage_bonus = PET_DAMAGE
	sync_pet()
	if _plate_name:
		_plate_name.text = plate_name()
	if _plate_bar:
		_plate_bar.set_instance_shader_parameter("color", plate_color())


## The hunter's level and his gear's stats (not its mana), health kept in proportion.
func sync_pet() -> void:
	if pet_of == null or not is_instance_valid(pet_of):
		return
	var frac := float(stats.hp) / float(maxi(1, stats.max_hp))
	stats.level = pet_of.stats.level
	var g: Dictionary = pet_of.stats.gear.duplicate()
	g.erase("mana")
	stats.gear = g
	stats.recompute()
	stats.taken_mult = BEAST_GUARD if pet_of.has_passive("Beast Master") else 1.0
	stats.damage_bonus = PET_DAMAGE
	if not stats.dead:
		stats.hp = clampi(roundi(frac * stats.max_hp), 1, stats.max_hp)


## A hit of the beast's landed: Beast Master may enrage it.
func _pet_hit() -> void:
	_pet_busy_at = Combatant.now()
	if pet_of and is_instance_valid(pet_of) and pet_of.has_passive("Beast Master") and randf() < BEAST_RAGE_CHANCE:
		if not stats.has_buff("beast_enrage"):
			World.float_text(World.text_point(self), "Enraged", Color(1.0, 0.45, 0.3), 30, self)
			_rage_fx_on()
		stats.add_buff("beast_enrage", BEAST_RAGE_TIME, {"damage": 2.0, "attack_speed": 1.5})


## The enrage, seen: the beast flushes red and swells RAGE_GROW bigger (springing up) for as long
## as it lasts, and a grim mask, black and red, bursts up over its head with a shake the moment
## it flares. Back to itself when the enrage runs out (or at once when it dies).
const RAGE_GROW := 1.15
const RAGE_TINT_SHADER := """shader_type spatial;
render_mode blend_mul, unshaded, depth_draw_never;
uniform float amount = 0.0;
void fragment() {
	ALBEDO = mix(vec3(1.0), vec3(0.95, 0.2, 0.14), amount);
}
"""
const RAGE_RIM_SHADER := """shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never;
uniform float amount = 0.0;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = vec3(0.6, 0.04, 0.01) * f * amount * (0.7 + 0.3 * sin(TIME * 8.0));
}
"""
## The mask: drawn in the shader on a camera-facing quad (tilt: its shake, fade: its alpha).
const RAGE_MASK_SHADER := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, blend_mix;
uniform float tilt = 0.0;
uniform float fade = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float k = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(k, 0, 0, 0), vec4(0, k, 0, 0), vec4(0, 0, k, 0), vec4(0, 0, 0, 1));
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.2;
	p.y = -p.y;
	p = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * p;
	// The face: broad at the brow, narrowing to a pointed chin.
	float rx = mix(0.5, 0.8, smoothstep(-0.95, 0.35, p.y));
	float d = length(vec2(p.x / rx, (p.y - 0.05) / 0.9)) - 1.0;
	// Horns, curling up and out from the brow.
	vec2 h = vec2(abs(p.x) - 0.5, p.y - 0.55);
	float hy = clamp(h.y / 0.45, 0.0, 1.0);
	float horn = step(0.0, h.y) * step(h.y, 0.45) * step(abs(h.x - 0.25 * hy * hy - 0.05) , 0.13 * (1.0 - hy));
	float face = step(d, 0.0);
	float rim = face * smoothstep(-0.1, -0.03, d);
	// Slit eyes slanting down to the nose: an angry glare.
	vec2 e = vec2(abs(p.x) - 0.3, p.y - 0.12);
	float a = -0.5;
	e = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * e;
	float eye = length(vec2(e.x / 0.2, e.y / 0.06));
	// A heavy brow over each eye.
	float brow = step(abs(e.y - 0.11), 0.035) * step(abs(e.x), 0.24);
	// A wide grimace with jagged teeth.
	float my = p.y + 0.48 - 0.25 * p.x * p.x;
	float teeth = abs(fract(p.x * 5.0 + 0.5) - 0.5) * 0.3;
	float mouth = step(abs(p.x), 0.4) * step(abs(my), 0.085) * step(teeth - 0.06, my) * step(my, 0.06 - teeth);
	// A red war-stripe down the brow.
	float stripe = step(abs(p.x), 0.035) * step(0.3, p.y) * step(p.y, 0.8);
	vec3 col = mix(vec3(0.015, 0.008, 0.01), vec3(0.06, 0.012, 0.012), smoothstep(-0.9, 0.8, p.y));
	col = mix(col, vec3(0.85, 0.05, 0.03), max(rim, stripe));
	col = mix(col, vec3(0.0), brow);
	col = mix(col, vec3(1.0, 0.25, 0.08), smoothstep(1.0, 0.6, eye));
	col = mix(col, vec3(1.0, 0.85, 0.5), smoothstep(0.45, 0.1, eye));
	col = mix(col, vec3(0.75, 0.04, 0.02), mouth);
	float hornc = horn * (1.0 - face);
	col = mix(col, mix(vec3(0.05, 0.01, 0.01), vec3(0.8, 0.06, 0.03), smoothstep(0.2, 1.0, hy)), hornc);
	float body = max(face, hornc);
	float glow = (1.0 - body) * exp(-max(d, 0.0) * 9.0) * 0.6;
	ALBEDO = mix(vec3(0.9, 0.05, 0.02), col, body);
	ALPHA = max(body, glow) * fade;
}
"""
static var _rage_shaders: Array[Shader] = []
var _raging := false
var _rage_base := Vector3.ZERO         ## _model's scale before the enrage (ZERO: none)
var _rage_tw: Tween
var _rage_mats: Array[ShaderMaterial] = []


func _rage_fx_on() -> void:
	if _model == null or stats.dead or _raging:
		return
	_raging = true
	if _rage_shaders.is_empty():
		for code in [RAGE_TINT_SHADER, RAGE_RIM_SHADER, RAGE_MASK_SHADER]:
			var sh := Shader.new()
			sh.code = code
			_rage_shaders.append(sh)
	if _rage_mats.is_empty():
		for i in 2:
			var m := ShaderMaterial.new()
			m.shader = _rage_shaders[i]
			_rage_mats.append(m)
		_rage_mats[0].next_pass = _rage_mats[1]
		_rage_amount(0.0)
	if _rage_base == Vector3.ZERO:
		_rage_base = _model.scale
	for gi: GeometryInstance3D in _model.find_children("*", "GeometryInstance3D", true, false):
		gi.material_overlay = _rage_mats[0]
	if _rage_tw:
		_rage_tw.kill()
	_rage_tw = create_tween().set_parallel()
	_rage_tw.tween_property(_model, "scale", _rage_base * RAGE_GROW, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_rage_tw.tween_method(_rage_amount, float(_rage_mats[0].get_shader_parameter("amount")), 1.0, 0.3)
	if _canim:
		_canim.shot("attack")              # (a snarl)
	_rage_mask()


func _rage_amount(v: float) -> void:
	for m in _rage_mats:
		m.set_shader_parameter("amount", v)


## The enrage over: shrinks back and the red fades (now: at once, as it dies).
func _rage_fx_off(now := false) -> void:
	if not _raging:
		return
	_raging = false
	if _rage_tw:
		_rage_tw.kill()
	if now:
		_rage_done()
		return
	_rage_tw = create_tween().set_parallel()
	_rage_tw.tween_property(_model, "scale", _rage_base, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_rage_tw.tween_method(_rage_amount, 1.0, 0.0, 0.5)
	_rage_tw.chain().tween_callback(_rage_done)


func _rage_done() -> void:
	if _raging:
		return
	if _rage_base != Vector3.ZERO and _model:
		_model.scale = _rage_base
	_rage_base = Vector3.ZERO
	_rage_amount(0.0)
	if _model:
		for gi: GeometryInstance3D in _model.find_children("*", "GeometryInstance3D", true, false):
			if gi.material_overlay == _rage_mats[0]:
				gi.material_overlay = null


## The grim mask right over its head (following the head as it moves): pops up big, shakes,
## holds, then rises and fades.
func _rage_mask() -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.8, 0.8)
	q.mesh = qm
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = _rage_shaders[2]
	q.material_override = m
	q.sorting_offset = 1.0
	q.top_level = true                     # (placed by hand: on its head as it moves)
	add_child(q)
	var follow := func(rise: float):
		if is_instance_valid(q) and not stats.dead:
			q.global_position = head_point() + Vector3(0, 0.45 * _model.scale.y + rise, 0)
	follow.call(0.0)
	q.scale = Vector3.ONE * 0.2
	var ride := q.create_tween()
	ride.tween_method(follow, 0.0, 0.0, 1.13)
	ride.tween_method(follow, 0.0, 0.4, 0.45)
	var tw := q.create_tween()
	tw.tween_property(q, "scale", Vector3.ONE * 1.3, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(q, "scale", Vector3.ONE, 0.12)
	for t in [0.22, -0.2, 0.15, -0.1, 0.0]:
		tw.tween_callback(m.set_shader_parameter.bind("tilt", t))
		tw.tween_interval(0.05)
	tw.tween_interval(0.6)
	tw.set_parallel()
	tw.tween_method(func(v: float): m.set_shader_parameter("fade", v), 1.0, 0.0, 0.45)
	tw.chain().tween_callback(q.queue_free)


## Back on its feet at `at` with `frac` of its health (Revive Beast).
func revive_pet(at: Vector3, frac: float) -> void:
	_respawn()
	global_position = at
	home = at
	stats.hp = clampi(roundi(stats.max_hp * frac), 1, stats.max_hp)
	nameplate.visible = true
	make_pet(pet_of)


## A wild one tamed: it is gone from where it stood (its tame twin takes its place, Player); it
## comes back in time as any slain monster does, with no kill, loot or experience for anyone.
func vanish_tamed() -> void:
	_drop_control()
	_end_command()
	_rush_end()
	stats.dead = true
	state = State.DEAD
	_died_at = Combatant.now()
	visible = false
	nameplate.visible = false
	collision_layer = 0


func can_mind_control() -> bool:
	return not stats.dead and controller == null and stats.tier in ["trash", "elite"] and champion == "" and rank == ""


func mind_control(p: Player) -> void:
	_end_command()
	controller = p
	_foe = null
	guard_foe = null
	_rush_end()
	_charge_until = 0.0
	_breath_until = 0.0
	if is_sheep():
		end_polymorph()
	state = State.CHASE
	_swing_at = Combatant.now() + 0.5
	stats.add_buff("mind_control", 3600.0, {"damage": MC_POWER, "attack_speed": MC_POWER})     # (on his side it fights harder)
	if _plate_bar:
		_plate_bar.set_instance_shader_parameter("color", plate_color())
	# A swirl of shadow over its head, as long as it lasts.
	_mc_fx = SpellFx.particles(26, 1.1, 0.12, Color(0.75, 0.45, 1.0, 0.9), Color(0.25, 0.05, 0.5, 0.0), true, 180.0,
		Vector2(0.1, 0.35), Vector3(0, 0.25, 0), 0.25)
	_mc_fx.local_coords = true
	add_child(_mc_fx)
	_mc_fx.global_position = aim_point() + Vector3(0, 0.55 * float(data.get("scale", 1.0)), 0)
	SpellFx.impact(aim_point(), "Dark", 0.9)
	World.float_text(text_point(), "Mind Control", SpellFx.SHADOW, 32, self)


## The fight over: it is itself again and goes back where it came from (no "Evade").
func release_control() -> void:
	if controller == null or pet_of:
		return
	_drop_control()
	if not stats.dead:
		World.float_text(text_point(), "Freed", Color(0.8, 0.8, 0.8), 28, self)
		state = State.RETURN


func _drop_control() -> void:
	if controller == null:
		return
	if controller.target == self:
		controller.set_target(null)
	controller = null
	_foe = null
	stats.buffs.erase("mind_control")
	if is_instance_valid(_mc_fx):
		_mc_fx.emitting = false
		get_tree().create_timer(1.2, false).timeout.connect(_mc_fx.queue_free)
	_mc_fx = null
	if _plate_bar:
		_plate_bar.set_instance_shader_parameter("color", plate_color())


## (`listed`: e comes from World.enemies itself, so the search through it is skipped: done for
## every candidate, a pet's foe search went through the whole list once per enemy, and with
## three zones loaded, 1,400 enemies, that took the game down to 5 FPS.)
func _mc_valid(e: Enemy, listed := false) -> bool:
	if pet_of and is_instance_valid(e) and Combatant.now() < float(_pet_shunned.get(e.get_instance_id(), 0.0)):
		return false
	if pet_of and is_instance_valid(e) and ((not listed and not World.enemies.has(e)) or e.global_position.distance_to(pet_of.global_position) > MC_REACH):
		return false                    # (a pet: only a foe where the hunter is, not one left outside a dungeon)
	return e != null and is_instance_valid(e) and e != self and e.controller == null and not e.stats.dead \
		and e.state != State.DEAD and e.visible and not e.is_sheep()


## Its foe: the priest's target, else the one it fights, else the nearest enemy in the fight.
func _mc_pick_foe() -> Enemy:
	if pet_order != null:
		if _mc_valid(pet_order):
			return pet_order                       # (a pet: the foe its hunter sent it at, Pet Attack)
		pet_order = null
	if pet_of and not pet_of.stats.in_combat() and not stats.in_combat():
		return null                                # (a pet out of a fight looks for none: only Pet Attack sends it)
	var tg = controller.target
	if pet_of and _mc_valid(_foe) and _foe.state == State.CHASE:
		# A pet keeps at its foe when the hunter targets another (it ran back and forth with
		# every new target); it turns on his new one only when that is within its reach, or on
		# Pet Attack.
		if tg is Enemy and tg != _foe and _mc_valid(tg) and tg.state == State.CHASE and _in_pet_reach(tg):
			return tg
		return _foe
	if tg is Enemy and _mc_valid(tg) and (pet_of == null or tg.state == State.CHASE):
		return tg                                  # (a pet: only one in the fight, not any he looks at)
	if _mc_valid(_foe) and _foe.state == State.CHASE:
		return _foe
	var best: Enemy = null
	var best_d := INF
	for o in World.enemies:
		if o.state != State.CHASE or not _mc_valid(o, true) or o.global_position.distance_to(controller.global_position) > MC_REACH:
			continue
		var d := o.global_position.distance_to(controller.global_position if pet_of else global_position)     # (a pet: nearest the hunter, like the imps)
		if d < best_d:
			best_d = d
			best = o
	return best


## Whether e is within this one's attack reach (as _mc_move strikes; a ranged one: its range).
func _in_pet_reach(e: Enemy) -> bool:
	var reach := float(data.reach) + 0.45 + float(e.data.get("radius", 0.5))
	if shoots():
		reach = float(data.ranged)
	var d := e.global_position - global_position
	d.y = 0.0
	return d.length() <= reach + 0.5


## The way it goes and how fast, under Mind Control: [direction, speed].
func _mc_move(dt: float, t: float) -> Array:
	if not is_instance_valid(controller) or controller.stats.dead:
		if pet_of:
			return [Vector3.ZERO, 0.0]           # (a pet waits by its fallen hunter)
		release_control()
		return [Vector3.ZERO, 0.0]
	if pet_of == null:
		stats.mark_combat()                       # (a pet out of a fight heals like the hunter)
	if stats.stunned():
		return [Vector3.ZERO, 0.0]
	# A new pick every 0.5 s, or at once when the foe falls or goes (not every frame while
	# there is none: the search goes through every enemy loaded).
	if t >= _mc_pick or (_foe != null and not _mc_valid(_foe)):
		_mc_pick = t + 0.5
		_foe = _mc_pick_foe()
	if pet_of and _foe != null:
		# A beast that neither lands a blow nor takes one for PET_GIVE_UP s (its foe out of
		# reach: over water, up a cliff) leaves it be for a while, so the fight can end.
		if _foe != _pet_foe_was:
			_pet_foe_was = _foe
			_pet_busy_at = t
		if t - maxf(_pet_busy_at, _last_hurt) > PET_GIVE_UP:
			_pet_shunned[_foe.get_instance_id()] = t + 15.0
			pet_order = null
			_foe = null
			_pet_foe_was = null
	if _raging and not stats.has_buff("beast_enrage"):
		_rage_fx_off()
	var run: float = data.speed * stats.move_factor() * (PET_SPEED if pet_of else 1.0)
	if pet_of and _foe == null:
		return _pet_heel(run)
	_pet_fought = _foe != null
	if _foe == null:
		var to := controller.global_position - global_position
		to.y = 0.0
		if to.length() > MC_FOLLOW:
			_steer_goal = controller.global_position
			return [to.normalized(), run * (1.3 if to.length() > 10.0 else 1.0)]
		return [Vector3.ZERO, 0.0]
	controller.stats.mark_combat()                # (his fight goes on while it fights)
	stats.mark_combat()
	var tf := _foe.global_position - global_position
	tf.y = 0.0
	var reach := float(data.reach) + 0.45 + float(_foe.data.get("radius", 0.5))
	if shoots():
		reach = float(data.ranged)
	if tf.length() > reach:
		_steer_goal = _foe.global_position
		_way_used = t
		return [tf.normalized(), run]
	_face(tf, dt, 10.0)
	if t >= _swing_at:
		_swing_at = t + stats.swing_time / stats.buff_mult("attack_speed")
		_mc_attack(_foe)
	return [Vector3.ZERO, 0.0]


## A beast at heel: it keeps to a spot beside the hunter, a little behind him (PET_HEEL_SIDE m to
## his left or right: a new side, at random, after every fight), at his own speed plus what
## closes the gap, so it walks along with him instead of running up, stopping and running again.
const PET_HEEL_SIDE := 1.8
const PET_HEEL_BACK := 0.7
var _pet_side := 1.0
var _pet_fought := false
## When he sets off, a beast at rest beside him follows after a moment, a different one each
## time (PET_HEEL_DELAY s): not in step with him like a shadow.
const PET_HEEL_DELAY := Vector2(0.15, 0.6)
var _heel_going := false
var _heel_wait := 0.0


func _pet_heel(run: float) -> Array:
	if _pet_fought:
		_pet_fought = false
		_pet_side = -1.0 if randf() < 0.5 else 1.0
	var hb := controller.global_basis
	var spot := controller.global_position + hb.x * _pet_side * PET_HEEL_SIDE + hb.z * PET_HEEL_BACK
	var to := spot - global_position
	to.y = 0.0
	var d := to.length()
	var hv := Vector3(controller.velocity.x, 0.0, controller.velocity.z)
	var now := Combatant.now()
	if hv.length() < 0.3:
		_heel_going = false
	elif not _heel_going:
		_heel_going = true
		if d < 1.5:                                 # (at rest beside him: a moment before it follows)
			_heel_wait = now + randf_range(PET_HEEL_DELAY.x, PET_HEEL_DELAY.y)
	if now < _heel_wait:
		return [Vector3.ZERO, 0.0]
	if hv.length() < 0.3 and d < 0.6:
		return [Vector3.ZERO, 0.0]                  # (there, and he stands still)
	_steer_goal = spot
	# His velocity and a pull toward the spot: a little ahead of it, it slows (not turning back).
	var v := hv + to / maxf(d, 0.001) * maxf(d - 0.2, 0.0) * 2.5
	var speed := minf(v.length(), run * (1.3 if d > 10.0 else 1.0))
	if speed < 0.2:
		return [Vector3.ZERO, 0.0]
	return [v.normalized(), speed]


func _mc_attack(foe: Enemy) -> void:
	if shoots() and data.get("bow", false):
		_loose_arrow(foe, func(): return foe.stats.dead or (controller == null and commander == null), func():
			if stats.dead or not is_instance_valid(foe) or foe.stats.dead:
				return
			var r := stats.roll_damage(foe.stats, Rules.swing_power(stats.swing_time), true)
			foe.stats.take_damage(r.amount, r.crit, stats)
			_pet_hit()
			_mc_draw(foe))
		return
	if shoots():
		var el := String(data.get("element", "Ice"))
		Projectile.spell(global_position + Vector3(0, float(data.get("float", 1.0)), 0), foe, el, func():
			if stats.dead or not is_instance_valid(foe) or foe.stats.dead:
				return
			var r := stats.roll_spell(foe.stats, Rules.swing_power(stats.swing_time), el)
			foe.stats.take_damage(r.amount, r.crit, stats)
			_pet_hit()
			_mc_draw(foe))
		return
	var delay := _strike()
	if humanoid:
		var clip: String = _attack_clip()
		humanoid.anim.play_shot(clip)
		delay = CharAnimator.impact(clip)
	var reach := float(data.reach) + 2.5 + float(foe.data.get("radius", 0.5))
	get_tree().create_timer(delay, false).timeout.connect(func():
		if stats.dead or (controller == null and commander == null) or stats.stunned() or not is_instance_valid(foe) or foe.stats.dead:
			return
		if foe.global_position.distance_to(global_position) > reach:
			Audio.sfx("miss", -8.0)
			return
		var r := stats.roll_damage(foe.stats, Rules.swing_power(stats.swing_time), true)
		foe.stats.take_damage(r.amount, r.crit, stats)
		_pet_hit()
		Audio.hit(hit_sound(), r.crit, -4.0, foe.surface())
		_mc_draw(foe))


## Dark Command (priest, level 20): `commander` the priest who gave it. For up to COMMAND_TIME s it
## fights a random enemy within COMMAND_REACH m of it (`_foe`; one under Mind Control too), the next
## one when that falls, and leaves the priest be. It stays an enemy: he can strike it all the while. Every
## second it may break free (command_break); so it does with no one left near it. Dead under it, the
## ability is ready again (_on_died); what it kills is the priest's kill. No boss obeys.
var commander: Player
var _command_from := 0.0
var _command_beat := 0
var _command_fx: Node3D
const COMMAND_TIME := 20.0
const COMMAND_REACH := 10.0


## The chance to break free, asked every second, `s` seconds in.
static func command_break(s: int) -> float:
	if s < 5:
		return 0.0
	if s < 8:
		return 0.1
	if s < 12:
		return 0.2
	return 0.3 if s < 15 else 0.5


func command_immune() -> bool:
	return rank == "boss" or stats.tier == "boss" or data.get("dragon", false)


## A random one near it to set it on: hostile or under Mind Control, awake, with nothing solid between.
func command_foe() -> Enemy:
	var near: Array[Enemy] = []
	for o in World.enemies:
		if is_instance_valid(o) and o.global_position.distance_to(global_position) <= COMMAND_REACH and _command_valid(o) \
				and (o.state == State.CHASE or o.data.behavior != "defensive") and World.player.in_sight(global_position, o):
			near.append(o)
	return null if near.is_empty() else near[randi() % near.size()]


func _command_valid(o: Enemy) -> bool:
	return is_instance_valid(o) and o != self and not o.stats.dead and o.state != State.DEAD and o.state != State.RETURN \
		and o.visible and not o.is_sheep() and not o.stats.has_buff("sap")


func dark_command(p: Player, foe: Enemy) -> void:
	_end_command()
	commander = p
	_foe = foe
	guard_foe = null
	_command_from = Combatant.now()
	_command_beat = 0
	_rush_end()
	_charge_until = 0.0
	_breath_until = 0.0
	state = State.CHASE
	stats.mark_combat()
	_swing_at = Combatant.now() + 0.4
	stats.add_buff("dark_command", COMMAND_TIME, {"debuff": true})
	_command_fx = SpellFx.particles(26, 1.0, 0.12, Color(0.9, 0.2, 0.45, 0.9), Color(0.25, 0.0, 0.15, 0.0), true, 180.0,
		Vector2(0.1, 0.35), Vector3(0, 0.25, 0), 0.25)
	_command_fx.local_coords = true
	add_child(_command_fx)
	_command_fx.global_position = aim_point() + Vector3(0, 0.55 * float(data.get("scale", 1.0)), 0)
	SpellFx.impact(aim_point(), "Dark", 0.9)
	World.float_text(text_point(), "Dark Command", SpellFx.SHADOW, 32, self)


func _end_command() -> void:
	if commander == null:
		return
	commander = null
	_foe = null
	stats.buffs.erase("dark_command")
	if is_instance_valid(_command_fx):
		_command_fx.emitting = false
		get_tree().create_timer(1.2, false).timeout.connect(_command_fx.queue_free)
	_command_fx = null


## Every frame while it lasts: over, broken free, or the next foe.
func _command_check(t: float) -> void:
	var over := not is_instance_valid(commander) or commander.stats.dead or state != State.CHASE or t - _command_from >= COMMAND_TIME
	var broke := false
	while not over and not broke and _command_beat < int(t - _command_from):
		_command_beat += 1
		broke = randf() < command_break(_command_beat)
	if not over and not broke and not _command_valid(_foe):
		_foe = command_foe()
		over = _foe == null
	if over or broke:
		if broke:
			World.float_text(text_point(), "Broke free", Color(0.85, 0.85, 0.85), 28, self)
		_end_command()


func _command_move(dt: float, t: float) -> Array:
	stats.mark_combat()
	if stats.stunned() or not is_instance_valid(_foe):
		return [Vector3.ZERO, 0.0]
	var tf := _foe.global_position - global_position
	tf.y = 0.0
	var reach := float(data.reach) + 0.45 + float(_foe.data.get("radius", 0.5))
	if shoots():
		reach = float(data.ranged)
	if tf.length() > reach:
		_steer_goal = _foe.global_position
		_way_used = t
		return [tf.normalized(), data.speed * stats.move_factor()]
	_face(tf, dt, 10.0)
	if t >= _swing_at:
		_swing_at = t + stats.swing_time / maxf(stats.buff_mult("attack_speed"), 0.1)
		if _foe.state == State.IDLE:
			_foe.turn_on_guard(self)         # (one that stood by defends itself; it doesn't call its group on the priest)
		_mc_attack(_foe)
	return [Vector3.ZERO, 0.0]


## An enemy it strikes may turn on it (else it keeps after the priest).
func _mc_draw(foe: Enemy) -> void:
	if is_instance_valid(foe) and not foe.stats.dead and foe.guard_foe == null and randf() < MC_DRAW:
		foe.turn_on_guard(self)


const PARK_DIST := 155.0          ## m: beyond this an idle or dead enemy's model is parked
var _parked := false


var _wander_check := 0.0
var _wander_from := Vector3.ZERO
const WANDER_R := 8.0             ## m round home an idle monster strolls to
const BOSS_WANDER_R := 2.5        ## a dungeon boss stays in his chamber


## Where an idle monster strolls next: somewhere round its home. In a dungeon only a spot in
## the open, a metre off the walls, with the straight way there clear (it walked into the rock
## and stuck); none found: it stays.
var patrol: Array = []             ## [a, b] global: idle, it walks between them (Dungeon._patrol_out)
var _patrol_i := 1
var _patrol_wait := 0.0
var wander_r := -1.0              ## >= 0: its own stroll radius (a farm's pigs keep to their pen)


var _run_until := 0.0


## Away from `from` for a few seconds (the sandworm's ridge coming by): an idle one only.
func run_from(from: Vector3) -> void:
	if state != State.IDLE or not _prepared or stats.stunned() or not patrol.is_empty() or wander_r >= 0.0:
		return
	var d := global_position - from
	d.y = 0.0
	var t := Combatant.now()
	_wander_to = global_position + d.normalized().rotated(Vector3.UP, randf_range(-0.5, 0.5)) * 16.0
	_wander_at = t + randf_range(5.0, 8.0)
	_wander_check = t + 1.5
	_wander_from = global_position
	_run_until = t + 3.0


func _wander_spot() -> Vector3:
	var r := BOSS_WANDER_R if rank == "boss" else (wander_r if wander_r >= 0.0 else WANDER_R)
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
			if dg.sdf(Vector2(q.x, q.z)) > -1.0 or (rank != "boss" and dg.in_lair(Vector2(q.x, q.z))):
				clear = false                       # (the boss's chamber is his: only patrols pass through)
				break
		if clear:
			return to
	return global_position


func _park_check() -> void:
	var pl := World.player
	if pl == null or _model == null:
		return
	var vp := World.view_pos()          # (seen through the Eye of Kilrog: those round it shown)
	var d := Vector2(vp.x - global_position.x, vp.z - global_position.z).length()
	var park := d > PARK_DIST + (0.0 if _parked else 10.0) and state in [State.IDLE, State.DEAD] \
			and (state != State.DEAD or Combatant.now() - _died_at > 3.0)
	if park == _parked:
		return
	_parked = park
	_model.process_mode = Node.PROCESS_MODE_DISABLED if park else Node.PROCESS_MODE_INHERIT
	_model.visible = not park


func _dead_process(t: float) -> void:
	var since := t - _died_at
	if _tail:
		_model.visible = false             # (the djinn came apart: unparked, he stood there again)
		return
	# Lying on a hill: the body tilted with the slope (upright, its downhill side hung in the air).
	# The slope taken over the body's length (a long corpse lies on the hill, not on a bump under
	# its middle), up to 55 degrees (at most 34, a corpse on a steep hillside half floated).
	if since < 2.0 and data.get("float", 0.0) == 0.0:
		var r: float = clampf(float(data.radius) * 2.2 * float(data.get("scale", 1.0)), 0.8, 2.0)
		var want := World.tilt_to(World.ground_normal(global_position.x, global_position.z, r), rotation.y, 0.95)
		var k := clampf(since / 0.6, 0.0, 1.0)
		rotation.x = want.x * k
		rotation.z = want.y * k
		if _canim and _body_len > 0.0:
			# (the lean it had alive goes over into the body's: both together tilted it twice)
			_model.rotation.x = lerpf(_model.rotation.x, 0.0, k)
			_model.rotation.z = lerpf(_model.rotation.z, 0.0, k)
			_roll = 0.0
	var fl: float = data.get("float", 0.0)
	if _visual is BatSwarm:
		pass                                   # the bats fall one by one (BatSwarm)
	elif _visual is Serpent:
		var sp := _visual as Serpent           # it slumps flat and lies in a loose S
		sp.dead = true
		if since < 2.0:
			sp.animate(get_process_delta_time(), 0.0, 0.0, 0.0)
	elif _visual and fl > 0.0:
		# Flying creatures drop out of the air, tumbling, and land on their side. Bats lie there
		# like any corpse; spirits and wisps (no body) then shrink away.
		if not data.get("flying", false):
			# Spirits and wisps (no body) fall to pieces: shards of their colour burst apart.
			if _model.visible:
				var col := SpellFx.color(String(data.get("element", "Ice")))
				SpellFx.Shatter.burst(_visual.global_position + Vector3(0, 0.6, 0), col, float(data.get("scale", 1.0)) * 1.3)
				_model.visible = false
			return
		var fall := clampf(since / 0.7, 0.0, 1.0)
		_visual.position.y = lerpf(fl, 0.15, fall * fall)
		_visual.rotation.x = fall * 1.3
		_model.rotation.z = lerpf(0.0, PI / 2, fall)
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
	if humanoid:
		# Killed in the middle of a cast: its pose fades out over the fall (it stayed for good, and
		# the corpse stood casting, sunk to the waist by _settle_corpse).
		humanoid.anim.set_cast(false, get_process_delta_time())
	if humanoid and since > 1.4 and since < 3.5:          # (the fall is over by about 1.2 s)
		_settle_corpse()
	elif _canim and since > 1.2 and since < 3.5:
		_settle_rigged_corpse()
	# Corpses lie until the hero looks away (never vanishing in sight), then go.
	if visible and since > CORPSE and not _in_view(global_position):
		visible = false
	if since > RESPAWN and not no_respawn and World.player.global_position.distance_to(home) > 60.0 and not _in_view(home):
		_respawn()


## A humanoid corpse sinks until its body lies on the ground: the backward death props it on
## one hand, and big ones (ice trolls at 1.35) hung in the air over it. The lowest of the
## torso's bones and the head is brought down to the body's half thickness above the ground
## under it; a hand or a club goes into the ground instead.
const CORPSE_REST := 0.11            ## m (at scale 1): a lying body's middle above the ground


func _settle_corpse() -> void:
	var gap := INF
	for b in ["Hips", "Spine", "Chest", "UpperChest", "Head"]:
		var p := humanoid.bone_global(b)
		if p == Vector3.INF:
			continue
		gap = minf(gap, p.y - World.height_at(p.x, p.z) - CORPSE_REST * float(data.get("scale", 1.0)))
	if gap > 0.02 and gap < 2.0:
		_model.position.y -= minf(gap, 1.2 * get_process_delta_time())


## A rigged biped's corpse (the cyclops) the same way: its death clip lays the lowest point of
## the mesh on the ground, which a club or the loincloth's strips held up a metre in the air.
## The body's axis (Hips, Spine, Head) comes down to the torso's half thickness above the ground,
## taken as a share of its hips-to-neck length.
const RIGGED_CORPSE_REST := 0.2
var _corpse_skel: Skeleton3D
var _corpse_rest := -1.0


func _settle_rigged_corpse() -> void:
	if _corpse_rest < 0.0:
		var found := _visual.find_children("*", "Skeleton3D", true, false)
		_corpse_skel = found[0] if not found.is_empty() else null
		_corpse_rest = 0.0
		if _corpse_skel and _corpse_skel.find_bone("Hips") >= 0 and _corpse_skel.find_bone("Spine") >= 0:
			var sk := _corpse_skel
			var torso := (sk.global_transform.basis * (sk.get_bone_global_rest(sk.find_bone("Spine")).origin
				- sk.get_bone_global_rest(sk.find_bone("Hips")).origin)).length()
			_corpse_rest = torso * RIGGED_CORPSE_REST
		else:
			_corpse_skel = null              # (quadrupeds, bugs: not bipeds, they lie as they fall)
	if _corpse_skel == null:
		return
	var gap := INF
	for b in ["Hips", "Spine", "Head"]:
		var i := _corpse_skel.find_bone(b)
		if i < 0:
			continue
		var p := _corpse_skel.global_transform * _corpse_skel.get_bone_global_pose(i).origin
		gap = minf(gap, p.y - World.height_at(p.x, p.z) - _corpse_rest)
	if gap > 0.02 and gap < 4.0:
		_model.position.y -= minf(gap, 2.5 * get_process_delta_time())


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
	_model.visible = true                 # (a spirit fell to pieces: whole again)
	if _visual is Serpent:
		(_visual as Serpent).dead = false
	if _visual is BatSwarm:
		(_visual as BatSwarm).reset()
	_howled = false
	_raised = 0
	if humanoid:
		humanoid.anim.set_move("idle")
	if _canim:
		_canim.reset()


var _sway := 0.0


func _animate(dt: float, speed: float) -> void:
	_lunge = maxf(0.0, _lunge - dt * 3.0)
	_flinch = maxf(0.0, _flinch - dt * 5.0)
	if humanoid and data.get("bow", false):
		humanoid.set_bow_aim(state == State.CHASE, dt)      # (an archer's bow raised in a fight, his arms drawing it)
	# Sapped: knocked senseless, swaying slowly from side to side (each in its own time), the
	# arms hanging in the idle pose; upright again when it wears off.
	var sapped := stats.buffs.has("sap") and not stats.dead
	_slope_pitch(dt)
	if sapped or absf(_sway) > 0.002 or absf(_model.rotation.z - _roll) > 0.0001:
		var sway := sin(Combatant.now() * 1.7 + float(get_instance_id() % 97)) * 0.1 if sapped else 0.0
		_sway = lerpf(_sway, sway, 1.0 - exp(-5.0 * dt))
		_model.rotation.z = _roll + _sway
		if humanoid and sapped:
			humanoid.anim.set_move("idle", 0.6)
			return
	if humanoid and _tail:
		# The djinn glides: hovering and bobbing, the smoke swaying under him, no steps.
		var tn := Combatant.now() + float(get_instance_id() % 13)
		humanoid.position.y = DJINN_HOVER + sin(tn * 1.7) * 0.07
		_tail.rotation = Vector3(-minf(speed, 7.0) * 0.05 + sin(tn * 1.1) * 0.06, 0, sin(tn * 1.4) * 0.08)
		humanoid.anim.set_move("ready" if state == State.CHASE else "idle")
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
		humanoid.spear_level = state == State.CHASE
		if st == "idle" and state == State.CHASE:
			st = "ready"          # fighting: the combat stance
		humanoid.anim.set_move(st, rate)
		return
	if _visual is Serpent:
		(_visual as Serpent).animate(dt, speed, _lunge, _flinch)
		return
	if _canim:
		# Rigged creature: its clips. Turning on the spot (facing the hero) walks slowly.
		var turn := absf(angle_difference(_last_yaw, rotation.y)) / maxf(dt, 0.001)
		_last_yaw = rotation.y
		_canim.size = _model.scale.z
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


## Pet Attack: the hunter sends his beast at this foe, in the fight or not; it keeps to it while it lives.
func attack_order(e: Enemy) -> void:
	pet_order = e
	_foe = e
	_mc_pick = 0.0


## A damage over time ran out on it: the hero's Mind Pain comes back with Dark Domain.
func _on_dot_ended(id: String, source: Combatant) -> void:
	if id == "mind_pain" and source and source.body is Player and not stats.dead:
		(source.body as Player).mind_pain_ended(self)
