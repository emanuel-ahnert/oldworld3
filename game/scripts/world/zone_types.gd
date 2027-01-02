class_name ZoneTypes
extends RefCounted
## Zone types (design/world.md, section 2): ground textures, trees, enemies, buildings, music,
## names and light per type. Grassland in the middle, the North beyond it.

const TYPES := {
	"grassland": {
		"clouds": 0.5,
		"name": "Grassland",
		"ground": {"grass": "res://assets/terrain/grass.png", "dirt": "res://assets/terrain/road_dirt.png", "rock": "res://assets/terrain/cliff.png", "rock_top": "res://assets/terrain/cliff_top.png"},
		"ground_tint": Color(1, 1, 1), "snow": 0.0, "snow_line": 82.0,
		"trees": {"beech": 0.35, "linden": 0.3, "birch": 0.25, "oak": 0.1},
		"birds": 22,           # in the trees round the hero (world/birds.gd)
		"bushes": true,
		"farms": 2, "enemies": {"wolf": 12, "boar": 10, "spider": 6, "bear": 5, "goblin": 6, "bandit": 6},
		"dungeons": ["goblin_lair"],     # design/dungeons.md
		"rare": {"gryphon": 0.45, "dragon": 0.12},     # Spawner._spawn_rare: the chance of one per zone
		"inn": "res://assets/buildings/grass/tavern.glb", "houses": ["res://assets/buildings/grass/cottage.glb", "res://assets/buildings/grass/fieldhouse.glb", "res://assets/buildings/grass/townhouse.glb", "res://assets/buildings/grass/stonefarm.glb"], "town_houses": 6,     # (real size: TownHouse; the smithy takes the place of one)
		"village": {"inn": "res://assets/buildings/grass/alehouse.glb", "houses": ["res://assets/buildings/grass/logcot.glb", "res://assets/buildings/grass/plankhut.glb", "res://assets/buildings/grass/wattlehut.glb", "res://assets/buildings/grass/turfhut.glb", "res://assets/buildings/grass/leanto.glb", "res://assets/buildings/grass/polehouse.glb"], "count": 8},
		"music": "grassland", "village_music": "village", "names": "grassland",
		"fog": Color(0.66, 0.77, 0.9), "sun": Color(1.0, 0.95, 0.85), "frozen_lakes": false,
		"rock_tint": Color(1.06, 0.94, 0.8), "rock_moss": Color(0.3, 0.42, 0.15, 0.6),
		"weather": "rain",     # world/weather.gd: showers now and then
	},
	"north": {
		"wind": 1.35,      # (how windy: world/wind.gd)
		"clouds": 0.55,
		"name": "North",
		"ground": {"grass": "res://assets/terrain/snow.png", "dirt": "res://assets/terrain/road_dirt.png", "rock": "res://assets/terrain/cliff.png", "rock_top": "res://assets/terrain/cliff_top.png",
			"shore_tint": Color(0.38, 0.34, 0.28), "shore_base": 0.45, "shore_detail": 0.5},     # darker grey-brown sand (the snow light paled it)
		"ground_tint": Color(1, 1, 1), "snow": 1.0, "snow_line": 40.0,
		"cold_sea": 1.0,         # its sea dark grey-green, no turquoise (Terrain._build_sea)
		"trees": {"pine1": 0.6, "pine2": 0.4},
		"birds": 20, "bird_mix": ["raven", "raven", "hooded crow", "hooded crow", "bullfinch"],
		"bushes": false,
		"farms": 1, "enemies": {"snow_wolf": 14, "frost_wisp": 8, "ice_troll": 6, "berserker": 6},
		"dungeons": ["frozen_halls"],   # design/dungeons.md
		"inn": "res://assets/buildings/north/meadhall.glb", "houses": ["res://assets/buildings/north/logcabin.glb", "res://assets/buildings/north/loft.glb", "res://assets/buildings/north/stonehut.glb", "res://assets/buildings/north/roundhut.glb", "res://assets/buildings/north/vikinghouse.glb"], "town_houses": 6,
		"village": {"inn": "res://assets/buildings/north/snowhall.glb", "houses": ["res://assets/buildings/north/snowcot.glb", "res://assets/buildings/north/snowhut.glb", "res://assets/buildings/north/roundhut.glb", "res://assets/buildings/north/stonehut.glb", "res://assets/buildings/north/snowcot.glb", "res://assets/buildings/north/logcabin.glb"], "count": 8},
		"music": "north", "village_music": "hall", "names": "north",
		"fog": Color(0.76, 0.84, 0.95), "sun": Color(0.94, 0.96, 1.0), "frozen_lakes": true,
		"rock_tint": Color(0.86, 0.93, 1.08),
		"road_tint": Color(0.46, 0.47, 0.5, 0.12),   # roads: dark grey gravel and trodden snow, not brown
		"weather": "snow",     # world/weather.gd: snowfall
	},
	"desert": {
		"wind": 1.15,      # (how windy: world/wind.gd)
		"clouds": 0.0,
		"name": "Desert",
		"ground": {"grass": "res://assets/terrain/sand_ancient.png", "dirt": "res://assets/terrain/sandpath.png", "rock": "res://assets/terrain/desertrock.png"},
		"ground_tint": Color(1, 1, 1), "snow": 1.0, "tree_density": 0.3,
		"road_stones": true,    # roads paved with stones (shaders/terrain)
		"oasis": true, "trees": {"palm": 0.45, "cactus": 0.35, "drybush": 0.2},
		"bushes": false,
		"enemies": {"sand_snake": 12, "scorpion": 12, "ember_spirit": 8, "nomad": 6},
		"dungeons": ["sunken_palace"],  # design/dungeons.md
		"inn": "res://assets/buildings/desert/caravanserai.glb", "houses": ["res://assets/buildings/desert/domehouse.glb", "res://assets/buildings/desert/bazaar.glb", "res://assets/buildings/desert/towerhouse.glb", "res://assets/buildings/desert/windhouse.glb", "res://assets/buildings/desert/rooftop.glb"], "town_houses": 6,
		"village": {"inn": "res://assets/buildings/desert/mudinn.glb", "houses": ["res://assets/buildings/desert/mudcube.glb", "res://assets/buildings/desert/clayhut.glb", "res://assets/buildings/desert/palmhut.glb", "res://assets/buildings/desert/goathair.glb", "res://assets/buildings/desert/mudcube.glb"], "count": 8},
		"music": "desert", "village_music": "oasis", "names": "desert",
		"fog": Color(0.92, 0.84, 0.7), "sun": Color(1.0, 0.92, 0.78), "frozen_lakes": false,
		"heat": 1.0, "weather": "sand",    # world/day_night.gd: the burning sun; world/weather.gd: sandstorms
		"sky": [Color(0.3, 0.52, 0.85), Color(0.9, 0.82, 0.68)],
	},
	"ancient": {
		"wind": 1.1,      # (how windy: world/wind.gd)
		"clouds": 0.0,
		"name": "Ancient Desert",
		"ground": {"grass": "res://assets/terrain/sand_ancient.png", "dirt": "res://assets/terrain/sandpath.png", "rock": "res://assets/terrain/desertrock.png"},
		"ground_tint": Color(1, 0.97, 0.9), "snow": 1.0, "tree_density": 0.15,
		"road_stones": true,    # roads paved with stones (shaders/terrain)
		"oasis": true, "palm": "broadpalm", "trees": {"broadpalm": 0.7, "drybush": 0.3},
		"bushes": false,
		"enemies": {"scarab": 10, "cobra": 10, "mummy": 10, "tomb_guardian": 5},
		"inn": "res://assets/buildings/ancient/pylon.glb", "houses": ["res://assets/buildings/ancient/mudhouse.glb", "res://assets/buildings/ancient/villa.glb", "res://assets/buildings/ancient/stonehouse.glb", "res://assets/buildings/ancient/granaries.glb", "res://assets/buildings/ancient/reedhut.glb"], "town_houses": 6,
		"landmarks": true,
		"dungeons": ["pyramid"],        # design/dungeons.md: inside the great pyramid of the first group
		"village": {"inn": "res://assets/buildings/ancient/diginn.glb", "houses": ["res://assets/buildings/ancient/brickcot.glb", "res://assets/buildings/ancient/matroof.glb", "res://assets/buildings/ancient/digtent.glb", "res://assets/buildings/ancient/reedhut.glb"], "count": 8},
		"music": "ancient", "village_music": "oasis", "names": "ancient",
		"fog": Color(0.95, 0.86, 0.68), "sun": Color(1.0, 0.9, 0.72), "frozen_lakes": false,
		"heat": 1.0, "weather": "sand",
		"sky": [Color(0.28, 0.5, 0.85), Color(0.95, 0.85, 0.65)],
	},
	"mediterranean": {
		"wind": 1.25,      # (how windy: world/wind.gd)
		"clouds": 0.34,
		"name": "Mediterranean",
		"ground": {"grass": "res://assets/terrain/med_grass.png", "dirt": "res://assets/terrain/med_path.png", "rock": "res://assets/terrain/cliff.png", "rock_top": "res://assets/terrain/cliff_top.png"},
		"ground_tint": Color(1, 1, 1), "snow": 0.5, "bare": 0.7, "tree_density": 0.6,
		"trees": {"olive": 0.55, "cypress": 0.45},
		"birds": 22, "bird_mix": ["collared dove", "collared dove", "magpie", "magpie", "hoopoe", "hoopoe", "golden oriole", "bee-eater"],
		"bushes": true, "bush_kind": "lavender",
		"farms": 2, "enemies": {"crab": 10, "wind_spirit": 8, "corsair": 6, "hoplite": 6},
		"champions": ["cyclops", "minotaur", "corsair", "hoplite"],     # (Spawner.champion_kind: the zone's three each of another kind; without: the land's first elite)
		"dungeons": ["labyrinth"],      # design/dungeons.md: under a ruined palace
		"inn": "res://assets/buildings/med/taverna.glb",
		"houses": ["res://assets/buildings/med/cyclades.glb", "res://assets/buildings/med/townhouse.glb", "res://assets/buildings/med/stonehouse.glb", "res://assets/buildings/med/chapel.glb", "res://assets/buildings/med/towerhouse.glb"],     # (real size: TownHouse)
		"town_houses": 6,     # (the smithy takes the place of one)
		"grime": 0.4,         # (their stone and plaster have their own wear: a little dirt over it)
		"village": {"inn": "res://assets/buildings/med/fishinn.glb", "houses": ["res://assets/buildings/med/drystone.glb", "res://assets/buildings/med/boathouse.glb", "res://assets/buildings/med/shepherd.glb", "res://assets/buildings/med/limecot.glb"], "count": 8},
		"music": "mediterranean", "village_music": "harbor", "names": "mediterranean",
		"fog": Color(0.72, 0.82, 0.94), "sun": Color(1.0, 0.95, 0.84), "frozen_lakes": false,
		"rock_tint": Color(1.12, 1.0, 0.8), "rock_moss": Color(0.42, 0.44, 0.2, 0.35),
	},
	# The sea (design/world.md, 2.1): a zone of open water, nothing in it; the hero never enters
	# one (the coast's deep-water wall, Terrain._build_sea_wall). Its neighbours have a matching
	# coast on that side, instead of the mountains and the pass of a land border.
	"ocean": {
		"clouds": 0.4,
		"name": "Sea",
		"ground": {"grass": "res://assets/terrain/sand.png", "dirt": "res://assets/terrain/sand.png", "rock": "res://assets/terrain/cliff.png", "rock_top": "res://assets/terrain/cliff_top.png"},
		"ground_tint": Color(1, 1, 1), "snow": 0.0, "trees": {}, "bushes": false, "enemies": {},
		"music": "mediterranean", "village_music": "harbor", "names": "ocean",
		"fog": Color(0.7, 0.8, 0.92), "sun": Color(1.0, 0.96, 0.86), "frozen_lakes": false,
	},
	"unholy": {
		"murk": 1.0,      # its water (sea, lakes, rivers) near black, murky (shaders/water)
		"wind": 0.8,      # (how windy: world/wind.gd)
		"clouds": 0.75, "cloud_tint": Color(0.55, 0.55, 0.6),
		"name": "Unholy lands",
		"ground": {"grass": "res://assets/terrain/unholy_grass.png", "dirt": "res://assets/terrain/unholy_path.png", "rock": "res://assets/terrain/cliff.png", "rock_top": "res://assets/terrain/cliff_top.png",
			# Shores of dark wet earth, not sand (the pale beaches stood out in the gloom).
			"sand": "res://assets/terrain/dirt.png", "shore_tint": Color(0.4, 0.32, 0.27), "shore_base": 0.3, "shore_detail": 0.9},
		# A dark, dense, misty forest with a sickly green hue; eyes flare up in the bushes
		# (BushEyes). grass_tint: color the grass is pulled toward, alpha = how far.
		"ground_tint": Color(1, 1, 1), "grass_tint": Color(0.4, 0.45, 0.33, 0.35), "snow": 0.5, "bare": 0.9, "tree_density": 1.5, "forest_min": 0.52, "view_range": 105.0,
		"trees": {"deadtree": 0.4, "darkpine": 0.6}, "birds": 14, "bird_mix": ["raven"], "bird_trees": ["deadtree"],     # (seen against the sky; black in the black pines they weren't)
		"bushes": true, "bush_kind": "deadbush", "bush_density": 2.5, "eyes": true,
		"graveyards": 5,      # fenced graveyards with a crypt (Graveyard), not stones in the woods
		"farms": 1, "enemies": {"vampire": 10, "dire_wolf": 14, "bat_swarm": 10, "cultist": 3, "cultist_zealot": 2},     # (vampires first: placed before the wolves take the ground)
		"dungeons": ["mausoleum"],      # design/dungeons.md: under a big graveyard far out
		"inn": "res://assets/buildings/unholy/gothicinn.glb", "houses": ["res://assets/buildings/unholy/crooked.glb", "res://assets/buildings/unholy/chapel.glb", "res://assets/buildings/unholy/manor.glb", "res://assets/buildings/unholy/darkhouse.glb", "res://assets/buildings/unholy/gables.glb"], "town_houses": 6,
		# The crypt is a tomb, not a home: out in the wild (Ruins).
		"ruins": ["res://assets/buildings/grave/crypt.glb"], "ruin_count": 3,
		"village": {"inn": "res://assets/buildings/unholy/darkinn.glb", "houses": ["res://assets/buildings/unholy/wedgehut.glb", "res://assets/buildings/unholy/blackcot.glb", "res://assets/buildings/unholy/boghut.glb", "res://assets/buildings/unholy/wryhut.glb"], "count": 8},
		"music": "unholy", "village_music": "chapel", "names": "unholy",
		"fog": Color(0.34, 0.37, 0.33), "fog_density": 0.011, "fog_end": 170.0, "sun": Color(0.8, 0.88, 0.66), "sun_energy": 0.68, "frozen_lakes": false,
		"sky": [Color(0.16, 0.12, 0.2), Color(0.36, 0.42, 0.3)],
		"rock_tint": Color(0.86, 0.78, 0.95), "rock_moss": Color(0.3, 0.38, 0.16, 0.45),
		"night_fog": Color(0.1, 0.15, 0.11), "night_sky": [Color(0.02, 0.05, 0.03), Color(0.07, 0.12, 0.08)],
		"weather": "rain", "thunder": true,    # world/weather.gd: thunderstorms
	},
	# The Undead lands: the other face of the east (land_type_at: half its zones), the
	# necromancers' country. A plague on everything: yellow-green sickly grass, ashen mud paths,
	# rotting grey-green trees and fungus, bone piles; a pale yellow-green haze. The walking dead
	# (zombies, ghouls, skeletons), the necromancers raising them, death knights, abominations.
	"undead": {
		"murk": 1.0,      # its water (sea, lakes, rivers) near black, murky (shaders/water)
		"wind": 0.65,      # (how windy: world/wind.gd)
		"clouds": 0.8, "cloud_tint": Color(0.6, 0.62, 0.5),
		"name": "Undead lands",
		"ground": {"grass": "res://assets/terrain/undead_grass.png", "dirt": "res://assets/terrain/undead_path.png", "rock": "res://assets/terrain/cliff.png", "rock_top": "res://assets/terrain/cliff_top.png",
			"sand": "res://assets/terrain/undead_path.png", "shore_tint": Color(0.42, 0.4, 0.33), "shore_base": 0.3, "shore_detail": 0.9},
		"ground_tint": Color(1, 1, 1), "grass_tint": Color(0.46, 0.39, 0.26, 0.3), "snow": 0.5, "bare": 0.9, "tree_density": 1.1, "forest_min": 0.55, "view_range": 110.0,
		# Bare dead trees and tree-sized rotten mushrooms, crows in them; half-eaten bodies in the grass.
		"trees": {"shroomtree": 0.2, "shroomtall": 0.2, "rottree": 0.25, "baretree": 0.35}, "crows": 0.15, "birds": 9, "bird_mix": ["vulture"],
		"bushes": true, "bush_kind": {"fungus": 0.4, "sickbush": 0.3, "bonepile": 0.18, "cadaver": 0.12}, "bush_density": 1.6, "eyes": false,
		"graveyards": 6,
		"farms": 1, "enemies": {"necromancer": 8, "zombie": 12, "ghoul": 10, "skeleton": 12, "death_knight": 4, "abomination": 3},
		"dungeons": ["necropolis"],     # design/dungeons.md: the vampires' Mausoleum is the Unholy lands' alone
		"inn": "res://assets/buildings/undead/necrotower.glb", "houses": ["res://assets/buildings/undead/plaguehouse.glb", "res://assets/buildings/undead/apothecary.glb", "res://assets/buildings/undead/plaguechapel.glb", "res://assets/buildings/undead/homestead.glb", "res://assets/buildings/undead/rothouse.glb"], "town_houses": 6,
		# The bone hut and the ruined cottage looked deserted in a town: out in the wild (Ruins).
		"ruins": ["res://assets/buildings/undead/ruinhouse.glb", "res://assets/buildings/undead/bonehut.glb"], "ruin_count": 5,
		"village": {"inn": "res://assets/buildings/undead/lastinn.glb", "houses": ["res://assets/buildings/undead/blockhouse.glb", "res://assets/buildings/undead/patchcot.glb", "res://assets/buildings/undead/patchhut.glb", "res://assets/buildings/undead/mudcot.glb"], "count": 8},
		"music": "unholy", "village_music": "chapel", "names": "unholy", "grime": 0.9,
		"fog": Color(0.42, 0.44, 0.32), "fog_density": 0.012, "fog_end": 160.0, "sun": Color(0.86, 0.9, 0.6), "sun_energy": 0.62, "frozen_lakes": false,
		"sky": [Color(0.22, 0.24, 0.16), Color(0.46, 0.48, 0.32)],
		"rock_tint": Color(0.9, 0.9, 0.78), "rock_moss": Color(0.42, 0.44, 0.18, 0.5),
		"night_fog": Color(0.1, 0.12, 0.07), "night_sky": [Color(0.03, 0.04, 0.02), Color(0.09, 0.11, 0.06)],

		"weather": "rain", "thunder": true,
	},
}


