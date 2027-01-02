class_name Humanoid
extends Node3D
## A humanoid on the shared base body: gear slots (texture sets A and B per slot, see
## design/asset-pipeline.md), armor layers (WoW style geometry worn over the body, e.g. plate
## legs from tools/pipeline/armor.py, shown or hidden per gear), optional headgear (a layer around the full-size head), a
## weapon in the right hand, and the animation tree. Faces -Z like the game's units.

const BODY := "res://assets/characters/warrior/body"
## Heroes' body: the same with a bald head (tools/pipeline/bald.py), worn with a hairstyle layer
## and a beard (cfg "bald"); NPCs and enemies keep the base body's modelled hair.
const BODY_BALD := "res://assets/characters/warrior/body_bald"
const HEAD_MAP := preload("res://assets/characters/warrior/body_head.png")

var anim: CharAnimator
var trail: WeaponTrail        ## the swoosh behind the main weapon
var mat: ShaderMaterial
var helmet_worn := false
var _mesh: MeshInstance3D
var _skel: Skeleton3D
var _body: Node3D
var _head := -1
var _neck := -1


## cfg: {outfit: "res://…/plate" (texture prefix for set B), pick: [5 floats], helmet: path,
##       weapon: path, tint_a: Color, tint_b: Color}
func build(cfg: Dictionary) -> void:
	if cfg.has("mh"):
		_build_mh(cfg)
		return
	_body = load(BODY + ".glb").instantiate()
	_body.rotation.y = PI      # the generated body faces +Z; units face -Z
	add_child(_body)
	_mesh = _body.find_children("*", "MeshInstance3D", true, false)[0]
	_skel = _body.find_children("*", "Skeleton3D", true, false)[0]
	_head = _skel.find_bone("Head")
	_neck = _skel.find_bone("Neck")
	_skel.skeleton_updated.connect(_head_update)
	var base := BODY
	if cfg.get("bald", false) and ResourceLoader.exists(BODY_BALD + ".glb"):
		# The bald body: its mesh (same skeleton and UVs) into the animated body, its textures.
		var bs: Node = load(BODY_BALD + ".glb").instantiate()
		var bmi: MeshInstance3D = bs.find_children("*", "MeshInstance3D", true, false)[0]
		_mesh.mesh = bmi.mesh
		_mesh.skin = bmi.skin
		bs.free()
		base = BODY_BALD
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/body_slots.gdshader")
	var b: String = cfg.get("outfit", BODY)
	if not ResourceLoader.exists(b + "_color.png"):
		b = BODY          # outfit not generated yet: plain clothes
	for k in [["tex_a", base + "_color.png"], ["mr_a", base + "_mr.png"], ["normal_a", base + "_normal.png"],
			["tex_b", b + "_color.png"], ["mr_b", b + "_mr.png"], ["normal_b", b + "_normal.png"]]:
		if ResourceLoader.exists(k[1]):
			mat.set_shader_parameter(k[0], load(k[1]))
	_pick = PackedFloat32Array(cfg.get("pick", [0, 0, 0, 0, 0]))
	mat.set_shader_parameter("pick", _pick)
	mat.set_shader_parameter("tint_a", cfg.get("tint_a", Color.WHITE))
	mat.set_shader_parameter("tint_b", cfg.get("tint_b", Color.WHITE))
	# Ragged clothes and a different build (goblins): body_slots tatter, Proportions.
	mat.set_shader_parameter("tatter", float(cfg.get("tatter", 0.0)))
	mat.set_shader_parameter("fur", float(cfg.get("fur", 0.0)))
	if cfg.has("fur_color"):
		mat.set_shader_parameter("fur_color", cfg.fur_color)
	mat.set_shader_parameter("skin_hands", bool(cfg.get("skin_hands", false)))
	if cfg.has("head_tint"):
		mat.set_shader_parameter("head_tint", cfg.head_tint)
	mat.set_shader_parameter("head_map", HEAD_MAP)
	if OS.get_cmdline_user_args().has("--head-debug"):
		mat.set_shader_parameter("head_debug", 2 if OS.get_cmdline_user_args().has("--beard-debug") else (3 if OS.get_cmdline_user_args().has("--hair-debug") else 1))          # test: the head map's bands
	if cfg.get("bald", false):
		mat.set_shader_parameter("face_paint", true)
		mat.set_shader_parameter("skin_tone", cfg.get("skin_tone", Color(0.83, 0.64, 0.5)))
		mat.set_shader_parameter("eye_color", cfg.get("eye_color", Color(0.32, 0.42, 0.5)))
		var hc: Color = cfg.get("hair", Color(0.15, 0.09, 0.05))
		mat.set_shader_parameter("brow_color", hc.darkened(0.35))
	if cfg.has("hair") and not cfg.get("bald", false):
		mat.set_shader_parameter("hair_color", cfg.hair)          # the base body's own hair dyed
	_beard = cfg.has("beard")
	if cfg.has("hair_style"):
		set_hairstyle(String(cfg.hair_style), cfg.get("hair", Color(0.15, 0.09, 0.05)))
	if cfg.has("beard"):
		mat.set_shader_parameter("beard", float(cfg.beard[0]))
		mat.set_shader_parameter("beard_color", cfg.beard[1])
	head_egg = float(cfg.get("head_egg", 0.0))
	mat.set_shader_parameter("head_egg", head_egg)
	var bld: Vector3 = cfg.get("build", Vector3.ONE)
	mat.set_shader_parameter("head_unbuild", Vector3(1.0 / bld.x, 1.0 / bld.y, 1.0 / bld.z))
	if cfg.has("ears"):
		_add_ears(cfg.get("skin", Color(0.36, 0.5, 0.2)), float(cfg.ears), cfg.get("build", Vector3.ONE))
	if cfg.has("skin"):
		mat.set_shader_parameter("skin", cfg.skin)
	if cfg.has("legs") or cfg.has("head_size"):
		var pr := Proportions.new()
		pr.legs = float(cfg.get("legs", 1.0))
		pr.head = float(cfg.get("head_size", 1.0))
		_skel.add_child(pr)
		_body.position.y = -pr.drop()
	_mesh.material_override = mat
	if cfg.get("bones", false):
		_bone_body()
	for key in cfg.get("layers", {}):
		set_layer(key, cfg.layers[key])
	if cfg.has("robe"):
		set_robe(cfg.robe[0], cfg.robe[1], cfg.robe[2] if cfg.robe.size() > 2 else Color(-1, 0, 0))
	if cfg.has("helmet"):
		equip_model("helmet", cfg.helmet)
	if cfg.has("head_model"):
		# A head of its own worn over the body's (the Anubite Warden's jackal head): [path,
		# offset, rotation (degrees), size] on the head bone, like a helmet.
		var hm: Array = cfg.head_model
		var att := _attach("Head", String(hm[0]), hm[1], hm[2], float(hm[3]))
		if att:
			_held["head_model"] = att
			if cfg.get("bones", false) and not cfg.get("head_metal", false):
				_matte_bone(att)          # (head_metal: the Undead King's crown keeps its gold's shine)
			if _layers.has("hair"):
				(_layers["hair"] as MeshInstance3D).visible = false
	if cfg.has("weapon"):
		equip_model("weapon", cfg.weapon, cfg.get("weapon_rot", Vector3(90, 0, 0)))
	for key in ["shield", "bow", "offhand"]:
		if cfg.has(key):
			equip_model(key, cfg[key])
	anim = CharAnimator.new(_body)
	anim.keep_arms_in_air = String(cfg.get("weapon", "")).get_file().begins_with("staff")
	trail = WeaponTrail.new()
	add_child(trail)
	_fit_trail()
	anim.shot_started.connect(trail.swing)


## Bare bones instead of the body (the Skeleton Warrior): BoneBody's skinned skeleton on the
## same rig, the body itself hidden.
static var _bone_mat: StandardMaterial3D


func _bone_body() -> void:
	if _bone_mat == null:
		_bone_mat = StandardMaterial3D.new()
		_bone_mat.vertex_color_use_as_albedo = true
		_bone_mat.vertex_color_is_srgb = true
		_bone_mat.roughness = 0.88
		_bone_mat.metallic_specular = 0.2
	var bm := MeshInstance3D.new()
	bm.name = "Bones"
	bm.mesh = BoneBody.mesh_for(_skel, _mesh.skin)
	bm.skin = _mesh.skin
	bm.material_override = _bone_mat
	bm.transform = _mesh.transform
	_mesh.get_parent().add_child(bm)
	bm.skeleton = bm.get_path_to(_skel)
	_mesh.visible = false


## The skull worn with the bones: dull old bone like them (it came glossy, a wet shine).
func _matte_bone(n: Node) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m:
				var m2 := m.duplicate() as StandardMaterial3D
				m2.metallic = 0.0
				m2.metallic_texture = null
				m2.roughness = 0.88
				m2.roughness_texture = null
				m2.metallic_specular = 0.2
				mi.set_surface_override_material(i, m2)


