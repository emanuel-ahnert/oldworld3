class_name TownHouse
extends RefCounted
## The towns' houses (tools/pipeline/housekit.py and one script per land, built by
## tools/build_houses.sh): modelled in real size, so they are placed as they are (not scaled by a
## door: Placement). The models bring their collision with them (arcades, stairs and terraces can
## be walked on) and only names for their materials, which are shared here; plaster and paint come
## in COATS.

const DIR := "res://assets/buildings/"
## Land's folder / name -> [breadth (m, what a town keeps clear for it), its front from its middle (m)].
const HOUSES := {
	"med/taverna": [16.0, 5.2], "med/cyclades": [11.4, 3.6], "med/townhouse": [9.0, 4.1], "med/stonehouse": [10.2, 4.6],
	"med/chapel": [8.6, 5.0], "med/towerhouse": [10.0, 3.9],
	"grass/tavern": [13.6, 6.0], "grass/cottage": [10.0, 3.7], "grass/fieldhouse": [9.6, 4.2], "grass/townhouse": [8.6, 4.2], "grass/stonefarm": [11.4, 3.7],
	# the grassland villages' wooden ones (tools/pipeline/grass_huts.py)
	"grass/alehouse": [12.6, 5.2], "grass/logcot": [8.6, 2.9], "grass/plankhut": [7.2, 3.0], "grass/wattlehut": [9.6, 2.7], "grass/turfhut": [8.2, 3.3], "grass/leanto": [6.6, 2.4], "grass/polehouse": [7.2, 5.4],
	# the other lands' villages' (tools/pipeline/land_huts.py)
	"north/snowhall": [12.3, 5.3], "north/snowcot": [9.5, 2.8], "north/snowhut": [6.9, 3.0],
	"desert/mudinn": [10.8, 4.9], "desert/mudcube": [9.0, 2.6], "desert/clayhut": [6.7, 3.9], "desert/palmhut": [7.4, 3.6], "desert/goathair": [8.4, 2.9],
	"ancient/diginn": [10.1, 4.8], "ancient/brickcot": [7.1, 2.5], "ancient/matroof": [7.0, 2.5], "ancient/digtent": [8.4, 2.6],
	"med/fishinn": [11.3, 5.0], "med/drystone": [10.4, 3.7], "med/boathouse": [5.5, 3.4], "med/shepherd": [10.3, 2.5], "med/limecot": [6.1, 3.1],
	"unholy/darkinn": [12.3, 5.3], "unholy/blackcot": [9.5, 2.8], "unholy/boghut": [6.6, 4.4], "unholy/wryhut": [6.0, 2.2], "unholy/wedgehut": [6.8, 3.3],
	"undead/lastinn": [12.3, 5.3], "undead/blockhouse": [7.3, 2.7], "undead/patchcot": [9.5, 2.8], "undead/patchhut": [6.9, 3.0], "undead/mudcot": [10.3, 2.6],
	"north/meadhall": [16.5, 6.2], "north/logcabin": [10.2, 5.0], "north/loft": [9.0, 4.0], "north/stonehut": [8.8, 4.8], "north/roundhut": [9.4, 5.0], "north/vikinghouse": [9.4, 5.2],
	"desert/caravanserai": [14.0, 5.5], "desert/domehouse": [8.8, 4.0], "desert/bazaar": [8.8, 4.8], "desert/towerhouse": [9.6, 3.7], "desert/windhouse": [10.2, 4.3], "desert/rooftop": [11.4, 3.6],
	"ancient/pylon": [14.4, 5.2], "ancient/mudhouse": [11.0, 3.7], "ancient/villa": [10.4, 4.7], "ancient/stonehouse": [8.6, 4.4], "ancient/granaries": [9.8, 3.7], "ancient/reedhut": [8.6, 5.2],
	"unholy/gothicinn": [14.6, 6.0], "unholy/crooked": [8.8, 4.8], "unholy/chapel": [10.2, 6.4], "unholy/manor": [12.0, 5.0], "unholy/darkhouse": [9.2, 5.0], "unholy/gables": [10.6, 3.9],
	"undead/necrotower": [11.6, 5.6], "undead/plaguehouse": [9.4, 4.0], "undead/apothecary": [8.8, 3.7], "undead/plaguechapel": [8.8, 4.0], "undead/homestead": [9.4, 4.2], "undead/rothouse": [9.8, 3.8],
	"undead/ruinhouse": [9.6, 3.4], "undead/bonehut": [6.4, 4.4],
	# The graveyards' (Graveyard) and the necromancers' camp's (NecroCamp); one road shrine and one
	# barn for each land.
	"grave/crypt": [5.8, 3.7], "grave/mausoleum": [11.0, 6.5], "grave/tomb": [7.4, 4.7], "grave/palace": [33.2, 0.6],
	"grave/cauldron": [2.0, 1.0], "grave/altar": [2.4, 1.1], "grave/pole": [0.6, 0.3],
	"shrine/grass": [2.0, 0.8], "shrine/north": [2.0, 0.9], "shrine/desert": [2.2, 1.2], "shrine/ancient": [2.0, 1.2],
	"shrine/med": [2.3, 1.0], "shrine/unholy": [1.8, 0.9], "shrine/undead": [2.4, 0.8],
	"barn/grass": [12.0, 5.8], "barn/north": [12.0, 5.8], "barn/desert": [12.0, 5.6], "barn/ancient": [12.0, 5.6],
	"barn/med": [12.0, 5.8], "barn/unholy": [12.0, 5.8], "barn/undead": [12.0, 5.8],
}
## A zone's type -> its land here.
const LAND_OF := {"grassland": "grass", "mediterranean": "med", "north": "north", "desert": "desert", "ancient": "ancient", "unholy": "unholy", "undead": "undead"}
const CHAPELS := ["med/chapel", "unholy/chapel", "undead/plaguechapel"]     ## one to a town, no crafter before it
const ONE_COAT := ["med/cyclades", "med/chapel", "med/taverna"]       ## always the first coat
const RISE := 0.32                ## m: the floor over the highest ground under it: two steps up, the third just under the grass (at 0.36 its top lay level with the ground: they flickered)
const ON_GROUND := ["shrine/", "grave/cauldron", "grave/altar", "grave/pole"]     ## (these have the ground at 0)