## Type of the zone at grid cell (cx, cz): the start is Grassland; going north leads to the North
## (The larger offset decides the direction; the first ring stays Grassland with 30%
## chance); south leads to the Desert (Middle Eastern or Ancient), east to the Unholy or the Undead lands,
## west to the Mediterranean. Between them, on the diagonals, Grassland again.
static func type_at(cell: Vector2i, seed: int) -> String:
	if is_ocean(cell, seed):
		return "ocean"
	return land_type_at(cell, seed)


## The sea's zones. The grid in blocks of 3 x 3: every third column and row of zones is always
## land, and in a block's other 2 x 2 zones there is at most one sea, of one zone or two side by
## side. So seas never run into each other (no more than two sea zones together), every land zone
## keeps two land neighbours on the always-land lines, and all the land stays one connected
## world. None round the start (the first ring). More of them off the Mediterranean.
const OCEAN_CHANCE := {"mediterranean": 0.6, "grassland": 0.3, "north": 0.3, "desert": 0.2, "ancient": 0.2, "unholy": 0.2, "undead": 0.2}


static func is_ocean(cell: Vector2i, seed: int) -> bool:
	if maxi(absi(cell.x), absi(cell.y)) < 2:
		return false
	var b := Vector2i(floori(cell.x / 3.0), floori(cell.y / 3.0))
	var l := cell - b * 3
	if l.x == 2 or l.y == 2:
		return false
	var land := land_type_at(b * 3, seed)
	var r := float(absi(hash([seed, b.x, b.y, "sea"])) % 10000) / 10000.0
	if r >= float(OCEAN_CHANCE.get(land, 0.25)):
		return false
	var shape := absi(hash([seed, b.x, b.y, "sea shape"]))
	var a := shape % 2
	var c := (shape / 2) % 2
	match (shape / 4) % 3:
		0:
			return l == Vector2i(a, c)                     # one zone
		1:
			return l.y == c                                # two, side by side (east-west)
	return l.x == a                                        # two, one above the other