## A MakeHuman body (tools/pipeline/mh_body.py; townsfolk so far): its own skeleton with the
## game's clips, its own skin and eyes, clothes as layers made from the body itself.
## cfg: {mh: "male"|"female", dress: {shirt, trousers, shoes, hair: Color}, weapon...}
const MH := "res://assets/characters/mh/%s/"
## The cloth shader's detail textures (tools/pipeline/detail_textures.py).
const BEAD_TEX := preload("res://assets/characters/mh/beadwork.png")
const THREAD_TEX := preload("res://assets/characters/mh/embroidery.png")
const MAIL_TEX := preload("res://assets/characters/mh/mail_rings.png")
const HAIR_TEX := preload("res://assets/characters/mh/hair_layers.png")
const GRIT_TEX := preload("res://assets/characters/mh/metal_grit.png")
var _eye_mat: ShaderMaterial          ## the MakeHuman body's eyes (shaders/mh_eye)
const SKIN_TEX := preload("res://assets/characters/mh/skin_detail.png")
const MH_KIND := {"shirt": 0, "trousers": 0, "shoes": 1, "hair": 2,
	# The class headgear (Player.CLASS_HEAD_LOOKS): helms as plate, the rest cloth and leather.
	"gear/paladin_head": 4, "gear/priest_trim": 4, "gear/rogue_head": 1, "gear/warlock_horns": 1, "gear/shaman_band": 1,
	"gear/druid_wreath": 1, "gear/druid_antlers": 1, "gear/shaman_feathers": 6, "gear/shaman_brow": 7, "hair_ties": 1,
	# The shaman's own gear (tools/pipeline/mh_tribal.py): buckskin, beadwork, bone, a cloth.
	"gear/shaman_shirt": 8, "gear/shaman_leggings": 8, "gear/shaman_leg_fringe": 8, "gear/shaman_gauntlets": 8, "gear/shaman_moccasins": 8,
	"gear/shaman_shirt_beads": 7, "gear/shaman_belt": 7, "gear/shaman_leg_beads": 7, "gear/shaman_cuffs": 7, "gear/shaman_moccasin_beads": 7,
	"gear/shaman_breastplate": 9, "gear/ornate_robe": 10}


## The cloth shader's look for a part (its file name: "gear/plate_chest", "shirt").
static func mh_kind(part: String) -> int:
	if MH_KIND.has(part):
		return int(MH_KIND[part])
	for k in [["plate", 4], ["mail", 3], ["scale", 5], ["leather", 1], ["belt", 1], ["hair", 2], ["beard", 2],
			# The creatures' (tools/pipeline/mh_creature_gear.py).
			["fur", 2], ["horn", 11], ["hide", 12], ["ice", 13], ["rag", 14]]:
		if part.get_file().begins_with(String(k[0])):
			return int(k[1])
	return 0


var mh := ""                       ## "male"/"female" on a MakeHuman body, "" on the shared base body
var _dress := {}                   ## part -> colour (set_dress)


## The MakeHuman bodies and their clothes, kept once loaded (few and small): each person read its
## clothes from the disk again (~1 ms a piece), and a body nobody wore any more came back without
## the clips made in code (CharAnimator), ~90 ms to make again in the middle of the game.
static var _scenes := {}
static var _scenes_lock := Mutex.new()       # (zones are built on a worker thread)


static func _scene(path: String) -> PackedScene:
	if not path.begins_with("res://assets/characters/mh/"):
		return load(path)
	_scenes_lock.lock()
	var ps: PackedScene = _scenes.get(path)
	_scenes_lock.unlock()
	if ps == null:
		ps = load(path)
		_scenes_lock.lock()
		_scenes[path] = ps
		_scenes_lock.unlock()
	return ps


## The townsfolk's bodies made ready while the world loads: loaded, and their clips made.
static func warm_up() -> void:
	for body in ["male", "female", "boy", "girl"]:
		if not _scenes.has(MH % body + "body.glb"):
			var h := Humanoid.new()
			h.build({"mh": body})
			h.free()


func _build_mh(cfg: Dictionary) -> void:
	mh = String(cfg.mh)
	var dir := MH % mh
	_body = _scene(dir + "body.glb").instantiate()
	_body.rotation.y = PI
	add_child(_body)
	_mesh = _body.find_children("*", "MeshInstance3D", true, false)[0]
	_skel = _body.find_children("*", "Skeleton3D", true, false)[0]
	_head = _skel.find_bone("Head")
	_neck = _skel.find_bone("Neck")
	# Matte skin (the exported material shone pale in the sun); the eyes keep their gloss. Over
	# the surfaces of the one mesh they all share: a copy of the mesh for each body was read back
	# from the graphics card, ~6 ms apiece (a town's people coming in held up the game).
	var me := _mesh.mesh
	for i in me.get_surface_count():
		var sm := me.surface_get_material(i) as StandardMaterial3D
		if sm and sm.roughness > 0.4:
			# The skin: matte, pale for a vampire (mh_skin), its see-through variant in stealth
			# without the ears and the inside of the mouth (shaders/mh_skin*, set_fade).
			_skin_mat = ShaderMaterial.new()
			_skin_mat.shader = preload("res://shaders/mh_skin.gdshader")
			_skin_mat.set_shader_parameter("tex", sm.albedo_texture)
			_skin_mat.set_shader_parameter("detail", SKIN_TEX)
			_skin_mat.set_shader_parameter("detail_debug", OS.get_cmdline_user_args().has("--skin-debug"))
			if cfg.has("mh_face"):
				_skin_mat.set_shader_parameter("tex", load(MH % mh + String(cfg.mh_face) + "_color.png"))
				_skin_mat.set_shader_parameter("scatter", 0.1)
			if cfg.has("mh_skin"):
				_skin_mat.set_shader_parameter("pallor", cfg.mh_skin)
				_skin_mat.set_shader_parameter("pale", float(cfg.get("mh_pale", 0.85)))
			_mesh.set_surface_override_material(i, _skin_mat)
		elif sm:
			# The eyes (shaders/mh_eye): the iris in mh_eyes (a hero's class colour, a vampire's
			# red), all black with mh_void_eyes (the warlock).
			_eye_mat = ShaderMaterial.new()
			_eye_mat.shader = preload("res://shaders/mh_eye.gdshader")
			if cfg.has("mh_eyes"):
				_eye_mat.set_shader_parameter("iris", cfg.mh_eyes)
			if cfg.has("mh_white"):
				_eye_mat.set_shader_parameter("white", cfg.mh_white)       # (a goblin's yellow ones)
			_eye_mat.set_shader_parameter("void_eyes", bool(cfg.get("mh_void_eyes", false)))
			_mesh.set_surface_override_material(i, _eye_mat)
	if cfg.has("mh_face"):
		# A face of his own (Player.FACES): the body's blend shape.
		var bs := _mesh.find_blend_shape_by_name(StringName(String(cfg.mh_face)))
		if bs >= 0:
			_mesh.set_blend_shape_value(bs, 1.0)
	_mesh.sorting_use_aabb_center = false       # (see-through: drawn before the parts, set_dress)
	_skel.skeleton_updated.connect(_staff_update)     # (the staff's hold every frame: it never ran on these bodies)
	set_dress(cfg.get("dress", {}))
	if cfg.has("head_model"):
		# A head of its own worn over the body's (the Undead King's crowned skull), like the
		# base body's (build).
		var hm: Array = cfg.head_model
		var att := _attach("Head", String(hm[0]), hm[1], hm[2], float(hm[3]))
		if att:
			_held["head_model"] = att
	if cfg.has("weapon"):
		equip_model("weapon", cfg.weapon, cfg.get("weapon_rot", Vector3(90, 0, 0)))
	for key in ["shield", "bow", "offhand"]:
		if cfg.has(key):
			equip_model(key, cfg[key])
	anim = CharAnimator.new(_body)
	var rl := _skel.get_node_or_null("RobeLegs") as RobeLegs
	if rl:
		rl.anim = anim                  # (the robe was put on before the animator was made)
		rl.body = self
	_arm_clear().anim = anim
	if MH_GRIPS.has(mh) and _skel.get_node_or_null("HandHold") == null:
		var hh := HandHold.new()
		hh.name = "HandHold"
		hh.body = self
		_skel.add_child(hh)
		_skel.move_child(hh, _arm_clear().get_index() + 1)      # (the two-handed grip and the panic go after)
	anim.keep_arms_in_air = String(cfg.get("weapon", "")).get_file().begins_with("staff")
	trail = WeaponTrail.new()
	add_child(trail)
	_fit_trail()
	anim.shot_started.connect(trail.swing)