## Material -> [texture, its tint]. (tools/pipeline/house_preview.py reads these tables too.)
const MATS := {
	"wall": ["tex/limewash", Color(1.0, 1.0, 1.0)],
	"white": ["tex/limewash", Color(1.0, 0.99, 0.96)],
	"dome": ["tex/limewash", Color(0.20, 0.42, 0.72)],
	"stone": ["tex/limewash", Color(0.93, 0.85, 0.70)],
	"rubble": ["tex/rubble", Color(1.0, 1.0, 1.0)],
	"field": ["tex/fieldstone", Color(1.0, 1.0, 1.0)],
	"ashlar": ["tex/ashlar", Color(0.80, 0.78, 0.74)],
	"mud": ["tex/mud", Color(0.86, 0.70, 0.50)],
	# (the villains' seats of some stories: Castle "own")
	"icewall": ["tex/ashlar", Color(0.74, 0.88, 1.0)],
	"brass": ["tex/ashlar", Color(0.86, 0.60, 0.24)],
	"blackstone": ["tex/ashlar", Color(0.20, 0.18, 0.19)],
	"bonewall": ["tex/fieldstone", Color(0.92, 0.85, 0.68)],
	"marble": ["tex/limewash", Color(0.94, 0.93, 0.89)],
	"cobble": ["tex/cobble", Color(0.66, 0.64, 0.61)],
	"tile": ["tex/claytile", Color(1.0, 1.0, 1.0)],
	"clay": ["tex/claytile", Color(1.0, 1.0, 1.0)],
	"thatch": ["tex/thatch", Color(0.92, 0.88, 0.80)],
	"straw": ["", Color(0.62, 0.50, 0.30)],
	"shingle": ["wood/oak", Color(0.95, 0.85, 0.75)],
	"slate": ["tex/slate", Color(0.42, 0.45, 0.52)],
	"turf": ["terrain/grass", Color(0.85, 0.75, 0.7)],
	"grass": ["", Color(0.34, 0.46, 0.15)],
	"snow": ["tex/limewash", Color(0.86, 0.91, 0.97)],
	"ice": ["", Color(0.75, 0.88, 0.98)],
	"timber": ["wood/oak", Color(0.68, 0.5, 0.35)],
	"log": ["wood/oak", Color(1.05, 0.82, 0.62)],
	"board": ["wood/oak", Color(0.95, 0.8, 0.65)],
	"paint": ["wood/hewn", Color(1.0, 1.0, 1.0)],
	"weave": ["tex/weave", Color(0.9, 0.85, 0.75)],
	"reed": ["", Color(0.66, 0.55, 0.33)],
	"leaf": ["", Color(0.25, 0.42, 0.13)],
	"flower": ["", Color(0.86, 0.16, 0.56)],
	"grape": ["", Color(0.28, 0.12, 0.34)],
	"fungus": ["tex/limewash", Color(0.75, 0.66, 0.42)],
	"bone": ["tex/limewash", Color(0.86, 0.80, 0.64)],
	"cloth": ["", Color(1.0, 1.0, 1.0)],
	"canvas": ["tex/limewash", Color(0.80, 0.69, 0.50)],   # (the tents in the villains' yards: Castle)
	"bronze": ["", Color(0.55, 0.40, 0.18)],
	"iron": ["", Color(0.12, 0.12, 0.13)],
	"dark": ["", Color(0.05, 0.045, 0.04)],
	"glass": ["", Color(0.14, 0.18, 0.21)],
	"coals": ["", Color(0.05, 0.045, 0.04)],         # (the smithy's: Workshop gives them their glow)
	"glow": ["", Color(1.0, 0.8, 0.5)],
	"witch": ["", Color(0.5, 1.0, 0.35)],             # the necromancers' green (never in the towns)
	"witchpane": ["", Color(0.05, 0.09, 0.05)],
}
## What a land has in another colour. "lamp": its windows' and lanterns' light, "panes": how bright
## the windows stand (by day too).
const LANDS := {
	"med": {"cobble": Color(1.35, 1.28, 1.14)},
	"grass": {"stone": Color(0.78, 0.75, 0.68), "timber": Color(0.60, 0.44, 0.32), "flower": Color(0.90, 0.22, 0.20)},
	"north": {"cobble": Color(0.66, 0.68, 0.72), "stone": Color(0.66, 0.67, 0.70), "timber": Color(0.80, 0.60, 0.45), "shingle": Color(0.62, 0.55, 0.50), "board": Color(0.98, 0.72, 0.54), "mud": Color(0.42, 0.36, 0.30),
		"thatch": Color(0.78, 0.74, 0.70), "turf": Color(0.92, 0.66, 0.70), "grass": Color(0.50, 0.46, 0.24), "bone": Color(0.80, 0.76, 0.68)},
	"desert": {"cobble": Color(1.5, 1.24, 0.92), "stone": Color(0.90, 0.76, 0.56), "ashlar": Color(0.88, 0.72, 0.52), "timber": Color(0.62, 0.44, 0.30), "dome": Color(0.18, 0.55, 0.58), "leaf": Color(0.30, 0.42, 0.16)},
	"ancient": {"cobble": Color(1.55, 1.32, 0.98), "stone": Color(0.92, 0.80, 0.58), "ashlar": Color(0.94, 0.80, 0.58), "mud": Color(0.80, 0.60, 0.42), "timber": Color(0.62, 0.45, 0.30), "thatch": Color(1.0, 0.92, 0.74), "white": Color(0.98, 0.95, 0.88)},
	"unholy": {"cobble": Color(0.46, 0.45, 0.48), "log": Color(0.62, 0.52, 0.47), "mud": Color(0.50, 0.46, 0.42), "stone": Color(0.42, 0.41, 0.44), "ashlar": Color(0.42, 0.42, 0.47), "field": Color(0.62, 0.60, 0.66), "timber": Color(0.66, 0.54, 0.52), "slate": Color(0.29, 0.30, 0.37), "shingle": Color(0.78, 0.72, 0.74),
		"board": Color(1.05, 0.96, 0.98), "leaf": Color(0.28, 0.12, 0.10), "lamp": Color(1.0, 0.45, 0.16), "panes": 0.10},
	"undead": {"cobble": Color(0.56, 0.55, 0.46), "log": Color(0.78, 0.68, 0.52), "mud": Color(0.66, 0.60, 0.46), "stone": Color(0.45, 0.46, 0.38), "ashlar": Color(0.30, 0.33, 0.31), "field": Color(0.66, 0.70, 0.56), "timber": Color(0.74, 0.66, 0.50), "slate": Color(0.24, 0.29, 0.27), "shingle": Color(0.82, 0.80, 0.62),
		"board": Color(0.98, 1.06, 0.76), "thatch": Color(0.55, 0.56, 0.42), "straw": Color(0.36, 0.36, 0.22), "turf": Color(0.5, 0.55, 0.3), "grass": Color(0.32, 0.36, 0.12), "leaf": Color(0.30, 0.34, 0.12),
		"cloth": Color(0.55, 0.52, 0.42), "lamp": Color(1.0, 0.58, 0.24), "panes": 0.07},
}
## [plaster ("wall"), shutters and doors ("paint")], one of them per house.
const COATS := {
	"med": [
		[Color(1.0, 0.80, 0.56), Color(0.42, 0.64, 0.86)],        # ochre, blue
		[Color(1.0, 0.70, 0.58), Color(0.34, 0.60, 0.44)],        # rose, green
		[Color(1.0, 0.92, 0.76), Color(0.75, 0.36, 0.24)],        # cream, oxblood
		[Color(0.98, 0.66, 0.42), Color(0.42, 0.72, 0.74)],       # apricot, sea green
	],
	"grass": [
		[Color(0.96, 0.92, 0.82), Color(0.34, 0.46, 0.30)],       # limed, moss green
		[Color(0.94, 0.80, 0.58), Color(0.48, 0.30, 0.20)],       # ochre, brown
		[Color(0.88, 0.72, 0.62), Color(0.30, 0.42, 0.52)],       # clay pink, slate blue
		[Color(0.90, 0.88, 0.74), Color(0.62, 0.24, 0.18)],       # straw, red
	],
	"north": [
		[Color(0.80, 0.78, 0.74), Color(0.52, 0.20, 0.15)],       # ox red
		[Color(0.80, 0.78, 0.74), Color(0.25, 0.36, 0.42)],       # blue grey
		[Color(0.80, 0.78, 0.74), Color(0.60, 0.42, 0.18)],       # yellow ochre
	],
	"desert": [
		[Color(0.98, 0.84, 0.64), Color(0.24, 0.56, 0.58)],       # sand, turquoise
		[Color(0.94, 0.72, 0.50), Color(0.26, 0.42, 0.66)],       # ochre, blue
		[Color(1.00, 0.92, 0.80), Color(0.56, 0.34, 0.20)],       # pale, cedar
	],
	"ancient": [
		[Color(1.00, 0.90, 0.72), Color(0.60, 0.26, 0.16)],       # limed, red ochre
		[Color(0.96, 0.78, 0.54), Color(0.22, 0.44, 0.56)],       # yellow ochre, Egyptian blue
	],
	"unholy": [
		[Color(0.66, 0.62, 0.60), Color(0.30, 0.12, 0.13)],       # ashen, dried blood
		[Color(0.50, 0.40, 0.42), Color(0.20, 0.20, 0.26)],       # plum, near black
		[Color(0.72, 0.68, 0.58), Color(0.22, 0.27, 0.22)],       # bone, dark green
	],
	"undead": [
		[Color(0.66, 0.68, 0.50), Color(0.26, 0.38, 0.22)],       # sallow, sick green
		[Color(0.60, 0.56, 0.44), Color(0.36, 0.30, 0.24)],       # mud, rot brown
	],
}