## A harbour town: a land zone with the sea on one side (one only), the shore close by the plaza,
## a road down to it and a pier with boats (Terrain._plan_harbor, Waterfront). Every such zone of
## the Mediterranean, three in ten of the others.
static func harbor_town(cell: Vector2i, seed: int) -> bool:
	if is_ocean(cell, seed):
		return false
	var n := 0
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if is_ocean(cell + d, seed):
			n += 1
	if n != 1:
		return false
	return land_type_at(cell, seed) == "mediterranean" or absi(hash([seed, cell.x, cell.y, "harbor"])) % 100 < 30


## The land a zone has (its type without the sea): what an ocean zone's coasts are of.
static func land_type_at(cell: Vector2i, seed: int) -> String:
	if cell == Vector2i.ZERO:
		return "grassland"
	var vertical := absi(cell.y) >= absi(cell.x)
	var ring := maxi(absi(cell.x), absi(cell.y))
	var r := float(absi(hash([seed, cell.x, cell.y, 77])) % 1000) / 1000.0
	var stay := 0.3 if ring == 1 else (0.15 if ring == 2 else 0.05)
	if r < stay:
		return "grassland"
	# The diagonals between the four lands are grassland: a step east/west or north/south changes
	# |x| - |y| by one, so every way from one land into the next crosses it (without it the
	# Mediterranean ran straight into the North, 8 zones of it on the way up from the west).
	if absi(cell.x) == absi(cell.y):
		return "grassland"
	if vertical:
		if cell.y < 0:
			return "north"
		# A desert zone is the Middle Eastern or the Ancient (Egyptian) Desert; smooth noise over
		# the grid makes neighbors usually share the theme.
		var n := FastNoiseLite.new()
		n.seed = seed + 404
		n.frequency = 0.35
		return "ancient" if n.get_noise_2d(cell.x, cell.y) > 0.0 else "desert"
	if cell.x < 0:
		return "mediterranean"
	# The east: the Unholy lands or the Undead lands, half and half; smooth noise over the grid
	# (as the desert's) keeps neighbours mostly of one kind.
	var u := FastNoiseLite.new()
	u.seed = seed + 505
	u.frequency = 0.35
	return "undead" if u.get_noise_2d(cell.x, cell.y) > 0.0 else "unholy"