## What a MakeHuman body wears: part ("gear/plate_chest", "shirt", "hair") -> colour (or
## [colour, pattern, second colour]). Parts
## no longer listed come off; headgear hides the hair.
## The arms held out from the body by the armour's bulk (ArmClear): plate (the skirt, the
## couters) the most, mail, a coat or a robe less, plain clothes a little.
func _arm_clear() -> ArmClear:
	var ac := _skel.get_node_or_null("ArmClear") as ArmClear
	if ac == null:
		ac = ArmClear.new()
		ac.name = "ArmClear"
		ac.body = self
		_skel.add_child(ac)
		_skel.move_child(ac, 0)          # (first: the grip and the panic work on its arms)
	return ac


const TOPS := ["shirt", "gear/cloth_chest", "gear/cloth_robe", "gear/ornate_robe", "gear/leather_chest", "gear/leather_coat", "gear/mail_chest",
	"gear/plate_chest", "gear/scale_chest", "gear/shaman_shirt"]


func set_dress(dress: Dictionary) -> void:
	var dir := MH % mh
	var bulk := func(k: String) -> bool: return dress.keys().any(func(p): return k in String(p))
	_arm_clear().deg = 11.0 if bulk.call("plate_") else (9.0 if (bulk.call("mail_") or bulk.call("scale_") or bulk.call("coat") or bulk.call("robe")) else 6.0)
	var covered := dress.keys().any(func(k): return "_head" in String(k) or String(k).ends_with("_cap"))
	# A top on: the torso's skin under it isn't drawn (shaders/mh_skin "covered").
	if _skin_mat:
		_skin_mat.set_shader_parameter("covered", dress.keys().any(func(k): return String(k) in TOPS))
		_skin_mat.set_shader_parameter("hooded", dress.has("gear/leather_head") or dress.has("gear/rogue_head"))     # (its ears)
	# A closed helm or the leather mask hides the beard too.
	var face_hidden := ["gear/plate_head", "gear/leather_head", "gear/plate_head_visor", "gear/paladin_head", "gear/rogue_veil"].any(
		func(k): return dress.has(k))
	var hidden := func(part: String) -> bool:
		return (part.begins_with("hair") and covered) or (part.begins_with("beard") and face_hidden)
	for part: String in _dress.keys():
		if not dress.has(part) or hidden.call(part):
			set_layer(part, "")
	_dress = {}
	var order := 0
	for part: String in dress:
		if hidden.call(part):
			continue                       # (headgear: the hair under it)
		set_layer(part, dir + part + ".glb", true)
		var mi := _layers.get(part) as MeshInstance3D
		if mi == null:
			continue
		# See-through (stealth), the parts are drawn after the body and each after those under it
		# (listed first): the body's skin showed over the trousers and boots.
		order += 1
		mi.sorting_offset = 0.02 * order
		mi.sorting_use_aabb_center = false     # (all from the same origin: the offsets decide)
		_dress[part] = dress[part]
		var m := mi.material_override as ShaderMaterial
		if m == null or not (m.shader in [preload("res://shaders/cloth.gdshader"), preload("res://shaders/cloth_fade.gdshader")]):
			m = ShaderMaterial.new()
			m.shader = preload("res://shaders/cloth.gdshader")
			m.set_shader_parameter("mail_tex", MAIL_TEX)
			m.set_shader_parameter("bead_tex", BEAD_TEX)
			m.set_shader_parameter("thread_tex", THREAD_TEX)
			m.set_shader_parameter("strand_tex", HAIR_TEX)
			m.set_shader_parameter("grit_tex", GRIT_TEX)
			mi.material_override = m
		# A colour, or [colour, pattern, second colour, kind] (shaders/cloth.gdshaderinc: stripes, studs...;
		# a kind of its own instead of the part's: a shirt in rags).
		var look: Variant = dress[part]
		m.set_shader_parameter("tint", look[0] if look is Array else look)
		m.set_shader_parameter("pattern", int(look[1]) if look is Array else 0)
		if look is Array:
			m.set_shader_parameter("tint2", look[2])
		m.set_shader_parameter("kind", int(look[3]) if look is Array and look.size() > 3 else mh_kind(part))
		m.set_shader_parameter("front_seam", "cloth_robe" in part)
	# A long robe: the knees bend less (RobeLegs), the legs inside the skirt.
	var robed := dress.has("gear/cloth_robe") or dress.has("gear/ornate_robe")
	var rl := _skel.get_node_or_null("RobeLegs")
	if robed and rl == null:
		rl = RobeLegs.new()
		rl.name = "RobeLegs"
		rl.anim = anim
		rl.body = self
		_skel.add_child(rl)
	elif not robed and rl:
		# Off the skeleton at once: swapping one robe for another dresses him without one and with
		# the new one in the same frame, and a RobeLegs only queued for freeing was still found
		# there, so none was added and the new robe went without it.
		_skel.remove_child(rl)
		rl.queue_free()
	if _fade > 0.0:
		set_fade(_fade)                    # (new parts see-through too)


## Where held items sit: bone, offset, rotation (degrees), scale. The shield on the left forearm
## facing outward; the bow in the left fist: at rest held slanting, the lower limb forward and down
## past the knee, the upper one back and out past the hip (across the forearm it went through
## the leg); in combat and shooting turned to BOW_AIM (set_bow_aim), across the forearm like a
## sword's grip, so it stands upright when the arm is raised, its string toward the archer.
const HOLD := {
	"weapon": ["RightHand", Vector3(0, -0.075, 0.01), Vector3(90, 0, 0), 1.0],
	"shield": ["LeftLowerArm", Vector3(0.06, -0.12, 0.0), Vector3(0, 90, 0), 0.6],
	"bow": ["LeftHand", Vector3(0, -0.07, 0.0), Vector3(120, 0, 15), 1.0],
	"offhand": ["LeftHand", Vector3(0, -0.075, 0.01), Vector3(90, 0, 0), 1.0],
	"helmet": ["Head", Vector3(0, 0.085, 0.04), Vector3.ZERO, 0.30],
}
const BOW_AIM := Vector3(90, 0, 0)
## On the MakeHuman bodies the shaft at the base of the fingers, just inside the palm (measured on
## the body: the hand hangs palm in, the fingers straight): the shared hold put it 7.5 cm under the
## wrist on the hand's middle line, through the hand. The right hand's; x mirrored for the left.
const MH_GRIP := Vector3(0.036, -0.12, 0.02)
## In a closed hand (HandHold): where the fingers go round, printed by tools/pipeline/mh_hands.py.
const MH_GRIPS := {"male": Vector3(0.024, -0.122, 0.016), "female": Vector3(0.019, -0.098, 0.013),
	"boy": Vector3(0.016, -0.081, 0.011), "girl": Vector3(0.015, -0.079, 0.010)}
## The creatures' own (their hands are bigger, their fingers closed: tools/pipeline/mh_kinds.py's curl
## prints the fist's middle), right and left.
const CREATURE_GRIP := {
	"goblin": [Vector3(0.042, -0.142, 0.021), Vector3(-0.040, -0.200, 0.014)],
	"troll": [Vector3(0.036, -0.183, 0.020), Vector3(-0.033, -0.234, 0.013)],
	"brute": [Vector3(0.033, -0.186, 0.029), Vector3(-0.029, -0.189, 0.021)],
}
const FISTS: Array[StringName] = [&"fist_r", &"fist_l"]
const STAFF_SCALE := 0.75
static var STAFF_GRIP := Vector3(0.0, -0.16, 0.03)     ## the hand about the staff's middle
static var STAFF_TILT := Vector3(-12, 0, -5)          ## upright in the idle hand, off the robe
## Headgear is worn as a layer built around the full-size head (tools/pipeline/headgear.py):
## item model -> [layer, kind for shaders/headgear.gdshader (0 cloth, 1 mail, 2 leather,
## 3 plate)]. The head keeps its size: shrunk to fit generated helmets, it showed small inside the
## open ones.
const HEAD_LAYERS := {
	"hood": ["res://assets/gear/head_hood.glb", 0], "coif": ["res://assets/gear/head_coif.glb", 1],
	"cowl": ["res://assets/gear/head_cowl.glb", 2], "cap": ["res://assets/gear/head_cowl.glb", 2],
	"helmet": ["res://assets/gear/head_helm.glb", 3],
	"head_jellycap": ["res://assets/gear/head_jellycap.glb", 0],
	"head_mask": ["res://assets/gear/head_mask.glb", 2, 4],     # leather; only the eyes' band of the face shows
}
## What of the head still shows under each kind (body_slots.gdshader hide_hair): [cos of the
## face's half width, brow m above the head's middle] (the openings of headgear.py's KINDS).
const FACE_SHOWN := [[0.6, 0.036], [0.68, 0.036], [0.24, 0.034], [2.0, 0.0], [0.55, 0.035, -0.022]]
var _face_shown := []
var _beard := false             ## a beard or a hairstyle: the head's place every frame for the shader
var head_egg := 0.0             ## > 0: the head egg-shaped, wide on top (goblins; body_slots)
const HEAD_AHEAD := 0.09
const HEAD_SIDE := 0.032       ## the face's center line is this far to the side of the head bone (headgear.py CX)
const HOOD_TINT := [Color(0.42, 0.36, 0.29), Color(0.30, 0.25, 0.19)]   ## a plain hood: tint, hem
var _robe_colors := HOOD_TINT
var _held := {}
var _layers := {}             ## key -> MeshInstance3D on the body's skeleton
static var _layer_mat: ShaderMaterial