static var _mats := {}            ## "land/material(coat)" -> Material
static var _lock := Mutex.new()   ## (zones are built on another thread)


static func key_of(path: String) -> String:
	return path.trim_prefix(DIR).get_basename()


static func is_one(path: String) -> bool:
	return HOUSES.has(key_of(path))


static func is_chapel(path: String) -> bool:
	return key_of(path) in CHAPELS


## Whose colours it wears (LANDS, COATS).
static func land_of(key: String) -> String:
	match key.get_slice("/", 0):
		"shrine", "barn":
			return key.get_file()
		"grave":
			return "unholy" if key.get_file() in ["crypt", "mausoleum"] else "undead"
	return key.get_slice("/", 0)


## A land's road shrine or barn ("shrine", "barn"), by its zone's type.
static func of_land(what: String, zone_type: String) -> String:
	return "%s%s/%s.glb" % [DIR, what, LAND_OF.get(zone_type, "grass")]


static func size_of(path: String) -> float:
	return float(HOUSES[key_of(path)][0])


static func front_of(path: String) -> float:
	return float(HOUSES[key_of(path)][1])


static func place(parent: Node, terrain: Terrain, path: String, pos: Vector3, yaw: float, grime: float) -> Node3D:
	var n: Node3D = load(path).instantiate()
	parent.add_child(n)
	var b := Basis(Vector3.UP, yaw)
	var g := -INF
	var r := size_of(path) * 0.42
	var key := key_of(path)
	if key.begins_with("barn/"):
		# By the ground before its gate and its shed (farms lie on slopes: over the highest of it the
		# barrels and the hay about it hung in the air; uphill its walls go into the ground a little).
		for q: Vector3 in [Vector3(-3, 0, 5), Vector3(0, 0, 5), Vector3(3, 0, 5), Vector3(5, 0, 1)]:
			var w := pos + b * q
			g = maxf(g, terrain.height_at(w.x, w.z))
	else:
		for x: float in [-1.0, 0.0, 1.0]:
			for z: float in [-0.7, 0.0, 0.7]:
				var q := pos + b * Vector3(x * r, 0, z * r)
				g = maxf(g, terrain.height_at(q.x, q.z))
	n.position = Vector3(pos.x, g + (0.0 if ON_GROUND.any(func(k): return key.begins_with(k)) else RISE), pos.z)
	n.rotation.y = yaw
	# Its coat as it comes (the same each time).
	var land := land_of(key)
	var coat := 0 if key in ONE_COAT else absi(hash([int(pos.x), int(pos.z), key.get_file()])) % (COATS[land] as Array).size()
	dress(n, land, coat, grime)
	return n