## The zone the hero started in (difficulty 1); difficulty rises by one per step away from it
## (The chosen start zone is difficulty 1).
static var home := Vector2i.ZERO

const START_TYPES := ["grassland", "north", "desert", "ancient", "mediterranean", "unholy", "undead"]


## Each land's beasts for a hero's very first fights, alone round the first town (Spawner._beginners);
## the first story there asks for the same (Stories: its first "kill").
const EASY := {"grassland": "boar", "north": "snow_wolf", "desert": "scorpion", "ancient": "scarab", "mediterranean": "crab", "unholy": "dire_wolf", "undead": "zombie"}


## A zone of difficulty d is LEVELS levels wide: low(d) .. top(d), 1-10 for the first. Which of them
## a place has, Zone.level_at says.
const LEVELS := 10


## What a zone's villages are built of: {inn, houses, count}: simple wooden houses of the land's own
## ("village"); a land that has none yet builds them like its towns.
static func village(info: Dictionary) -> Dictionary:
	return info.get("village", {"inn": info.inn, "houses": info.houses, "count": int(info.get("town_houses", 5))})


static func low(d: int) -> int:
	return LEVELS * (d - 1) + 1


static func top(d: int) -> int:
	return LEVELS * d


## The difficulty of a zone for a hero of this level.
static func difficulty_for(level: int) -> int:
	return maxi(1, ceili(float(level) / LEVELS))