## An armor layer (a skinned mesh on the shared skeleton, tools/pipeline/armor.py) under `key`
## ("legs"); path "" takes it off. The layer replaces nothing: the body's own slot texture stays
## underneath and shows only in the gaps between plates.
func set_layer(key: String, path: String, own_material := false) -> void:
	if _layers.has(key):
		if (_layers[key] as Node).get_meta("path", "") == path:
			return
		(_layers[key] as Node).queue_free()
		_layers.erase(key)
	if path == "" or not ResourceLoader.exists(path):
		return
	var scene: Node = _scene(path).instantiate()
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	mi.get_parent().remove_child(mi)
	scene.free()
	_skel.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.set_meta("path", path)
	if not own_material:
		if _layer_mat == null:
			_layer_mat = ShaderMaterial.new()          # polished steel, brass trim (armor.py's data)
			_layer_mat.shader = load("res://shaders/armor.gdshader")
		mi.material_override = _layer_mat
	_layers[key] = mi


var _pick := PackedFloat32Array([0, 0, 0, 0, 0])


## Which texture set each body part shows (head, chest, hands, legs, feet): 1 the outfit
## (set B), 0 the plain clothes under it (set A: shirt, cloth trousers, shoes).
func set_pick(pick: Array) -> void:
	_pick = PackedFloat32Array(pick)
	if mat:
		mat.set_shader_parameter("pick", _pick)


## A caster's robe (tools/pipeline/robe_layer.py): the skirt layer coloured by shaders/robe.
## Color.TRANSPARENT tint takes it off.
func set_robe(tint: Color, trim: Color, accent := Color(-1, 0, 0)) -> void:
	if mat:
		mat.set_shader_parameter("robed", tint.a > 0.0)
	_robe_colors = HOOD_TINT if tint.a <= 0.0 else [tint, trim]
	_tint_hood()
	if tint.a <= 0.0:
		set_layer("robe", "")
		return
	set_layer("robe", ROBE, true)
	var mi := _layers.get("robe") as MeshInstance3D
	if mi == null:
		return
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/robe.gdshader")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("trim", trim)
	m.set_shader_parameter("accent", accent if accent.r >= 0.0 else tint * 0.42)
	mi.material_override = m


const ROBE := "res://assets/gear/robe_layer.glb"


## A cloth hood takes the robe's colors (cloth and hem), a plain brown without one.
func _tint_hood() -> void:
	var mi := _layers.get("head") as MeshInstance3D
	if mi == null or not (mi.material_override is ShaderMaterial):
		return
	var hm := mi.material_override as ShaderMaterial
	var c: Array = _hood_color if not _hood_color.is_empty() else (LEATHER if _head_kind == 2 else _robe_colors)
	hm.set_shader_parameter("tint", c[0])
	hm.set_shader_parameter("trim", c[1])


## A cloth cap's or hood's own colors (the item's: [cloth, hem]); [] takes the robe's (leather:
## plain brown).
var _hood_color: Array = []
var _head_kind := -1               ## the headgear's shader kind (headgear.gdshader), -1 none
const LEATHER := [Color(0.22, 0.13, 0.07), Color(0.12, 0.07, 0.04)]


func set_hood_color(c: Array) -> void:
	_hood_color = c
	_tint_hood()


func has_layer(key: String) -> bool:
	return _layers.has(key)


## Where the shaft goes through the hand on this MakeHuman body, from the wrist.
func _mh_grip(left: bool) -> Vector3:
	if CREATURE_GRIP.has(mh):
		return CREATURE_GRIP[mh][1 if left else 0]
	return (MH_GRIPS.get(mh, MH_GRIP) as Vector3) * Vector3(-1 if left else 1, 1, 1)


## Something in that hand now ("weapon", "offhand", "shield", "bow"): not on the back, not put away.
func in_hand(key: String) -> bool:
	return _held.has(key) and is_instance_valid(_held[key]) and not stowed and not slung(key) and not bool(_hidden.get(key, false))


## A two-hander held with both hands (TwoHandGrip has the arms).
func gripping_both() -> bool:
	return two_handed and _stance > 0.0


## A staff, or a spear not levelled, upright in the right hand.
func shaft_up() -> bool:
	if not in_hand("weapon"):
		return false
	var m := (_held["weapon"] as Node).get_child(0)
	return bool(m.get_meta("staff", false)) or (bool(m.get_meta("spear", false)) and not spear_level)


## A spear levelled to fight.
func spear_out() -> bool:
	return spear_level and in_hand("weapon") and bool((_held["weapon"] as Node).get_child(0).get_meta("spear", false))


## The fingers closed (0 open .. 1) on hand `s` (0 right, 1 left), the gloves' too.
func show_fist(s: int, v: float) -> void:
	for mi: Variant in [_mesh] + _layers.values():
		if mi is MeshInstance3D and is_instance_valid(mi):
			var i: int = (mi as MeshInstance3D).find_blend_shape_by_name(FISTS[s])
			if i >= 0:
				(mi as MeshInstance3D).set_blend_shape_value(i, v)


## Puts a model into a hold (replacing what was there); path "" empties it. rot: optional
## rotation override (staves stand upright: Vector3.ZERO).
func equip_model(key: String, path: String, rot: Variant = null, size := 1.0) -> void:
	if _held.has(key):
		(_held[key] as Node).queue_free()
		_held.erase(key)
	_slung.erase(key)
	if key == "helmet":
		var layer: Array = HEAD_LAYERS.get(path.get_file().get_basename(), ["", 0])
		set_layer("head", layer[0], true)
		helmet_worn = layer[0] != ""
		if _layers.has("hair"):
			(_layers["hair"] as MeshInstance3D).visible = not helmet_worn
		_face_shown = FACE_SHOWN[int(layer[2]) if layer.size() > 2 else int(layer[1])] if helmet_worn else []
		_head_kind = int(layer[1]) if helmet_worn else -1
		if helmet_worn:
			var hm := ShaderMaterial.new()
			hm.shader = load("res://shaders/headgear.gdshader")
			hm.set_shader_parameter("kind", int(layer[1]))
			(_layers["head"] as MeshInstance3D).material_override = hm
			_tint_hood()
			return
	if path == "":
		if key == "helmet":
			helmet_worn = false
		return
	var h: Array = HOLD[key]
	var offset: Vector3 = h[1]
	var scale_f: float = h[3] * size
	if key == "weapon" and path.get_file().begins_with("staff"):
		scale_f *= STAFF_SCALE        # staves were too long: they stood far over the head
		# Held about the middle, the top tipped a little outward and forward (clear of the robe).
		offset = _mh_grip(false) if mh != "" else STAFF_GRIP
		rot = STAFF_TILT
	elif mh != "" and key in ["weapon", "offhand", "bow"]:
		offset = _mh_grip(key != "weapon")     # (the bow's grip too: through the hand it showed)
	var att := _attach(h[0], path, offset, rot if rot != null else h[2], scale_f)
	if att and path.get_file().begins_with("axe"):
		# The axe model's blade points along its -Z: turned about the haft, the edge faces
		# forward and down when standing (as the swings strike), not up.
		var am := att.get_child(0) as Node3D
		am.transform.basis = am.transform.basis * Basis(Vector3.UP, PI)
	if att:
		_held[key] = att
		att.set_meta("scale_f", scale_f)
		if key == "weapon":
			_grip = null
			(att.get_child(0) as Node3D).set_meta("staff", path.get_file().begins_with("staff"))
			(att.get_child(0) as Node3D).set_meta("spear", path.get_file().begins_with("spear"))
			(att.get_child(0) as Node3D).set_meta("rest", (att.get_child(0) as Node3D).transform)
		if key == "bow":
			var m := att.get_child(0) as Node3D
			m.set_meta("rest", m.transform)
			m.set_meta("aim", _hold_xf(_skel.find_bone(h[0]), offset, BOW_AIM, scale_f))
		if (stowed and key in STOWABLE) or bool(_hidden.get(key, false)):
			att.visible = false
	if key == "helmet":
		helmet_worn = att != null
	if key == "weapon":
		_fit_trail()
		_update_grip()
		if anim:
			anim.keep_arms_in_air = path.get_file().begins_with("staff")
	if _fade > 0.0:
		set_fade.call_deferred(_fade)


## Something carried on a bone (a spell's glow in the hand): returns the attachment; free it to
## take it off.
## A bone's place in the world (Vector3.INF when there is no such bone): the wings follow the chest.
func bone_global(bone: String) -> Vector3:
	if _skel == null:
		return Vector3.INF
	var i := _skel.find_bone(bone)
	if i < 0:
		return Vector3.INF
	return _skel.global_transform * _skel.get_bone_global_pose(i).origin