## A model's materials, from their names.
static func dress(n: Node3D, land: String, coat: int, grime: float) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m:
				mi.set_surface_override_material(i, _material(land, m.resource_name, coat, grime))


static func _material(land: String, key: String, coat: int, grime: float) -> Material:
	coat %= (COATS[land] as Array).size()             # (walls of stone draw from four: Castle, TownWorks)
	var id := "%s/%s%s%s" % [land, key, str(coat) if key in ["wall", "paint"] else "", "" if grime > 0.0 else " clean"]
	_lock.lock()
	if not _mats.has(id):
		_mats[id] = _make(land, key, coat, grime)
	var m: Material = _mats[id]
	_lock.unlock()
	return m


static func _make(land: String, key: String, coat: int, grime: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = key
	m.vertex_color_use_as_albedo = true            # (each tile's shade and the baked shadows)
	m.roughness = 0.95
	m.metallic_specular = 0.25
	var own: Dictionary = LANDS[land]
	var tex := String(MATS[key][0])
	m.albedo_color = own.get(key, MATS[key][1])
	if key == "wall":
		m.albedo_color = COATS[land][coat][0]
	elif key == "paint":
		m.albedo_color = COATS[land][coat][1]
	if tex != "":
		m.albedo_texture = load((DIR if tex.begins_with("tex/") else "res://assets/") + tex + ".png")
	match key:
		"dome", "slate":
			m.roughness = 0.6
		"iron":
			m.roughness = 0.6
		"brass":
			m.roughness = 0.38
			m.metallic = 0.75
		"icewall":
			m.roughness = 0.3
			m.metallic_specular = 0.6
		"bronze":
			m.roughness = 0.45
			m.metallic_specular = 0.6
		"snow":
			m.roughness = 0.8
		"ice":
			m.roughness = 0.15
			m.metallic_specular = 0.6
		"fungus":
			m.roughness = 0.55
		"glass":
			m.roughness = 0.2
			m.metallic_specular = 0.6
			m.emission_enabled = true                 # (someone's home)
			m.emission = own.get("lamp", Color(1.0, 0.6, 0.25))
			m.emission_energy_multiplier = float(own.get("panes", 0.012))
		"glow":
			m.emission_enabled = true
			m.emission = own.get("lamp", Color(1.0, 0.62, 0.25))
			m.emission_energy_multiplier = 0.9
		"witch", "witchpane":
			m.emission_enabled = true
			m.emission = MATS.witch[1]
			m.emission_energy_multiplier = 1.1 if key == "witch" else 0.13
	if key in ["leaf", "flower", "cloth", "canvas", "grass", "straw"]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.backlight_enabled = true
		m.backlight = m.albedo_color * 0.35
	if grime > 0.0 and key in ["wall", "white", "stone", "rubble", "field", "ashlar", "mud"]:
		var w := ShaderMaterial.new()
		w.shader = load("res://shaders/grime.gdshader")
		w.set_shader_parameter("strength", grime)
		m.next_pass = w
	return m