## A zone the hero has outgrown: OUTGROWN levels or more above its normal monsters' range
## (low(d) .. top(d)). There XP comes at OUTGROWN_XP.
const OUTGROWN := 8
const OUTGROWN_XP := 0.01


static func outgrown(zone_difficulty: int, hero_level: int) -> bool:
	return hero_level >= top(zone_difficulty) + OUTGROWN


## 1 + the steps from the start zone, the way the hero travels: across borders, east/west and
## north/south only (no diagonal), so every zone further out is harder (a ring's corners too).
static func difficulty(cell: Vector2i) -> int:
	return 1 + absi(cell.x - home.x) + absi(cell.y - home.y)


## The zone of this type closest to the world's center (by ring, then from the north
## clockwise), where a new game of that start type begins.
static func nearest(type: String, seed: int) -> Vector2i:
	for r in 13:
		for cell in _ring(r):
			if type_at(cell, seed) == type:
				return cell
	return Vector2i.ZERO


static func _ring(r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if r == 0:
		out.append(Vector2i.ZERO)
		return out
	for x in range(-r, r + 1):
		out.append(Vector2i(x, -r))
	for y in range(-r + 1, r + 1):
		out.append(Vector2i(r, y))
	for x in range(r - 1, -r - 1, -1):
		out.append(Vector2i(x, r))
	for y in range(r - 1, -r, -1):
		out.append(Vector2i(-r, y))
	return out