## How a bone is turned from its rest now, in world space (the lean of FlyPose, SneakPose and the
## animation): what rides on it (DemonWings) turns with it. Identity without the bone.
func bone_turn(bone: String) -> Basis:
	if _skel == null:
		return Basis.IDENTITY
	var i := _skel.find_bone(bone)
	if i < 0:
		return Basis.IDENTITY
	var sb := _skel.global_basis.orthonormalized()
	var local := _skel.get_bone_global_pose(i).basis.orthonormalized() * _skel.get_bone_global_rest(i).basis.orthonormalized().inverse()
	return (sb * local * sb.inverse()).orthonormalized()


## The top of what is on the head (hair, a hat, a helm, a headdress), in m over the head's bone, as the
## body stands at rest.
func head_height() -> float:
	if _head < 0:
		return 0.25
	var base := _skel.get_bone_global_rest(_head).origin.y
	var top := base + 0.2
	for part: String in _layers:
		if "_head" in part or "_cap" in part or "hair" in part or part.begins_with("gear/shaman_"):
			var mi := _layers[part] as MeshInstance3D
			if mi and mi.visible and mi.mesh:
				top = maxf(top, mi.mesh.get_aabb().end.y)
	return clampf(top - base, 0.15, 0.6)


func attach_to_bone(bone: String, node: Node3D, offset := Vector3.ZERO) -> BoneAttachment3D:
	if _skel.find_bone(bone) < 0:
		return null
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	_skel.add_child(att)
	att.add_child(node)
	node.position = offset
	return att


## The main weapon's enchantment (Items.ENCHANTS: "flame", "lightning", "poison", "drain", "" none): its
## look on the blade (EnchantFx). Not on a bow: there its arrows carry it (Projectile.arrow).
var enchant := ""


## `off`: the off-hand weapon's (only the shaman's weapon enchants show there).
func set_enchant(kind: String, off := "") -> void:
	enchant = kind
	var glow := 0.25 if kind == "flame" and off == "flame" else 1.0
	_enchant_on("weapon", kind, glow)
	_enchant_on("offhand", off, glow)


func _enchant_on(key: String, kind: String, glow := 1.0) -> void:
	var old: Node = _held[key].get_node_or_null("Enchant") if _held.has(key) else null
	if old:
		old.name = "Old"                      # (freed at the frame's end: its name for the new one)
		old.queue_free()
	if kind == "" or not _held.has(key):
		return
	var att := _held[key] as Node3D
	var m := att.get_child(0) as Node3D
	# The blade from the model's bounds (as WeaponTrail.fit): the far end from the grip is the
	# tip; the blade starts a fifth of the way out (on a bow: its whole length).
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		var xf := m.global_transform.affine_inverse() * mi.global_transform if mi.is_inside_tree() else mi.transform
		var b: AABB = xf * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return
	var ax := box.get_longest_axis_index()
	var c := box.get_center()
	var lo := c
	var hi := c
	lo[ax] = box.position[ax]
	hi[ax] = box.end[ax]
	if absf(box.position[ax]) > absf(box.end[ax]):
		var t := lo
		lo = hi
		hi = t
	var from := lo.lerp(hi, maxf(0.22, _guard_end(m, ax, lo[ax], hi[ax], c)))
	var fx := EnchantFx.make(kind, m.transform * from, m.transform * hi)
	fx.glow = glow
	att.add_child(fx)


## Where the grip and guard end, as a share of the way from grip end `g0` to tip `g1` along
## axis `ax` (in `m`'s space): just past the widest part of the weapon's lower half, its guard
## (a dagger's grip and guard are nearly half its length; drops strayed onto the handle).
## A haft without a guard counts whole, up to half the length.
static func _guard_end(m: Node3D, ax: int, g0: float, g1: float, c: Vector3) -> float:
	var span := g1 - g0
	if absf(span) < 0.001:
		return 0.0
	var pts: Array[Vector2] = []          # (share along, distance off the axis)
	var widest := 0.0
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var xf := m.global_transform.affine_inverse() * mi.global_transform if mi.is_inside_tree() else mi.transform
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p := xf * v
				var f := (p[ax] - g0) / span
				if f < 0.0 or f > 0.55:
					continue
				var off := p - c
				off[ax] = 0.0
				pts.append(Vector2(f, off.length()))
				widest = maxf(widest, off.length())
	var end := 0.0
	for q in pts:
		if q.y > widest * 0.6:
			end = maxf(end, q.x)
	return minf(end + 0.03, 0.55)


## Carried on the back (a hunter's bow while he fights in melee): the attachment moved from the hand to the upper chest, the model laid across the back
## (BACK: offset from the bone, rotation in degrees, in the body's space as HOLD); back in the
## hand when off.
const BACK := {
	"bow": [Vector3(0.0, 0.08, -0.17), Vector3(0, 90, 35)],
}
var _slung := {}


func slung(key: String) -> bool:
	return bool(_slung.get(key, false))


func sling(key: String, on: bool) -> void:
	if not _held.has(key) or slung(key) == on or _skel == null:
		return
	var att := _held[key] as BoneAttachment3D
	if att.get_child_count() == 0:
		return
	var back := ""
	for b in ["UpperChest", "Chest", "Spine"]:
		if _skel.find_bone(b) >= 0:
			back = b
			break
	if back == "":
		return
	_slung[key] = on
	var m := att.get_child(0) as Node3D
	if on:
		m.set_meta("hand_xf", m.transform)
		att.bone_name = back
		m.transform = _hold_xf(_skel.find_bone(back), BACK[key][0], BACK[key][1], float(att.get_meta("scale_f", 1.0)))
	else:
		att.bone_name = String(HOLD[key][0])
		m.transform = m.get_meta("hand_xf")
	if key == "weapon":
		if _ik:
			_ik.active = not on and two_handed and _stance > 0.0
		if trail:
			trail.visible = not on


## A held item put away out of sight (a hunter's melee weapons while he shoots).
var _hidden := {}


func hide_held(key: String, on: bool) -> void:
	if bool(_hidden.get(key, false)) == on:
		return
	_hidden[key] = on
	if _held.has(key):
		(_held[key] as Node3D).visible = not on and not stowed
	if key == "weapon":
		if trail:
			trail.visible = not on
		if _ik:
			_ik.active = not on and two_handed and _stance > 0.0


## Weapons and shield put away (sitting at a camp fire): hidden until drawn again.
const STOWABLE := ["weapon", "shield", "bow", "offhand"]
var stowed := false


func stow(on: bool) -> void:
	stowed = on
	for key in STOWABLE:
		if _held.has(key):
			(_held[key] as Node3D).visible = not on and not bool(_hidden.get(key, false))


func _fit_trail() -> void:
	if trail == null:
		return
	var att: Node = _held.get("weapon")
	trail.weapon = null
	if att and att.get_child_count() > 0:
		trail.fit(att.get_child(0) as Node3D)


## A node made in code (a king's Crown) worn on `bone`, placed like _attach's models.
func attach_node(bone: String, node: Node3D, offset: Vector3, rot_deg := Vector3.ZERO, scale_f := 1.0) -> BoneAttachment3D:
	var idx := _skel.find_bone(bone)
	if idx < 0:
		return null
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	_skel.add_child(att)
	node.transform = _hold_xf(idx, offset, rot_deg, scale_f)
	att.add_child(node)
	return att


func _attach(bone: String, path: String, offset: Vector3, rot_deg: Vector3, scale_f: float) -> BoneAttachment3D:
	var idx := _skel.find_bone(bone)
	if idx < 0 or not ResourceLoader.exists(path):
		return null
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	_skel.add_child(att)
	var m: Node3D = load(path).instantiate()
	m.transform = _hold_xf(idx, offset, rot_deg, scale_f)
	if path.get_file().get_basename() in STEEL_ARMS:
		_worn_steel(m)
	att.add_child(m)
	return att


const STEEL_ARMS := ["sword", "greatsword", "dagger", "cutlass", "scimitar", "spear"]
static var _steel_mats := {}            ## a weapon's imported steel material -> its worn-steel one


## The blade's steel (the imported "steel"/"dark_steel" materials) as worn steel (metal.gdshader,
## the plate armour's look), keeping its colour and texture.
static func _worn_steel(model: Node) -> void:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if sm == null or not (sm.resource_name.begins_with("steel") or sm.resource_name.begins_with("dark_steel")):
				continue
			if not _steel_mats.has(sm):
				var w := ShaderMaterial.new()
				w.shader = preload("res://shaders/metal.gdshader")
				w.set_shader_parameter("tint", sm.albedo_color)
				if sm.albedo_texture:
					w.set_shader_parameter("albedo_tex", sm.albedo_texture)
				w.set_shader_parameter("grit_tex", GRIT_TEX)
				_steel_mats[sm] = w
			mi.set_surface_override_material(i, _steel_mats[sm])


## Long pointed ears (goblins): a cupped leaf each side of the head on the head bone, pointing
## out, a little up and back. `length` in m (the body's units, before any head scaling).
func _add_ears(skin: Color, length: float, build := Vector3.ONE) -> void:
	var idx := _skel.find_bone("Head")
	if idx < 0:
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = skin * 0.85        # thin and in full light: a little darker than the face to match
	m.roughness = 0.95
	m.metallic_specular = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := _ear_mesh(length)
	for sgn in [-1.0, 1.0]:
		var att := BoneAttachment3D.new()
		att.bone_name = "Head"
		_skel.add_child(att)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		att.add_child(mi)
		# On the side of the head at eye height (the face's line is HEAD_SIDE off the bone), the
		# base a little inside the skin, pointing out and up (40 degrees) and a little back.
		var off := Vector3(HEAD_SIDE + sgn * 0.064, 0.095, 0.035)
		var rot := Vector3(0, -15 * sgn, 40 * sgn)
		var xf := _hold_xf(idx, off, rot, 1.0)
		if sgn < 0:
			xf.basis = xf.basis * Basis.from_scale(Vector3(-1, 1, 1))   # mirrored (built along +X)
		# The body's build (a non-uniform scale on the whole model) is taken back out of the ears,
		# like out of the head (body_slots head_unbuild): stretched, the base stood off the head.
		var rel := Transform3D()
		var nn: Node = _skel
		while nn != _body:
			rel = (nn as Node3D).transform * rel
			nn = nn.get_parent()
		var rb := (rel * _skel.get_bone_global_rest(idx)).basis.orthonormalized()
		var unbuild := rb.inverse() * Basis.from_scale(Vector3(1.0 / build.x, 1.0 / build.y, 1.0 / build.z)) * rb
		mi.transform = Transform3D(unbuild, Vector3.ZERO) * xf


## An ear: a pointed leaf along +X (base at 0), widest near the base, cupped forward, a little
## thicker at the rim.
static func _ear_mesh(length: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 10
	var w := 5
	var pts := []
	for i in n + 1:
		var t := float(i) / n
		var half := length * 0.22 * pow(1.0 - t, 0.75) * (0.6 + 0.4 * sin(PI * minf(t * 1.6, 1.0)))
		var row := []
		for j in w + 1:
			var u := float(j) / w * 2.0 - 1.0          # -1 bottom .. 1 top edge
			var cup := (1.0 - u * u) * half * 0.35      # the middle forward, a hollow behind
			row.append(Vector3(t * length, u * half - t * length * 0.08, cup))
		pts.append(row)
	for i in n:
		for j in w:
			var a: Vector3 = pts[i][j]
			var b: Vector3 = pts[i + 1][j]
			var c: Vector3 = pts[i + 1][j + 1]
			var d: Vector3 = pts[i][j + 1]
			for v in [a, b, c, a, c, d]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Two-handed weapons: the left hand holds the grip below the right one (TwoHandGrip on the
## skeleton, its target on the weapon GRIP2 m toward the pommel), so every swing is two-handed:
## the right arm leads, the left follows the hilt.
const GRIP2 := 0.10
var two_handed := false
var _ik: TwoHandGrip
var _grip: Node3D


## The upper body turned against the legs by `rad` (TorsoTwist; strafing).
var _twist: TorsoTwist


func set_torso_twist(rad: float) -> void:
	if _twist == null:
		if absf(rad) < 0.001:
			return
		_twist = TorsoTwist.new()
		_twist.name = "TorsoTwist"
		_skel.add_child(_twist)
	_twist.angle = rad


func set_two_handed(on: bool) -> void:
	two_handed = on
	if not on:
		_stance = 0.0
		if anim:
			anim.set_two_handed(0.0)
	_update_grip()


## Out of combat a two-hander is carried in the right hand like a one-hander; in combat
## (`fighting`) both hands take it: the two-handed hold and the left hand on the grip ease in
## over STANCE_TIME s (and out again).
const STANCE_TIME := 0.35
var _stance := 0.0


func set_two_hand_stance(fighting: bool, dt: float) -> void:
	if not two_handed:
		return
	fighting = fighting and not slung("weapon") and not bool(_hidden.get("weapon", false))
	# (A spell: the left hand lets go of the haft for its gesture, quickly.)
	var spell := anim != null and anim.gesturing()
	var want := 1.0 if fighting and not spell else 0.0
	# Exactly: "about equal" left a remainder of 0.000005 now and then, the grip still on for it, and
	# after the fight the left arm reached for the haft behind his back until the next one.
	if _stance == want:
		return
	_stance = move_toward(_stance, want, dt / (0.1 if spell else STANCE_TIME))
	var k := _stance * _stance * (3.0 - 2.0 * _stance)
	if anim:
		anim.set_two_handed(k)
	if _ik:
		_ik.amount = k
		_ik.active = k > 0.0


func _update_grip() -> void:
	var att := _held.get("weapon") as BoneAttachment3D
	if not two_handed or att == null or att.get_child_count() == 0:
		if _ik:
			_ik.active = false
		return
	var m := att.get_child(0) as Node3D
	if _ik == null:
		_ik = TwoHandGrip.new()
		_ik.name = "TwoHandGrip"
		_skel.add_child(_ik)
	if _grip == null or not is_instance_valid(_grip) or _grip.get_parent() != m:
		# The grip below the right hand: along the model's long axis, away from the blade's tip
		# (the end farther from the model's origin, which is where the right hand holds it).
		var box := AABB()
		var first := true
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			var bx := (m.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
			box = bx if first else box.merge(bx)
			first = false
		var axis := box.get_longest_axis_index()
		var dir := Vector3.ZERO
		dir[axis] = -1.0 if absf(box.end[axis]) > absf(box.position[axis]) else 1.0   # toward the pommel
		_grip = Node3D.new()
		_grip.name = "Grip2"
		m.add_child(_grip)
		_grip.position = dir * GRIP2 / maxf(m.scale.x, 0.001)
	_ik.grip = _grip
	# The left fist, as the right one holds it: its place and the haft's line (Y, toward the blade).
	_ik.fist = _hold_xf(_skel.find_bone("LeftHand"), _mh_grip(true) if mh != "" else HOLD["offhand"][1], HOLD["offhand"][2], 1.0)
	_ik.tip = -_grip.position.normalized()
	var k := _stance * _stance * (3.0 - 2.0 * _stance)
	_ik.amount = k
	_ik.active = k > 0.0
	if anim:
		anim.set_two_handed(k)


## A held model's transform under its bone: placed in character space (Y up, +Z = the body's
## front) relative to the bone's rest.
## Where something sits on `bone` at `offset` (m, up and forward as the body faces at rest), turned `rot_deg`.
func hold_on(bone: String, offset: Vector3, rot_deg := Vector3.ZERO) -> Transform3D:
	return _hold_xf(_skel.find_bone(bone), offset, rot_deg, 1.0)


func _hold_xf(idx: int, offset: Vector3, rot_deg: Vector3, scale_f: float) -> Transform3D:
	var rel := Transform3D()
	var n: Node = _skel
	while n != _body:
		rel = (n as Node3D).transform * rel
		n = n.get_parent()
	var rest := rel * _skel.get_bone_global_rest(idx)
	var want := Transform3D(Basis.from_euler(rot_deg * PI / 180.0).scaled(Vector3.ONE * scale_f), rest.origin + offset)
	return rest.affine_inverse() * want


## A staff stays upright in the hand whatever the arm does (walking, casting with the hand
## raised: it turned upside down with the hand), turned about the grip, its top leaning forward
## and its foot out, clear of the robe; in a melee swing it swings with the hand, its head out
## past the fingers.
const STAFF_LEAN := 0.08           ## radians: the foot outward
const STAFF_FORWARD := 0.22        ## radians: the top forward (more: the shaft clear of the robe)
const STAFF_ABOVE := 0.16          ## m over its middle a staff is held (in the model's size)
const SPEAR_BUTT := 0.95           ## m from a spear's grip to the end of its shaft (tools/pipeline/foe_arms.py)
const SPEAR_FORWARD := 0.05
const SPEAR_CHOKE := 0.4           ## m further up the shaft it is gripped to fight (its head went through who it struck)
var _staff_up := 1.0
## A spear is carried upright like a staff, its butt just off the ground, and levelled to fight.
var spear_level := false


func _staff_update() -> void:
	if not _held.has("weapon"):
		return
	var att := _held["weapon"] as BoneAttachment3D
	if not is_instance_valid(att) or att.get_child_count() == 0:
		return
	var m := att.get_child(0) as Node3D
	var spear: bool = m.get_meta("spear", false)
	if not spear and not m.get_meta("staff", false):
		return
	var dt := get_process_delta_time()
	var down := anim != null and (anim.swinging() or (spear and (spear_level or anim.is_dead_state())))
	_staff_up = move_toward(_staff_up, 0.0 if down else 1.0, dt * (4.0 if spear else 6.0))
	var rest: Transform3D = m.get_meta("rest")
	# In a swing the staff goes with the hand, its head out past the fingers (along the hand:
	# held as in the idle pose it pointed back past the elbow, upside down with the arm raised):
	# the idle hold turned half round about the fist.
	var grip := att.global_position + att.global_basis.y.normalized() * 0.075
	var fist := MH_GRIPS.has(mh)
	if fist:
		grip = att.global_transform * _hold_xf(_skel.find_bone("RightHand"), _mh_grip(false), Vector3.ZERO, 1.0).origin
	var lg := (att.global_transform * rest).affine_inverse() * grip
	var flip := Basis(Vector3.RIGHT, PI)
	var swing_rest := rest * Transform3D(Basis(), Vector3(0, -SPEAR_CHOKE, 0)) if spear else rest * Transform3D(flip, lg - flip * lg)
	if fist and not spear:
		# (A closed hand: the staff through it like any handle.)
		swing_rest = _hold_xf(_skel.find_bone("RightHand"), _mh_grip(false), HOLD["weapon"][2], float(att.get_meta("scale_f", 1.0)))
		lg = (att.global_transform * swing_rest).affine_inverse() * grip
	var held := att.global_transform * swing_rest
	if _staff_up <= 0.0:
		m.transform = swing_rest
		return
	# The fist: along the hand from the wrist (the bone's origin).
	var local_grip := held.affine_inverse() * grip
	var scale_v := held.basis.get_scale()
	# Upright in the character's frame: the foot out to the hand's side, the top a bit forward.
	var fwd := -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var out := grip - global_position
	out.y = 0.0
	out = (out - fwd * out.dot(fwd)).normalized() if out.length() > 0.01 else Vector3.ZERO
	var up := (Vector3.UP * cos(STAFF_LEAN) - out * sin(STAFF_LEAN)).normalized()
	var lean := SPEAR_FORWARD if spear else STAFF_FORWARD
	up = (up * cos(lean) + fwd * sin(lean)).normalized()
	var z := fwd - up * fwd.dot(up)
	z = z.normalized()
	var x := up.cross(z)
	var target := Basis(x, up, z)
	var q := held.basis.orthonormalized().get_rotation_quaternion().slerp(target.get_rotation_quaternion(), _staff_up)
	var b := Basis(q).scaled(scale_v)
	# The shaft's axis (the model's x = z = 0) through the fist, so the hand closes round it (the
	# fist's own offset from the axis, and a push out from the robe, left it floating beside it).
	var held_at := local_grip.y
	if spear:
		held_at = minf(held_at, (grip.y - global_position.y) / scale_v.y + 0.04 - SPEAR_BUTT)      # (lower on the shaft when it stands)
	elif fist:
		held_at += STAFF_ABOVE
	var on_axis := Vector3(0, held_at, 0).lerp(local_grip, 1.0 - _staff_up)
	m.global_transform = Transform3D(b, grip - b * on_axis)


var _bow_aim := 0.0


## Shooting (BowDraw): the string drawn back to the cheek over DRAW_TIME s, let go, and the
## arms back to the animation's. Held fully drawn while `bow_hold` (a cast: Aimed Shot).
const DRAW_TIME := 0.3
const HOLD_DROP := 0.3               ## BowDraw.aim_drop while held drawn (Aimed Shot: aimed level, not up)
const LOOSE_TIME := 0.08
const DRAW_FADE := 0.3
var _draw: BowDraw
var _draw_t := -1.0
var _draw_hold := false


## Starts a shot; the s until the string is let go (when the arrow leaves). Drawn already (held
## through a cast): let go at once.
func bow_shot() -> float:
	if not _held.has("bow") or _skel == null:
		return 0.0
	if _draw == null:
		_draw = BowDraw.new()
		_draw.name = "BowDraw"
		_skel.add_child(_draw)
	_draw_hold = false
	if _draw_t >= DRAW_TIME * 0.9 and _draw_t <= DRAW_TIME:
		_draw_t = DRAW_TIME
		return 0.0
	_draw_t = 0.0
	return DRAW_TIME


func bow_hold(on: bool) -> void:
	if on and not _draw_hold:
		if _draw_t < 0.0 or _draw_t > DRAW_TIME:
			bow_shot()
		_draw_hold = true
	elif not on and _draw_hold:
		_draw_hold = false
		_draw_t = DRAW_TIME + LOOSE_TIME       # (a cast broken off: the string eased back)


## Lets go of it all (the archer fell): the arms back to the animation's.
func bow_drop() -> void:
	_draw_t = -1.0
	_draw_hold = false
	if _draw:
		_draw.active = false


func _draw_update(dt: float) -> void:
	if _draw == null:
		return
	if _draw_t < 0.0:
		_draw.active = false
		return
	_draw_t += dt
	if _draw_hold:
		_draw_t = minf(_draw_t, DRAW_TIME)
	var t := _draw_t
	_draw.active = true
	_draw.aim_drop = move_toward(_draw.aim_drop, HOLD_DROP if _draw_hold else 0.0, dt * 1.5)
	if t <= DRAW_TIME:
		_draw.draw = t / DRAW_TIME
		_draw.influence = minf(1.0, t / 0.1)
	else:
		_draw.draw = 1.0 + minf(1.0, (t - DRAW_TIME) / LOOSE_TIME)
		var f := (t - DRAW_TIME - LOOSE_TIME) / DRAW_FADE
		_draw.influence = clampf(1.0 - f, 0.0, 1.0)
		if f >= 1.0:
			_draw_t = -1.0
			_draw.active = false


## The bow from its rest hold (0) to its shooting hold (1), eased over about 0.2 s.
func set_bow_aim(on: bool, dt: float) -> void:
	if not _held.has("bow") or slung("bow"):
		return
	_draw_update(dt)
	var m := (_held["bow"] as Node).get_child(0) as Node3D
	var goal := 1.0 if on else 0.0
	if is_equal_approx(_bow_aim, goal) and goal == 1.0 and m.has_meta("set"):
		return
	_bow_aim = move_toward(_bow_aim, goal, dt * 5.0)
	m.set_meta("set", true)
	var att := m.get_parent() as Node3D
	var aim: Transform3D = att.global_transform * (m.get_meta("aim") as Transform3D)
	var rest := _bow_rest(att.global_transform * (m.get_meta("rest") as Transform3D))
	m.global_transform = rest.interpolate_with(aim, _bow_aim)


## The bow at rest, every frame (the hand turns with every gait): its length where the hold puts
## it, turned about that length so the string (the model's -z) faces up and a little in, nearer
## the arm than the body; a fixed turn in the hand had it below the bow or outside the arm.
func _bow_rest(g: Transform3D) -> Transform3D:
	var sc := g.basis.get_scale()
	var length := g.basis.y.normalized()
	var inward := global_position + Vector3(0, 1.0 * scale.y, 0) - g.origin
	inward.y = 0.0
	var want := Vector3.UP + inward.normalized() * 0.45     # (the string up beside the arm, a little in)
	var string := want - length * want.dot(length)
	if string.length() < 0.05:
		string = inward - length * inward.dot(length)
	if string.length() < 0.001:
		return g
	var z := -string.normalized()
	var x := length.cross(z).normalized()
	return Transform3D(Basis(x * sc.x, length * sc.y, z * sc.z), g.origin)


## Every frame after the animation: the staff's hold; under headgear the head's middle and
## directions for the body shader (what of the head is drawn), in the mesh's space of this frame's
## pose (in _process it was a frame late).
func _head_update() -> void:
	_staff_update()
	if mat == null:
		return
	mat.set_shader_parameter("hide_hair", not _face_shown.is_empty())
	if _face_shown.is_empty() and head_egg <= 0.0 and not _beard:
		return
	if not _mesh.is_inside_tree():
		return                         # (a body built before it is in the world, or leaving it)
	var to_mesh := _mesh.global_transform.affine_inverse() * _skel.global_transform
	var pose := _skel.get_bone_global_pose(_head)
	var turn := to_mesh.basis * pose.basis * _skel.get_bone_global_rest(_head).basis.inverse()
	var hs := turn.get_scale().x           # a scaled head (Proportions): the offsets scale with it
	var up := (turn * Vector3.UP).normalized()
	var fwd := (turn * Vector3.BACK).normalized()
	# The head's middle (headgear.py's HC): 10 cm over the head bone and 9 cm ahead of it (the
	# bone sits at the back of the neck; from there the ears counted as "ahead" and showed).
	var side := (turn * Vector3.RIGHT).normalized()
	mat.set_shader_parameter("head_center", to_mesh * pose.origin + (up * 0.10 + fwd * HEAD_AHEAD + side * HEAD_SIDE) * hs)
	mat.set_shader_parameter("head_up", up)
	mat.set_shader_parameter("head_fwd", fwd)
	mat.set_shader_parameter("head_size", hs)
	if not _face_shown.is_empty():
		mat.set_shader_parameter("face_cos", _face_shown[0])
		mat.set_shader_parameter("brow", _face_shown[1])
		mat.set_shader_parameter("face_low", float(_face_shown[2]) if _face_shown.size() > 2 else -1.0)


## See-through (0 solid .. 1 gone): the whole figure with what it holds and wears (a rogue in
## stealth: 0.5). Imported models (weapons) get see-through copies of their materials (their
## own instance fade didn't take); the shaded parts fade by the instance's transparency. Things
## equipped later fade too (equip_model).
var _fade := 0.0
var _fade_mats := {}               ## material -> its see-through copy (set_fade)


var _skin_mat: ShaderMaterial          ## the MakeHuman body's skin (shaders/mh_skin)


## Grey smoke winding round the body (a rogue in stealth: StealthSmoke), faded in and out.
var _smoke: StealthSmoke


func set_smoke(on: bool) -> void:
	if _smoke == null:
		if not on or _skel == null:
			return
		_smoke = StealthSmoke.new()
		add_child(_smoke)
		_smoke.build(_skel)
	_smoke.set_on(on)


## The smoke gone at once (Main._warm_up).
func end_smoke() -> void:
	if _smoke:
		_smoke.clear()


func set_fade(f: float) -> void:
	_fade = f
	if _skin_mat:
		_skin_mat.shader = preload("res://shaders/mh_skin_fade.gdshader") if f > 0.0 else preload("res://shaders/mh_skin.gdshader")
		_skin_mat.set_shader_parameter("fade_alpha", 1.0 - f)
	for part in _dress:
		# The MakeHuman body's parts: the see-through variant of their shader.
		# (In Shadow Form their own one is put away and all share its black one: that one was turned
		# into cloth here, and he stood in his clothes among the dark flames.)
		var layer := _layers.get(part) as MeshInstance3D
		var pm := layer.get_meta("shadow_own", layer.material_override) as ShaderMaterial if layer else null
		if pm and pm.shader in [preload("res://shaders/cloth.gdshader"), preload("res://shaders/cloth_fade.gdshader")]:
			pm.shader = preload("res://shaders/cloth_fade.gdshader") if f > 0.0 else preload("res://shaders/cloth.gdshader")
			pm.set_shader_parameter("fade_alpha", 1.0 - f)
	if _eye_mat:
		_eye_mat.set_shader_parameter("hidden", f > 0.0)      # (through a see-through head they shone out of the back of it)
	for gi in find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		# No shadow while see-through: dithered, the parts still cast half a one, dark on the
		# ground right under the soles (the boots' undersides looked solid through it).
		if f > 0.0:
			if not g.has_meta("fade_shadow"):
				g.set_meta("fade_shadow", g.cast_shadow)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif g.has_meta("fade_shadow"):
			g.cast_shadow = g.get_meta("fade_shadow")
			g.remove_meta("fade_shadow")
		if g.material_override is ShaderMaterial and (g.material_override as ShaderMaterial).shader == preload("res://shaders/cloth_fade.gdshader"):
			g.transparency = 0.0
			continue
		g.transparency = 0.0 if (g == _mesh and _skin_mat) else f      # (the skin's shader fades itself; the eyes go below)
		var mi := g as MeshInstance3D
		if mi == null or mi.mesh == null or (mi.material_override != null and f > 0.0):
			continue
		if mi == _mesh and _skin_mat:
			continue                       # (skin and eyes: done above, in their own shaders)
		for k in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(k) as BaseMaterial3D
			if m == null:
				continue
			if f <= 0.0:
				if mi.get_surface_override_material(k) != null:
					mi.set_surface_override_material(k, m)      # its own again (null: errors)
				continue
			# One see-through copy per material, kept (freed while the renderer still drew with
			# it when stealth broke mid-fight: errors).
			var m2: BaseMaterial3D = _fade_mats.get(m)
			if m2 == null:
				m2 = m.duplicate() as BaseMaterial3D
				m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
				# Outer sides only: drawn from both, the face showed through the back of the head.
				m2.cull_mode = BaseMaterial3D.CULL_BACK
				_fade_mats[m] = m2
			# The eyes go with it: the depth pre-pass only writes fully opaque pixels, so through a
			# half see-through head they shone out of the back of it (a rogue in stealth).
			var eyes := m.resource_name.to_lower().begins_with("eye")
			m2.albedo_color.a = 0.0 if eyes else m.albedo_color.a * (1.0 - f)
			mi.set_surface_override_material(k, m2)


## The off hand's strike (dual wield): OffhandStab, two blows in turn. An axe or a mace (`chop`)
## slashes one way and the other, a dagger thrusts and slashes.
var _stab: OffhandStab
var _stab_n := 0


func offhand_stab(chop := false) -> void:
	if _stab == null:
		_stab = OffhandStab.new()
		_stab.name = "OffhandStab"
		_stab.busy = func() -> bool: return anim.swinging()
		_skel.add_child(_stab)
	_skel.move_child(_stab, -1)
	var clip: String = (["attack1", "attack2"] if chop else ["attack3", "attack1"])[_stab_n % 2]
	_stab_n += 1
	if not anim.lib.has_animation(clip):
		clip = "attack1"
	_stab.strike(anim.lib, clip, float(CharAnimator.IMPACT[clip]), CharAnimator.shot_rate(clip), CharAnimator.impact("offhand"))


## Panic (Fear): both arms up over the head, flailing (PanicArms, after every other change to the
## pose), eased in and out over PANIC_EASE s.
const PANIC_EASE := 0.25
var panicking := false
var _panic: PanicArms
var _panic_tw: Tween


func set_panic(on: bool) -> void:
	if on == panicking:
		return
	panicking = on
	if _panic == null:
		_panic = PanicArms.new()
		_panic.name = "PanicArms"
		_panic.influence = 0.0
		_skel.add_child(_panic)
	_skel.move_child(_panic, -1)              # last: over the two-handed grip too
	if _panic_tw:
		_panic_tw.kill()
	_panic.active = true
	_panic_tw = create_tween()
	_panic_tw.tween_property(_panic, "influence", 1.0 if on else 0.0, PANIC_EASE)
	if not on:
		_panic_tw.tween_callback(func(): _panic.active = false)


## A hairstyle (tools/pipeline/hair.py: crop, neat, swept, long, slick, messy, wild, knot,
## mohawk): the "hair" layer in `color`, made for the bald head (cfg "bald"). Under headgear
## the layer is hidden (the headgear shows).
func set_hairstyle(style: String, color: Color) -> void:
	set_layer("hair", "res://assets/gear/hair_%s.glb" % style, true)
	var mi := _layers.get("hair") as MeshInstance3D
	if mi == null:
		return
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/hair.gdshader")
	hm.set_shader_parameter("hair_color", color)
	hm.set_shader_parameter("strand_scale", 120.0 if style == "mohawk" else 700.0)
	mi.material_override = hm
	mi.visible = not helmet_worn


## Sneaking (a rogue in stealth): SneakPose (crouched, hunched, knees bent, the feet planted),
## eased in and out.
var _fly: FlyPose
var _fly_tw: Tween
var _fly_on := false


## Flying (the warlock's wings): the flying pose (FlyPose) eased in or out.
func set_fly(on: bool, calm := false, apart := false) -> void:
	if _fly:
		_fly.calm = calm
		_fly.apart = apart
	if on == _fly_on:
		return
	_fly_on = on
	if _fly == null:
		if not on:
			return
		_fly = FlyPose.new()
		_fly.name = "FlyPose"
		_fly.influence = 0.0
		_fly.calm = calm
		_fly.apart = apart
		_skel.add_child(_fly)
	if _fly_tw:
		_fly_tw.kill()
	_fly.active = true
	_fly_tw = create_tween()
	_fly_tw.tween_property(_fly, "influence", 1.0 if on else 0.0, 0.35)
	if not on:
		_fly_tw.tween_callback(func(): _fly.active = false)


var _sneak: SneakPose
var _sneak_tw: Tween


func set_sneak(on: bool) -> void:
	if _sneak == null:
		if not on:
			return
		_sneak = SneakPose.new()
		_sneak.name = "SneakPose"
		_sneak.influence = 0.0
		_sneak.anim = anim
		_sneak.body = self
		_skel.add_child(_sneak)
		_skel.move_child(_sneak, 0)               # first: the arms' modifiers act on the crouched pose
	if _sneak_tw:
		_sneak_tw.kill()
	_sneak.active = true
	_sneak_tw = create_tween()
	_sneak_tw.tween_property(_sneak, "influence", 1.0 if on else 0.0, 0.3)
	if not on:
		_sneak_tw.tween_callback(func(): _sneak.active = false)
