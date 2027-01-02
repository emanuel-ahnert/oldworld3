class_name Dungeon
extends Node3D
## A dungeon's inside (design/dungeons.md): built when the hero walks into its entrance
## (DungeonEntrance), far below it, and freed when he walks out again. While he is inside, the
## open world is paused and hidden (World.dungeon is set: see World.height_at, ZoneManager).
##
## The Goblin Lair: an entry tunnel from the daylight to a cave with a campfire, from where 2-4
## tunnels wind to boss chambers, each with its boss and a chest locked until he dies; about
## 100 m in all. Earth and rock, lit by torches; goblins in groups of 1-2 (rarely 3), all of
## champion strength, two levels above the zone.

const DEPTH := -800.0          ## m below the entrance
const CELL := 0.6              ## m: the grid the distance field is sampled on
const WALL_H := 3.6            ## m: where the walls end and the vault begins
const LEAN := 0.9              ## m the walls lean in at the top
const ROWS := 8                ## wall rows from the floor to the top
const TUNNEL_R := 2.4          ## m: half a tunnel's width
const ENTRY_R := 2.2           ## m: half the mouth's width (the daylight and the gate fit it)
const ENTRY_WIDE_R := 3.6      ## half the entry tunnel's width past the mouth: room to back off and kite
const HUB_R := 7.0
const BOSS_R := 6.2
const ENTRY := 18.0            ## m from the daylight to the cave (was 14: more safe room)
const SPAWN := Vector3(0, 0.1, -2.5)
const EXIT_Z := 1.3            ## local z past which (toward the daylight) the hero leaves
const DOOR_Z := 2.0            ## local z where the way in ends: a built dungeon's doorway (its front), a cave's daylight
const DOOR_DEPTH := 0.5        ## m: the doorway's wall, thick
## The doorway out of a built dungeon (_build_way_out): [shape, half its width, where its arch
## springs (a lintel's height)], the shape of the way in outside: "pointed" as the mausoleum's
## doors and the Necropolis's portal, "flat" as the pyramid's gateway and the Labyrinth's ruined
## doorway, "horseshoe" as the Sunken Palace's gatehouse. The caves have none: the tunnel just
## ends.
const DOORS := {
	"mausoleum": ["pointed", 1.25, 2.4],
	"necropolis": ["pointed", 1.5, 3.6],
	"pyramid": ["flat", 1.15, 3.0],
	"sunken_palace": ["horseshoe", 1.25, 2.3],
	"labyrinth": ["flat", 1.2, 2.8],
}

const KINDS := {
	"goblin_lair": {
		"name": "Goblin Lair", "type": "grassland",
		"mobs": {"goblin": 0.55, "goblin_brute": 0.25, "goblin_hexer": 0.2},
		"bosses": ["goblin_brute", "goblin"],
		"king": "goblin_king",
		"king_names": ["Grishnak", "Urzog", "Bolgrot", "Skragga", "Mogdul", "Ruknar", "Gorbash", "Snikrot"],
		"king_titles": ["the Goblin King", "King of the Warren", "the Crown-Thief", "the Fat King", "Lord of the Heap", "King under the Hill"],
		"boss_names": ["Grubnak", "Skarza", "Murkmaw", "Gnashtooth", "Snaggle", "Rikkit", "Bograt", "Vilegut", "Nargh", "Sputz"],
		"boss_titles": ["the Fat", "Bonechewer", "the Sly", "Skullsplitter", "the Rat King", "Mudfang", "One-Eye", "the Greedy"],
		"front": 8.0,            # m in front of the entrance where the hero comes out
	},
	# The Unholy lands' (design/dungeons.md): under the mausoleum of a big graveyard, a built
	# crypt: straight corridors of cut stone, flagstones, cold green flames; the walking dead,
	# vampires and in every tomb chamber a vampire lord.
	"mausoleum": {
		"name": "Mausoleum", "type": "unholy",
		"mobs": {"zombie": 0.4, "ghoul": 0.35, "vampire": 0.25},
		"bosses": ["vampire_lord"],
		"king": "vampire_king",
		"king_names": ["Valerian", "Dracomir", "Szandor", "Lucius", "Morgrave", "Vasilije", "Ottokar", "Severin"],
		"king_titles": ["the Vampire King", "King of the Night", "the Crimson Crown", "Lord of Blood", "the Eternal King", "King of the Grave"],
		"boss_names": ["Varek", "Morvane", "Vladislav", "Casimir", "Lucan", "Corvin", "Draven", "Malachai", "Lothar", "Ambrose"],
		"boss_titles": ["the Pale", "the Bloodless", "of the Night", "the Undying", "Nightborn", "the Hungering", "Crimsonhand", "the Elder"],
		"straight": true, "stone": true,
		"flame": [Color(0.75, 1.0, 0.55), Color(0.15, 0.6, 0.25)], "light": Color(0.74, 0.92, 0.76),
		"ambient": Color(0.42, 0.48, 0.58), "fog": Color(0.015, 0.025, 0.03),
		"front": Graveyard.DOOR_Z + 4.0,
	},
	# The Undead lands' (design/dungeons.md): under the Undead King's palace-tomb in a city of
	# the dead, his residence: wide galleries turning square corners and high rectangular halls
	# of black basalt (_necro_plan, NecroDecor), colonnades, his statues and banners, lit by
	# sickly yellow-green flames; skeletons and the walking dead; in every hall but the throne
	# hall at the end of the king's way, in turn, a necromancer at a ritual circle or a death
	# knight by his open tomb; the Undead King sits among his treasure, warded while they live.
	"necropolis": {
		"name": "Necropolis", "type": "undead",
		"mobs": {"skeleton": 0.4, "zombie": 0.3, "ghoul": 0.3},
		"bosses": ["necromancer", "death_knight"], "boss_cycle": true,      # (in turn: both in every Necropolis)
		"boss_titles_of": {"death_knight": ["the Oathbroken", "Blackshield", "the Fallen Champion", "Doomblade", "of the Last Watch",
			"the Rotting Knight", "Gravewarden", "the Faithless"]},
		"boss_names": ["Morthis", "Velgar", "Xaroth", "Sepulchrus", "Ombrecht", "Kadavar", "Nethrel", "Mordaunt", "Vosk", "Ilgrim"],
		"boss_titles": ["the Gravecaller", "Bonebinder", "of the Black Rites", "the Embalmer", "Deathspeaker", "the Pale Hand", "Corpsewright", "the Withered"],
		"king": "undead_king",
		"king_names": ["Aldric", "Ostrogar", "Haldane", "Vorthamund", "Ceolric", "Baldemar", "Theodemir", "Gundahar"],
		"king_titles": ["the Undying King", "King under the Earth", "the Crowned Dead", "Lord of the Necropolis", "the Hollow King", "King of Bones"],
		"straight": true, "stone": true, "halls": true,
		"flame": [Color(0.86, 1.0, 0.45), Color(0.4, 0.55, 0.1)], "light": Color(0.9, 0.92, 0.76),
		"ambient": Color(0.5, 0.5, 0.48), "ambient_energy": 0.22, "fog": Color(0.02, 0.022, 0.018),
		"front": Graveyard.NECRO_OUT_Z,       # (before the palace's steps: Graveyard._palace)
	},
	# The Ancient Desert's (design/dungeons.md): inside the great pyramid of the zone's first
	# pyramid group, a tomb of painted sandstone: straight corridors with flat ceilings, walls of
	# big blocks with a band of painted hieroglyphs, a blue ceiling with golden stars; mummies,
	# scarabs and tomb guardians, and in every burial chamber an Anubite Warden, a giant with a
	# jackal's head, by the sarcophagus he guards.
	"pyramid": {
		"name": "Pyramid Tomb", "type": "ancient",
		"mobs": {"mummy": 0.5, "scarab": 0.3, "tomb_guardian": 0.2},
		"bosses": ["anubite"],
		"king": "pharaoh",
		"king_names": ["Sethenre", "Nebkhepre", "Merankh", "Djoserka", "Khamunet", "Userkaf-Ra", "Ankhtawy", "Senebhotep"],
		"king_titles": ["the Undying Pharaoh", "Lord of the Two Lands", "Son of the Sun", "the Eternal Pharaoh", "Master of the Tomb", "the God-King"],
		"boss_names": ["Khenti-Ka", "Anupet", "Sab-Iunu", "Imakhu", "Neferka", "Semerket", "Djedhor", "Nebtawy", "Sekhem-Ib", "Akhet-Ka"],
		"boss_titles": ["the Weigher of Hearts", "Keeper of the Scales", "the Unsleeping", "Warden of the Dead", "the Jackal of Sand", "of the Threshold", "the Silent", "Opener of Ways"],
		"straight": true, "stone": true, "tomb": true,
		"light": Color(1.0, 0.76, 0.48),
		"ambient": Color(0.62, 0.5, 0.36), "fog": Color(0.05, 0.035, 0.02),
		"front": DungeonEntrance.PYRAMID_FRONT,
	},
	# The North's (design/dungeons.md): a cave in a glacier behind an ice-crusted rock mouth;
	# walls of blue ice with things frozen in them (a mammoth in the hall), ice crystals glowing,
	# icicles, slippery ice on the floor; yetis, ice trolls and frost wisps; in every chamber a
	# Frost Giant Jarl on his ice throne.
	"frozen_halls": {
		"name": "Frozen Halls", "type": "north",
		"mobs": {"yeti": 0.45, "ice_troll": 0.3, "frost_wisp": 0.25},
		"bosses": ["frost_jarl"],
		"king": "frost_king",
		"king_names": ["Ymgrir", "Thrymar", "Hrimthur", "Jokulvald", "Snaerik", "Kaldmund", "Isolf", "Vetrargrim"],
		"king_titles": ["the Frost Giant King", "King of Winter", "the Ice Crown", "Lord of the Glacier", "the Everwinter", "King of the Frozen Halls"],
		"boss_names": ["Hrimgar", "Skadvald", "Ulfrost", "Bergthor", "Isvald", "Kolbjorn", "Hraegar", "Frostulf", "Ymrik", "Svalgrim"],
		"boss_titles": ["the Rimebeard", "Ice-Jarl", "the Unthawed", "Glacierborn", "the Old Winter", "Frostfist", "of the Long Night", "the Cold Throne"],
		"ice": true,
		"flame": [Color(0.85, 0.95, 1.0), Color(0.3, 0.6, 1.0)], "light": Color(0.72, 0.86, 1.0),
		"ambient": Color(0.5, 0.62, 0.82), "fog": Color(0.03, 0.05, 0.08),
		"front": 8.0,
	},
	# The Desert's (design/dungeons.md): a djinn's palace buried under a dune, its dome and an
	# arch still showing; tiled halls half full of sand pouring in from cracks above, brass
	# lanterns, a dry fountain; ember spirits, scorpions and nomad treasure-hunters; in every
	# chamber an Efreet, weakened by each of the chamber's lamps lit.
	"sunken_palace": {
		"name": "Sunken Palace", "type": "desert",
		"mobs": {"ember_spirit": 0.35, "scorpion": 0.35, "nomad": 0.3},
		"bosses": ["efreet"],
		"king": "djinn_sultan",
		"king_names": ["Shahriyar", "Iblazar", "Marzuban", "Qasimun", "Barzakh", "Zul-Nar", "Hazrabad", "Sharazan"],
		"king_titles": ["the Djinn Sultan", "Sultan of Flame", "King of the Djinn", "Lord of the Sunken Throne", "the Brass Sultan", "Sultan of a Thousand Lamps"],
		"boss_names": ["Zarakhan", "Ifrazel", "Marid-Shah", "Azhdar", "Qaramun", "Sulphar", "Nar-Ishaq", "Barqan", "Ghulzar", "Sahrim"],
		"boss_titles": ["the Smokeless Flame", "Lord of the Lamp", "the Unbound", "of the Burning Wind", "the Wishgiver", "Ember-King", "the Thousand-Year", "of the Brass Prison"],
		"straight": true, "stone": true, "palace": true,
		"light": Color(1.0, 0.74, 0.46),
		"ambient": Color(0.6, 0.5, 0.4), "fog": Color(0.05, 0.04, 0.03),
		"front": DungeonEntrance.PALACE_FRONT,
	},
	# The Mediterranean's (design/dungeons.md): under a ruined palace on a hillside, a maze of
	# narrow plastered corridors painted with frescoes that flake off further in, light wells
	# open to the sky, the bones of the lost; bronze hoplites, living statues and corsairs who
	# came for the gold; at the maze's edges the chambers of the Minotaurs, among red columns.
	# The hero unwinds a red thread behind him: it shows the way back (MazeThread).
	"labyrinth": {
		"name": "Labyrinth", "type": "mediterranean",
		"mobs": {"hoplite": 0.4, "living_statue": 0.35, "corsair": 0.25},
		"bosses": ["minotaur"],
		"king": "minotaur_king",
		"king_names": ["Minokratos", "Taurion", "Bouthros", "Megatauros", "Kerastes", "Androtauros", "Polykeras", "Tauromachos"],
		"king_titles": ["the Bull King", "King of the Maze", "the First Horn", "Lord of the Labyrinth", "the Brazen Bull", "King of the Minotaurs"],
		"boss_names": ["Asterion", "Taurok", "Keraunos", "Bromax", "Gorgoros", "Mykalos", "Thraxos", "Boukeros", "Labrandos", "Krataios"],
		"boss_titles": ["the Horned King", "of the Endless Halls", "Bronze-Hoof", "the Man-Eater", "the Bull Below", "Wall-Breaker", "the Lost Prince", "Hunger of the Maze"],
		"straight": true, "stone": true, "maze": true,
		"light": Color(1.0, 0.75, 0.5),
		"ambient": Color(0.6, 0.52, 0.44), "fog": Color(0.04, 0.035, 0.03),
		"front": DungeonEntrance.MAZE_FRONT,
	},
}
## The Labyrinth's layout (_maze_plan): a grid of MAZE_W x MAZE_H cells MAZE_C m apart.
const MAZE_W := 7
const MAZE_H := 6
const MAZE_C := 6.5
const MAZE_R := 1.5            ## m: half a maze corridor's width
const MAZE_HALL_R := 8.5       ## the Minotaurs' chambers (room to charge)
const COURT_R := 3.3           ## the light wells
const MAZE_CEIL := 3.9         ## the corridors' flat ceiling (just under the walls' top)
const COURT_SKY := 13.0        ## m up to the light wells' opening
## The Necropolis's layout (_necro_plan): galleries and halls as rectangles (box prims).
const NECRO_R := 3.2                       ## m: half a gallery's width (the crypt's tunnels: 2.4)
const NECRO_HUB := Vector2(11.0, 10.0)     ## the great hall's half-size (across, along its way)
const NECRO_HALL := Vector2(8.0, 7.0)      ## a necromancer's hall's
const NECRO_THRONE := Vector2(9.0, 12.5)   ## the throne hall's
const NECRO_SIDE := Vector2(6.0, 5.5)      ## a side hall a gallery runs through
const NECRO_VAULT := Vector2(4.5, 4.0)     ## a dead-end burial vault
const NECRO_WALL_H := 12.0                 ## m: the walls' height (the crypt's: WALL_H; high and roomy)
const NECRO_GAP := 3.0                     ## m of rock at least between two pieces
const FRIEZE := "res://assets/props/tomb/frieze.png"     ## the tomb walls' painted band
const TILES := "res://assets/props/palace/tiles.png"     ## the palace walls' zellige
const FRESCO := ["res://assets/props/maze/fresco.png", "res://assets/props/maze/fresco2.png"]   ## the Labyrinth's
const MODIFIERS := ["Burning", "Swift", "Shielded", "Thorned", "Winged"]

static var _busy := false
static var _mats := {}

var kind := "goblin_lair"
var zone: Zone
var index := 0                 ## which of the zone's dungeons
var round := 0                 ## the lair quest's round (Quests.lairs): its layout, dead bosses, chests
var plan: Dictionary
var level := 1                 ## the monsters' lowest level
var enemies: Array[Enemy] = []
var bosses: Array = []         ## Enemy or null (killed this round), by boss index
var chests: Array[Chest] = []
var torches: Array[Node3D] = []
var decor: CryptDecor          ## the Mausoleum's (test: --crypt-view)
var tomb_decor: TombDecor      ## the pyramid tomb's (test: --crypt-view)
var hall_decor: CryptDecor     ## the Frozen Halls' (IceDecor) or the Sunken Palace's (PalaceDecor)
var thread: MazeThread         ## the Labyrinth's red thread
var seen := {}                 ## the Labyrinth: plan node index -> true where the hero has been (the map)
var _node_reach := PackedFloat32Array()
var _seen_at := 0.0
var outside := Vector3.ZERO    ## where the hero stands outside when he leaves (world)
var outside_yaw := 0.0
var _outdoor_enemies: Array[Enemy] = []
var _env: Environment
var _prims := PackedFloat32Array()    ## [ax, az, bx, bz, ra, rb] per tunnel segment / cave (a == b);
                                       ## rb < 0: a box, a to b down its middle, ra its half-width
var _noise: FastNoiseLite
var _bumps: FastNoiseLite
var _leaving := false
var _stone := false              ## a built crypt (cut stone, flagstones) instead of a dug cave
var _tomb := false               ## the pyramid's tomb: painted sandstone, flat ceilings (implies _stone)
var _ice := false                ## the Frozen Halls: a cave in a glacier
var _palace := false             ## the Sunken Palace: tiled halls (implies _stone)
var _maze := false               ## the Labyrinth: plastered, painted corridors (implies _stone)
var _buckets := {}               ## Vector2i (BUCKET m squares) -> PackedInt32Array: the prims near it
const BUCKET := 6.0
const BUCKET_REACH := 4.5        ## m: past this from every prim, sdf() is only "rock" (not exact)
var _halls := false              ## the Necropolis: rectangular halls and galleries (box prims), upright walls
var _wall_h := WALL_H            ## m: the walls' height (the vault or ceiling starts over it)
var _smooth_k := 1.6             ## m: how softly the field's pieces run into each other
var _style := ""                 ## the rock's material: "" (a dug cave), "crypt", "tomb", "ice", "palace", "maze"
var _lean := LEAN
var _wall_noise := 0.5
var _bump_amp := 0.55
var _exit_hint := 0.0
var door: Array = []             ## the kind's doorway out (DOORS), [] in a cave


## The zone's dungeons: for each kind its zone type has (info.dungeons), a spot 150-350 m from
## the settlement on open, flat ground, clear of roads, lakes, shrines, pyramids and graveyards.
## Zone-local; computed with the terrain (before the vegetation, which leaves a clearing).
## The pyramid tomb is in the great pyramid of the first pyramid group (`landmarks`), its way
## in facing the settlement like the pyramid (Settlement).
static func spots(terrain: Terrain, info: Dictionary, seed: int, avoid: Array[Vector3], landmarks: Array[Vector3] = [], story := false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 170
	for k: String in info.get("dungeons", []):
		if k == "pyramid":
			if not landmarks.is_empty():
				var c: Vector3 = landmarks[0]
				out.append({"kind": k, "pos": c, "yaw": terrain.to_hub(c.x, c.z)})
			continue
		# The Mausoleum's and the Necropolis's big graveyard (40 m) further out, on more open ground.
		var big := in_graveyard(k)
		for tries in 1500:
			var a := rng.randf() * TAU
			var d := (rng.randf_range(230.0, 380.0) if big or story else rng.randf_range(150.0, 350.0)) * Terrain.SIZE / 1024.0      # (spread with the zone: set for 1024 m)
			var x := terrain.hub().x + sin(a) * d
			var z := terrain.hub().y + cos(a) * d
			if maxf(absf(x), absf(z)) > Terrain.HALF - 70.0 or terrain.town_d(x, z) < (300.0 if story else 180.0):
				continue
			if terrain.road_distance(x, z) < (36.0 if big else 25.0) or terrain.lake_distance(x, z) < (34.0 if big else 20.0):
				continue
			if terrain.normal_at(x, z).y < 0.93 or not terrain.open_ground(x, z, 24.0 if big else 14.0):
				continue
			if avoid.any(func(q): return Vector2(q.x - x, q.z - z).length() < (85.0 if big else 70.0)):
				continue
			if Settlement.shrine_spots(terrain).any(func(s): return Vector2(s.x - x, s.z - z).length() < 40.0):
				continue
			if out.any(func(o): return Vector2(o.pos.x - x, o.pos.z - z).length() < 120.0):
				continue
			out.append({"kind": k, "pos": Vector3(x, terrain.height_at(x, z), z), "yaw": terrain.to_hub(x, z)})
			break
	return out


## (The zone's own seed: from the world's seed and its cell; the cell alone gave every world the
## same lairs.)
static func seed_of(z: Zone, i: int, p_round: int) -> int:
	return hash([z._seed, i, p_round, 911])


## The layout, from the seed: tunnels as polylines with a radius per point (the entry first),
## caves as circles (the hub first, then the boss chambers in tunnel order, then the side
## chambers). Bigger with the zone's difficulty (`diff`): longer ways, more of them, and more
## side chambers and dead-end grottos off them.
## Now and then (LIBRARY_CHANCE, its own roll: the rest of the layout as without it) one room
## more: a little library off a room, its bookshelf holding a book for a town's wizard
## (BookShelf; the plan's "library", also among its caves).
static func size_rank(zone_difficulty: int) -> int:
	return zone_difficulty * 2 - 1            # (by levels: a zone has ten, it had five when these were set)


static func plan_of(seed: int, p_kind := "goblin_lair", diff := 1) -> Dictionary:
	var p := _plan_of(seed, p_kind, diff)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "library"])
	if rng.randf() < LIBRARY_CHANCE or OS.get_cmdline_user_args().has("--library"):      # (test: always)
		if p.get("maze", false):
			_maze_library(p, rng)
		elif p.get("box", false):
			_necro_library(p, rng, size_of(diff))
		else:
			_cave_library(p, rng, size_of(diff), bool(KINDS.get(p_kind, {}).get("straight", false)))
	return p


static func _plan_of(seed: int, p_kind: String, diff: int) -> Dictionary:
	var straight := bool(KINDS.get(p_kind, {}).get("straight", false))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	if bool(KINDS.get(p_kind, {}).get("maze", false)):
		return _maze_plan(rng)
	if bool(KINDS.get(p_kind, {}).get("halls", false)):
		return _necro_plan(rng, size_of(diff), diff)
	var r := rng.randf()
	var n := 2 if r < 0.35 else (3 if r < 0.8 else 4)
	if diff >= 4 and n < 4 and rng.randf() < 0.5:
		n += 1                           # (a way more, further out)
	var size := size_of(diff)
	for attempt in 80:
		var p := _try_plan(rng, n if attempt < 60 else 2, false, straight, size, diff)
		if not p.is_empty():
			return p
	return _try_plan(rng, 2, true, straight, size, diff)


const LIBRARY_CHANCE := 0.3
const LIBRARY_R := 4.3            ## m: the library's radius (a cave's; the Necropolis: NECRO_VAULT)


## The library off a cave plan: a tunnel from one of its rooms (any way out that keeps clear of
## the rest) to a small round room at its end. Left out when none fits.
static func _cave_library(p: Dictionary, rng: RandomNumberGenerator, size: float, straight: bool) -> void:
	var dense: Array = (p.tunnels as Array).map(func(t): return _densify(t.pts))
	var caves: Array = p.caves
	for attempt in 200:
		var ci := rng.randi() % caves.size()
		var pc: Dictionary = caves[ci]
		var hd := rng.randf() * TAU
		var w := _walk(rng, (pc.c as Vector2) + _dir(hd) * (float(pc.r) - 1.0), hd, rng.randf_range(10.0, 15.0) * size, straight)
		var room: Vector2 = (w.pts as Array).back() + _dir(w.hd) * (LIBRARY_R - 1.0)
		var mine := _densify(w.pts)
		var others: Array = []
		for k in caves.size():
			if k != ci:
				others.append(caves[k])
		if not _clear_of(mine, dense, others):
			continue
		if mine.slice(4).any(func(m: Vector2) -> bool: return m.distance_to(pc.c) < float(pc.r) + TUNNEL_R):
			continue                     # (curling back into its room)
		if not _cave_clear(room, LIBRARY_R, dense, caves):
			continue
		p.tunnels.append({"pts": w.pts, "r": w.r})
		p.library = {"c": room, "r": LIBRARY_R, "dir": _dir(w.hd), "library": true}
		caves.append(p.library)
		return


## The Necropolis's: a gallery out of a hall's side to a small hall (a burial vault's size).
static func _necro_library(p: Dictionary, rng: RandomNumberGenerator, size: float) -> void:
	var taken: Array = []
	var tunnels: Array = p.tunnels
	for ti in tunnels.size():
		var t: Dictionary = tunnels[ti]
		for i in (t.pts as Array).size() - 1:
			taken.append([_leg_rect(t.pts[i], t.pts[i + 1], maxf(float(t.r[i]), float(t.r[i + 1]))), 100 + ti])
	var caves: Array = p.caves
	for ci in caves.size():
		var c: Dictionary = caves[ci]
		taken.append([_hall_rect(c.c, c.half, c.dir), ci])
	for attempt in 120:
		var ci := rng.randi() % caves.size()
		var c: Dictionary = caves[ci]
		var d: Vector2 = c.dir
		var sg := 1 if rng.randf() < 0.5 else -1
		var across := _turn(d, sg)
		var start: Vector2 = (c.c as Vector2) + across * (float(c.half.x) - 0.6) + d * rng.randf_range(-1.0, 1.0) * maxf(0.0, float(c.half.y) - 3.5)
		var legs: Array = [rng.randf_range(7.0, 11.0) * size]
		if rng.randf() < 0.5:
			legs.append(rng.randf_range(6.0, 10.0) * size)
		var w := _necro_way(start, across, legs, 1 if rng.randf() < 0.5 else -1, NECRO_VAULT, taken, ci, false)
		if w.is_empty():
			continue
		tunnels.append(w.tunnel)
		p.library = (w.hall as Dictionary).merged({"library": true})
		caves.append(p.library)
		return


## The Labyrinth's: a chamber off an edge cell (as the Minotaurs' are), clear of theirs and
## of the way in.
static func _maze_library(p: Dictionary, rng: RandomNumberGenerator) -> void:
	var nodes: Array = p.nodes
	var n := MAZE_W * MAZE_H
	var cand: Array = []
	for i in n:
		var x := i % MAZE_W
		var y := i / MAZE_W
		if y == MAZE_H - 1:
			cand.append([i, Vector2(0, -1)])
		if x == 0:
			cand.append([i, Vector2(-1, 0)])
		if x == MAZE_W - 1:
			cand.append([i, Vector2(1, 0)])
		if y == 0 and absi(x - int(p.start)) >= 2:
			cand.append([i, Vector2(0, 1)])
	for k in range(cand.size() - 1, 0, -1):          # (shuffled by the seed)
		var j := rng.randi() % (k + 1)
		var tmp = cand[k]
		cand[k] = cand[j]
		cand[j] = tmp
	var off := MAZE_C * 0.5 + 2.5 + LIBRARY_R
	for pick in cand:
		var i: int = pick[0]
		var out: Vector2 = pick[1]
		var c: Vector2 = nodes[i] + out * off
		if (p.caves as Array).any(func(o): return c.distance_to(o.c) < LIBRARY_R + float(o.r) + 5.0):
			continue
		if absf(c.x) < LIBRARY_R + 4.0 and c.y > (p.caves[0].c as Vector2).y:
			continue                     # (by the way in)
		var node := nodes.size()
		nodes.append(c)
		p.tunnels.append({"pts": [nodes[i], c], "r": [MAZE_R, MAZE_R], "nodes": [i, node]})
		p.library = {"c": c, "r": LIBRARY_R, "dir": out, "node": node, "cell": i, "library": true}
		p.caves.append(p.library)
		return


## How much longer a dungeon's ways are at difficulty `diff` (1 at the first zone, at most 2).
static func size_of(diff: int) -> float:
	return minf(1.0 + 0.2 * (diff - 1), 2.0)


static func _dir(h: float) -> Vector2:
	return Vector2(sin(h), -cos(h))        # h = 0: -Z (into the lair)


## Whether a new stretch (`mine`, 1 m apart) or cave keeps clear of everything laid out.
static func _clear_of(mine: Array, dense: Array, caves: Array, skip_first := 3) -> bool:
	for other in dense:
		for q: Vector2 in other:
			for m: Vector2 in mine.slice(skip_first):
				if m.distance_to(q) < 2.0 * TUNNEL_R + 2.5:
					return false
	for c in caves:
		for m: Vector2 in mine.slice(skip_first):
			if m.distance_to(c.c) < float(c.r) + TUNNEL_R + 2.5:
				return false
	return true


static func _cave_clear(c: Vector2, cr: float, dense: Array, caves: Array, skip: Array = []) -> bool:
	for k in dense.size():
		if k in skip:
			continue
		for q: Vector2 in dense[k]:
			if c.distance_to(q) < cr + TUNNEL_R + 2.5:
				return false
	for o in caves:
		if c.distance_to(o.c) < cr + float(o.r) + 3.0:
			return false
	return true


## A winding stretch from `from` heading `base`, `length` m.
static func _walk(rng: RandomNumberGenerator, from: Vector2, base: float, length: float, straight: bool) -> Dictionary:
	var pts: Array[Vector2] = [from]
	var rads: Array = [TUNNEL_R]
	var hd := base
	var walked := 0.0
	while walked < length - 0.1:
		var step := minf(rng.randf_range(4.5, 6.5), length - walked)
		var bend := 0.12 if straight else 0.45
		hd = lerp_angle(hd + rng.randf_range(-bend, bend), base, 0.3)
		pts.append(pts.back() + _dir(hd) * step)
		rads.append(TUNNEL_R * (0.95 if straight else rng.randf_range(0.95, 1.2)))     # (from 0.85: big monsters stuck in the narrows)
		walked += step
	return {"pts": pts, "r": rads, "hd": hd}


## straight: a built crypt's corridors (the Mausoleum): little turning, one width.
## Each way from the hub: a tunnel to its boss chamber; a long one passes through a side chamber
## on its way, and from a side chamber a short tunnel may branch off to a dead-end grotto.
static func _try_plan(rng: RandomNumberGenerator, n: int, force := false, straight := false, size := 1.0, diff := 1) -> Dictionary:
	var entry: Array[Vector2] = [Vector2(0, 2.0)]
	var h := 0.0
	var done := 0.0
	while done < ENTRY - 0.1:
		var step := minf(4.5, ENTRY - done)
		h = clampf(h + rng.randf_range(-0.2, 0.2), -0.35, 0.35)
		entry.append(entry.back() + _dir(h) * step)
		done += step
	var hub: Vector2 = entry.back() + _dir(h) * (HUB_R * 0.75)
	# Narrow at the mouth, widening over the first stretch: no monsters are placed in the entry,
	# a wide one gives the hero room to pull them back and kite.
	var er: Array = []
	for i in entry.size():
		er.append(ENTRY_R if i == 0 else ENTRY_WIDE_R)
	var tunnels: Array = [{"pts": entry, "r": er}]
	var caves: Array = [{"c": hub, "r": HUB_R}]
	var bosses: Array = []
	var sides: Array = []
	var branches: Array = []
	var budget := (rng.randf_range(95.0, 108.0) - 14.0 - 2.0 * HUB_R) * size * (0.55 + 0.15 * n)     # (the side tunnels as long as before the entry grew from 14 m)
	var half_fan: float = [0.0, 0.0, 50.0, 80.0, 105.0][n]
	var dense: Array = []          # every tunnel's points 1 m apart (for the overlap test)
	dense.append(_densify(entry))
	var side_chance := clampf(0.25 + 0.15 * diff, 0.0, 0.9)
	for i in n:
		var base := h + deg_to_rad(lerpf(-half_fan, half_fan, float(i) / maxf(1.0, n - 1.0))) + rng.randf_range(-0.15, 0.15)
		var length := maxf(10.0, budget / n * rng.randf_range(0.85, 1.15) - BOSS_R)
		var w := _walk(rng, hub + _dir(base) * (HUB_R - 1.2), base, length, straight)
		var pts: Array = w.pts
		var hd: float = w.hd
		var boss: Vector2 = pts.back() + _dir(hd) * (BOSS_R - 1.2)
		var mine := _densify(pts)
		if not force:
			if not _clear_of(mine, dense, caves.slice(1) + bosses):
				return {}
			if not _cave_clear(boss, BOSS_R, dense, caves + bosses):
				return {}
			for m: Vector2 in mine.slice(4):
				if m.distance_to(hub) < HUB_R + TUNNEL_R:
					return {}      # (curling back into the hub)
		dense.append(mine)
		tunnels.append({"pts": pts, "r": w.r})
		bosses.append({"c": boss, "r": BOSS_R, "dir": _dir(hd)})
		# A side chamber on a long way, about halfway along (the tunnel runs through it).
		if length > 20.0 and rng.randf() < side_chance:
			var k := clampi(int(pts.size() * rng.randf_range(0.4, 0.6)), 1, pts.size() - 2)
			var sc: Vector2 = pts[k]
			var sr := rng.randf_range(4.2, 5.4)
			if _cave_clear(sc, sr, dense, caves + bosses + sides, [dense.size() - 1]):
				var into: Vector2 = (pts[k + 1] - pts[k - 1]).normalized()
				sides.append({"c": sc, "r": sr, "side": true, "dir": into})
				# A short branch from it, off to one side, to a dead-end grotto.
				if rng.randf() < side_chance:
					var turn := (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(1.1, 1.6)
					var bh := atan2(into.x, -into.y) + turn
					var bw := _walk(rng, sc + _dir(bh) * (sr - 1.0), bh, rng.randf_range(8.0, 14.0) * size, straight)
					var bend: Vector2 = (bw.pts as Array).back() + _dir(bw.hd) * 3.0
					var bmine := _densify(bw.pts)
					var gr := rng.randf_range(3.6, 4.4)
					# (Its own way counts away from the chamber: it mustn't curl back into it.)
					var own: Array = mine.filter(func(q: Vector2) -> bool: return q.distance_to(sc) > sr + 6.0)
					if _clear_of(bmine, dense.slice(0, dense.size() - 1) + [own], caves + bosses + sides.slice(0, sides.size() - 1), 2) \
							and _cave_clear(bend, gr, dense, caves + bosses + sides):
						dense.append(bmine)
						branches.append({"pts": bw.pts, "r": bw.r})
						sides.append({"c": bend, "r": gr, "side": true, "grotto": true, "dir": _dir(bw.hd)})
	_part_sides(tunnels, branches, bosses, sides)
	return {"tunnels": tunnels + branches, "caves": caves + bosses + sides, "bosses": bosses, "sides": sides}


## A later way or its boss chamber was only kept clear of the ways before it, not of their side
## chambers: now and then (1-2% of the bigger lairs) it brushed one, no rock was left between them
## and the wall had a hole one could see but not walk through. So, with everything laid out: a
## grotto too near something draws back along its own branch until SIDE_ROCK m of rock are left (or
## goes, branch and all, where that never comes); a chamber on a way gets smaller. Only what is in
## conflict changes: every other lair stays as it was.
const SIDE_ROCK := 2.5

static func _part_sides(tunnels: Array, branches: Array, bosses: Array, sides: Array) -> void:
	for s: Dictionary in sides.duplicate():
		var own: Dictionary = {}               # its branch (a grotto's), or the way running through it
		var least := INF
		for t: Dictionary in (branches if s.has("grotto") else tunnels):
			var d := INF
			for q: Vector2 in ([t.pts.back()] if s.has("grotto") else t.pts):
				d = minf(d, q.distance_to(s.c))
			if d < least:
				least = d
				own = t
		var others: Array = []                 # [points 1 m apart, their radius]
		for t: Dictionary in tunnels + branches:
			if is_same(t, own) or (not s.has("grotto") and (t.pts[0] as Vector2).distance_to(s.c) < float(s.r) + 0.5):
				continue                       # (a chamber: its own branch leaves from it)
			others.append([_densify(t.pts), TUNNEL_R])
		for b: Dictionary in bosses:
			others.append([[b.c], float(b.r)])
		var room := func(c: Vector2) -> float:
			var m := INF
			for o: Array in others:
				for q: Vector2 in o[0]:
					m = minf(m, c.distance_to(q) - float(o[1]))
			return m
		if room.call(s.c) >= float(s.r) + SIDE_ROCK - 0.1:
			continue
		if not s.has("grotto"):
			s.r = clampf(room.call(s.c) - SIDE_ROCK, TUNNEL_R + 0.6, float(s.r))
			continue
		var way: Array = _densify(own.pts)
		var ahead: Vector2 = s.c - (own.pts as Array).back()
		var found := false
		while way.size() > 4 and not found:
			way.pop_back()
			found = room.call((way.back() as Vector2) + ahead) >= float(s.r) + SIDE_ROCK
		if not found:
			sides.erase(s)
			for k in branches.size():
				if is_same(branches[k], own):
					branches.remove_at(k)
					break
			continue
		# The branch cut off there: its bends before that point, then the point itself.
		var end: Vector2 = way.back()
		var pts: Array[Vector2] = [own.pts[0]]
		var rads: Array = [own.r[0]]
		var walked := 0.0
		var full := 0.0
		for k in range(1, way.size()):
			full += (way[k] as Vector2).distance_to(way[k - 1])
		for k in range(1, own.pts.size()):
			walked += (own.pts[k] as Vector2).distance_to(own.pts[k - 1])
			if walked > full - 1.0:
				break
			pts.append(own.pts[k])
			rads.append(own.r[k])
		pts.append(end)
		rads.append(own.r[mini(pts.size() - 1, own.r.size() - 1)])
		own.pts = pts
		own.r = rads
		s.c = end + ahead


## The Labyrinth: a straight entry down to the entrance court (the hub), from it into a maze of
## MAZE_W x MAZE_H cells (carved as a tree by a random walk, a few walls knocked through for
## loops); 2-3 Minotaur chambers off its far edges (top, left, right), each from the edge cell
## furthest along the maze's ways on its side; two light wells (open courts) inside.
## Besides tunnels and caves: nodes (cells, the hub, the chambers: for the map's fog), each
## tunnel's two nodes, cells' links, monster spots, torch spots, the courts, the dead ends.
static func _maze_plan(rng: RandomNumberGenerator) -> Dictionary:
	var W := MAZE_W
	var H := MAZE_H
	var n := W * H
	var entry: Array[Vector2] = [Vector2(0, 2.0), Vector2(0, -6.0), Vector2(0, -12.0), Vector2(0, -ENTRY)]
	var tunnels: Array = [{"pts": entry, "r": [ENTRY_R, 2.6, 2.6, 2.6], "nodes": [-1, -1]}]
	var hub := Vector2(0, -ENTRY - 3.5)
	var caves: Array = [{"c": hub, "r": 5.0, "node": n}]
	var z0 := hub.y - 8.5
	var cell := func(i: int) -> Vector2: return Vector2((i % W - (W - 1) * 0.5) * MAZE_C, z0 - (i / W) * MAZE_C)
	var nodes: Array = []
	for i in n:
		nodes.append(cell.call(i))
	nodes.append(hub)
	var nbrs := func(i: int) -> Array:
		var out: Array = []
		var x := i % W
		var y := i / W
		if x > 0: out.append(i - 1)
		if x < W - 1: out.append(i + 1)
		if y > 0: out.append(i - W)
		if y < H - 1: out.append(i + W)
		return out
	var start := (W - 1) / 2
	var links := {}                   # min * 1000 + max -> true
	var key := func(a: int, b: int) -> int: return mini(a, b) * 1000 + maxi(a, b)
	var seen := {start: true}
	var stack: Array = [start]
	while not stack.is_empty():
		var cur: int = stack.back()
		var open: Array = (nbrs.call(cur) as Array).filter(func(o): return not seen.has(o))
		if open.is_empty():
			stack.pop_back()
			continue
		var nx: int = open[rng.randi() % open.size()]
		links[key.call(cur, nx)] = true
		seen[nx] = true
		stack.append(nx)
	for i in n:
		for o: int in nbrs.call(i):
			if o > i and not links.has(key.call(i, o)) and rng.randf() < 0.1:
				links[key.call(i, o)] = true         # a loop
	var linked := func(i: int) -> Array: return (nbrs.call(i) as Array).filter(func(o): return links.has(key.call(i, o)))
	var dist := {start: 0}
	var queue: Array = [start]
	while not queue.is_empty():
		var cur: int = queue.pop_front()
		for o: int in linked.call(cur):
			if not dist.has(o):
				dist[o] = int(dist[cur]) + 1
				queue.append(o)
	tunnels.append({"pts": [hub, nodes[start]], "r": [MAZE_R, MAZE_R], "nodes": [n, start]})
	for k: int in links:
		var a := k / 1000
		var b := k % 1000
		tunnels.append({"pts": [nodes[a], nodes[b]], "r": [MAZE_R, MAZE_R], "nodes": [a, b]})
	# The Minotaurs' chambers.
	var r0 := rng.randf()
	var nb := 2 if r0 < 0.35 else 3
	var sides: Array = [[Vector2(0, -1)], [Vector2(-1, 0)], [Vector2(1, 0)]]
	for s in sides:
		var cells: Array = []
		for i in n:
			var x := i % W
			var y := i / W
			if (s[0] == Vector2(0, -1) and y == H - 1) or (s[0] == Vector2(-1, 0) and x == 0) or (s[0] == Vector2(1, 0) and x == W - 1):
				cells.append(i)
		cells.sort_custom(func(a, b): return int(dist[a]) > int(dist[b]))
		s.append(cells)
	if nb == 2:
		sides.remove_at(rng.randi() % 3)
	var bosses: Array = []
	var off := MAZE_C * 0.5 + 2.5 + MAZE_HALL_R
	for s in sides:
		var out: Vector2 = s[0]
		for i: int in s[1]:
			var c: Vector2 = nodes[i] + out * off
			if bosses.any(func(b): return c.distance_to(b.c) < 2.0 * MAZE_HALL_R + 5.0):
				continue
			var node := nodes.size()
			nodes.append(c)
			tunnels.append({"pts": [nodes[i], c], "r": [MAZE_R, MAZE_R], "nodes": [i, node]})
			bosses.append({"c": c, "r": MAZE_HALL_R, "dir": out, "node": node, "cell": i})
			break
	caves.append_array(bosses)
	# The light wells: inner cells well into the maze, apart.
	var courts: Array = []
	var inner: Array = []
	for i in n:
		var x := i % W
		var y := i / W
		if x > 0 and x < W - 1 and y > 0 and y < H - 1 and int(dist[i]) >= 3:
			inner.append(i)
	for t in 40:
		if courts.size() >= 2 or inner.is_empty():
			break
		var i: int = inner[rng.randi() % inner.size()]
		if courts.any(func(c): return absi(i % W - int(c.cell) % W) + absi(i / W - int(c.cell) / W) < 3):
			continue
		courts.append({"c": nodes[i], "r": COURT_R, "node": i, "cell": i, "court": true})
	caves.append_array(courts)
	# Monsters: up to 7 spots in cells three steps in and further, three cells apart (12 spots
	# from two steps in: walking in, six came at once); lined up along the way.
	var cand: Array = []
	for i in n:
		if int(dist[i]) >= 3:
			cand.append(i)
	var mob_spots: Array = []
	var taken: Array = []
	for t in 200:
		if mob_spots.size() >= 7 or cand.is_empty():
			break
		var i: int = cand[rng.randi() % cand.size()]
		if taken.any(func(o): return absi(i % W - o % W) + absi(i / W - o / W) < 3):
			continue
		taken.append(i)
		var ways: Array = linked.call(i)
		var along: Vector2 = (nodes[ways[rng.randi() % ways.size()]] - nodes[i]).normalized() if not ways.is_empty() else Vector2(1, 0)
		mob_spots.append([nodes[i], Vector2(-along.y, along.x)])
	# Torches: on a wall (a side without a way) of about half the cells.
	var lights: Array = []
	var dead_ends: Array = []
	for i in n:
		var ways: Array = linked.call(i)
		if ways.size() == 1:
			dead_ends.append(i)
		if courts.any(func(c): return int(c.cell) == i) or rng.randf() > 0.5:
			continue
		var walls: Array = []
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			if not ways.any(func(o): return (nodes[o] - nodes[i]).normalized().dot(d) > 0.9):
				walls.append(d)
		if not walls.is_empty():
			lights.append([nodes[i], walls[rng.randi() % walls.size()]])
	var cell_links: Array = []
	for i in n:
		cell_links.append(linked.call(i))
	return {"tunnels": tunnels, "caves": caves, "bosses": bosses, "maze": true, "nodes": nodes,
		"links": cell_links, "mob_spots": mob_spots, "lights": lights, "courts": courts,
		"dead_ends": dead_ends, "start": start}


## The Necropolis (the Undead King's residence; design/dungeons.md): a palace built under the
## earth, not the Mausoleum's crypt. A wide straight gallery from the daylight to the great hall
## (NECRO_HUB); from its sides galleries (NECRO_R) turning square corners to the necromancers'
## halls, from its back the king's way, the longest, to his throne hall. A long leg of a way
## runs through a side hall now and then, and from that a short gallery may lead off to a
## dead-end burial vault. Everything at right angles (the field's boxes, Dungeon._box_tunnel).
## Caves carry "half" (across, along "dir") and "chest" (where the boss's chest stands); the
## plan "king" (the throne hall's boss index).
static func _necro_plan(rng: RandomNumberGenerator, size: float, diff: int) -> Dictionary:
	for attempt in 80:
		var p := _try_necro(rng, size, diff, attempt >= 50, false)
		if not p.is_empty():
			return p
	return _try_necro(rng, size, diff, true, true)


static func _turn(d: Vector2, sgn: int) -> Vector2:
	return Vector2(-d.y, d.x) * sgn


## The rectangle a box cave (`half` across and along `dir`) covers.
static func _hall_rect(c: Vector2, half: Vector2, dir: Vector2) -> Rect2:
	var e := Vector2(half.x, half.y) if absf(dir.x) < 0.5 else Vector2(half.y, half.x)
	return Rect2(c - e, e * 2.0)


## The rectangle a straight gallery from a to b covers (r its half-width, its ends too).
static func _leg_rect(a: Vector2, b: Vector2, r: float) -> Rect2:
	return Rect2(a.min(b) - Vector2(r, r), (a.max(b) - a.min(b)) + Vector2(r, r) * 2.0)


## Whether `r` keeps NECRO_GAP of rock from every taken rectangle but those of `skip` (ids).
static func _rect_free(r: Rect2, taken: Array, skip: Array) -> bool:
	var g := r.grow(NECRO_GAP - 0.01)
	for t in taken:
		if int(t[1]) in skip:
			continue
		if g.intersects(t[0]):
			return false
	return true


static func _box_hall(c: Vector2, half: Vector2, dir: Vector2) -> Dictionary:
	return {"c": c, "r": minf(half.x, half.y), "half": half, "dir": dir, "box": true}


## One way: from `start` (just inside its hall's wall) heading `dir`, straight legs turning square
## corners (zigzag, never back on itself), ending in a hall of `half`. Taken rectangles are
## checked (but those of `parent`) and the way's own added. {} when it doesn't fit.
static func _necro_way(start: Vector2, dir: Vector2, legs: Array, first_turn: int, half: Vector2, taken: Array, parent: int, force: bool) -> Dictionary:
	var pts: Array[Vector2] = [start]
	var d := dir
	var sgn := first_turn
	var mine: Array = []
	var id := taken.size() + 1000          # (this way's own pieces)
	for li in legs.size():
		var b: Vector2 = pts.back() + d * float(legs[li])
		var lr := _leg_rect(pts.back(), b, NECRO_R)
		if not force and not _rect_free(lr, taken, [parent]):
			return {}
		mine.append([lr, id])
		pts.append(b)
		if li < legs.size() - 1:
			d = _turn(d, sgn)
			sgn = -sgn
	var c: Vector2 = pts.back() + d * (half.y - 0.6)
	var hr := _hall_rect(c, half, d)
	if not force and not _rect_free(hr, taken, [parent]):
		return {}
	var hid := id + 1
	mine.append([hr, hid])
	taken.append_array(mine)
	var rs: Array = []
	for q in pts:
		rs.append(NECRO_R)
	return {"tunnel": {"pts": pts, "r": rs, "box": true}, "hall": _box_hall(c, half, d), "id": hid, "way": id, "legs": legs, "dirs": _leg_dirs(pts)}


static func _leg_dirs(pts: Array[Vector2]) -> Array:
	var out: Array = []
	for i in pts.size() - 1:
		out.append((pts[i + 1] - pts[i]).normalized())
	return out


static func _try_necro(rng: RandomNumberGenerator, size: float, diff: int, fewer: bool, force: bool) -> Dictionary:
	var taken: Array = []                  # [Rect2, id]: the entry 0, the great hall 1
	var entry := {"pts": [Vector2(0, 2.0), Vector2(0, -1.0), Vector2(0, -ENTRY)], "r": [ENTRY_R, ENTRY_WIDE_R, ENTRY_WIDE_R], "box": true}
	taken.append([_leg_rect(Vector2(0, 2.0), Vector2(0, -ENTRY), ENTRY_WIDE_R), 0])
	var hub_c := Vector2(0, -ENTRY + 0.6 - NECRO_HUB.y)
	var hub := _box_hall(hub_c, NECRO_HUB, Vector2(0, -1))
	taken.append([_hall_rect(hub_c, NECRO_HUB, Vector2(0, -1)), 1])
	var tunnels: Array = [entry]
	var bosses: Array = []
	var sides: Array = []
	var branches: Array = []
	var ways: Array = []
	# The king's way first (out of the great hall's back), the longest: two or three legs, the
	# last a long straight processional into the throne hall.
	var kl: Array = [rng.randf_range(9.0, 14.0) * size]
	if rng.randf() < 0.6:
		kl.append(rng.randf_range(10.0, 16.0) * size)
	kl.append(rng.randf_range(16.0, 22.0) * size)
	var king := _necro_way(hub_c + Vector2(0, -NECRO_HUB.y + 0.6), Vector2(0, -1), kl, 1 if rng.randf() < 0.5 else -1, NECRO_THRONE, taken, 1, force)
	if king.is_empty():
		return {}
	ways.append(king)
	# The necromancers' ways out of the great hall's sides: one or both sides, and at diff 3+
	# sometimes a second out of one side (the front one turning toward the way in, the back
	# one away).
	var r := rng.randf()
	var n := 2 if r < 0.3 else 3
	if diff >= 3 and rng.randf() < 0.5:
		n = 4
	if fewer:
		n = 2
	var exits: Array = []                  # [start, dir, first turn]
	var sides_x := [-1.0, 1.0]
	if n == 2:
		sides_x = [-1.0 if rng.randf() < 0.5 else 1.0]
	for sx: float in sides_x:
		exits.append([hub_c + Vector2(sx * (NECRO_HUB.x - 0.6), rng.randf_range(-3.0, 3.0)), Vector2(sx, 0), 0])
	if n == 4:
		var sx: float = -1.0 if rng.randf() < 0.5 else 1.0
		for e in exits:
			if float(e[1].x) == sx:
				e[0] = hub_c + Vector2(sx * (NECRO_HUB.x - 0.6), 4.8)
				e[2] = 1 if sx < 0.0 else -1           # (turning toward the way in: +z)
		exits.append([hub_c + Vector2(sx * (NECRO_HUB.x - 0.6), -4.8), Vector2(sx, 0), -1 if sx < 0.0 else 1])
	for e in exits:
		var legs: Array = [rng.randf_range(8.0, 13.0) * size]
		if rng.randf() < 0.7:
			legs.append(rng.randf_range(10.0, 18.0) * size)
		var ft: int = int(e[2]) if int(e[2]) != 0 else (1 if rng.randf() < 0.5 else -1)
		var w := _necro_way(e[0], e[1], legs, ft, NECRO_HALL, taken, 1, force)
		if w.is_empty():
			if force:
				continue
			return {}
		ways.append(w)
	# Side halls on long legs (the gallery runs through), a burial vault off some.
	var side_chance := clampf(0.3 + 0.15 * diff, 0.0, 0.85)
	for w in ways:
		var pts: Array = w.tunnel.pts
		for li in pts.size() - 1:
			var a: Vector2 = pts[li]
			var b: Vector2 = pts[li + 1]
			if a.distance_to(b) < 15.0 or rng.randf() > side_chance:
				continue
			var d: Vector2 = (b - a).normalized()
			var sc: Vector2 = a.lerp(b, rng.randf_range(0.45, 0.6))
			var sr := _hall_rect(sc, NECRO_SIDE, d)
			if not _rect_free(sr, taken, [int(w.way), int(w.id), 1]):
				continue
			var sid := taken.size() + 5000
			taken.append([sr, sid])
			sides.append(_box_hall(sc, NECRO_SIDE, d).merged({"side": true}))
			if rng.randf() < side_chance:
				var sg := 1 if rng.randf() < 0.5 else -1
				var vd := _turn(d, sg)
				var v0: Vector2 = sc + vd * (NECRO_SIDE.x - 0.6)
				var vw := _necro_way(v0, vd, [rng.randf_range(6.0, 10.0) * size], 1, NECRO_VAULT, taken, sid, false)
				if not vw.is_empty():
					branches.append(vw.tunnel)
					sides.append((vw.hall as Dictionary).merged({"side": true, "grotto": true}))
			break                          # (one to a way)
	for w in ways:
		tunnels.append(w.tunnel)
		bosses.append(w.hall)
	for bi in bosses.size():
		var c: Dictionary = bosses[bi]
		var dir: Vector2 = c.dir
		var across := Vector2(-dir.y, dir.x)
		# The chest: behind the necromancer's circle; in the throne hall beside the throne.
		c.chest = c.c + dir * (float(c.half.y) - 2.3) if bi > 0 else c.c + dir * (float(c.half.y) - 3.2) + across * 4.6
	return {"tunnels": tunnels + branches, "caves": [hub] + bosses + sides, "bosses": bosses, "sides": sides, "king": 0, "box": true,
		"cycle": rng.randi() % 2}


static func _densify(pts: Array) -> Array:
	var out: Array = []
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var k := maxi(1, ceili(a.distance_to(b)))
		for j in k:
			out.append(a.lerp(b, float(j) / k))
	out.append(pts.back())
	return out


func setup(p_zone: Zone, p_index: int) -> void:
	zone = p_zone
	index = p_index
	var spot: Dictionary = zone.dungeons[index]
	kind = String(spot.kind)
	round = World.player.quests.lair_round(Quests.key_of(zone.cell)) if World.player else 0
	plan = plan_of(seed_of(zone, index, round), kind, size_rank(zone.difficulty))
	var k: Dictionary = KINDS.get(kind, KINDS.goblin_lair)
	_stone = bool(k.get("stone", false))
	_tomb = bool(k.get("tomb", false))
	_ice = bool(k.get("ice", false))
	_palace = bool(k.get("palace", false))
	_maze = bool(k.get("maze", false))
	_halls = bool(k.get("halls", false))
	door = DOORS.get(kind, [])
	_style = "tomb" if _tomb else ("palace" if _palace else ("maze" if _maze else ("ice" if _ice else ("necro" if kind == "necropolis" else ("crypt" if _stone else "")))))
	var upright := _tomb or _palace or _maze
	_lean = 0.0 if upright else (0.35 if _stone else LEAN)
	_wall_noise = 0.05 if upright else (0.16 if _stone else (0.4 if _ice else 0.5))
	_bump_amp = 0.02 if upright else (0.1 if _stone else (0.3 if _ice else 0.55))
	if _halls:
		_lean = 0.0                  # (built upright, dressed stone)
		_wall_noise = 0.015
		_bump_amp = 0.0
		_wall_h = NECRO_WALL_H
		_smooth_k = 0.3              # (square corners where a gallery meets a hall)
	level = zone.dungeon_level(index)
	var basis := Basis(Vector3.UP, float(spot.yaw))
	var front: Vector3 = zone.position + Vector3(spot.pos) + basis * Vector3(0, 0, float(KINDS.get(kind, KINDS.goblin_lair).front))
	outside = Vector3(front.x, World.height_at(front.x, front.z) + 0.3, front.z)
	outside_yaw = float(spot.yaw) + PI     # facing away from the entrance (units face -Z)
	name = "Dungeon"


## The name shown on entering and in the quest.
static func title(p_kind: String) -> String:
	return String(KINDS.get(p_kind, KINDS.goblin_lair).name)


## Whether a kind's entrance stands in a big graveyard (Graveyard.build_big): the Mausoleum's
## and the Necropolis's.
static func in_graveyard(p_kind: String) -> bool:
	return p_kind in ["mausoleum", "necropolis"]


## The boss chamber of a kind with a king (the Necropolis): the one furthest from the hall;
## -1 for the others.
## Which kind boss bi is: the king's; in the Necropolis the others in turn (boss_cycle: both
## kinds in every one); elsewhere drawn by `rng`.
func boss_kind(bi: int, rng: RandomNumberGenerator = null) -> String:
	var info: Dictionary = KINDS[kind]
	if bi == king_index():
		return info.king
	if info.get("boss_cycle", false):
		var j := 0
		for k in bi:
			if k != king_index():
				j += 1
		return info.bosses[(j + int(plan.get("cycle", 0))) % info.bosses.size()]
	return info.bosses[rng.randi() % info.bosses.size()] if rng else info.bosses[0]


func king_index() -> int:
	if not KINDS.get(kind, {}).has("king") or plan.bosses.is_empty():
		return -1
	if plan.has("king"):
		return int(plan.king)        # (the Necropolis: the throne hall at the end of the king's way)
	var hub: Vector2 = plan.caves[0].c
	var best := 0
	for bi in plan.bosses.size():
		if (plan.bosses[bi].c as Vector2).distance_to(hub) > (plan.bosses[best].c as Vector2).distance_to(hub):
			best = bi
	return best


# --- building -----------------------------------------------------------------------------

func build() -> void:
	var t0 := Time.get_ticks_msec()
	_noise = FastNoiseLite.new()
	_noise.seed = seed_of(zone, index, round) + 1
	_noise.frequency = 0.22
	_noise.fractal_octaves = 2
	_bumps = FastNoiseLite.new()
	_bumps.seed = seed_of(zone, index, round) + 2
	_bumps.frequency = 0.45
	_bumps.fractal_octaves = 3
	for t in plan.tunnels:
		if t.get("box", false):
			_box_tunnel(t)
			continue
		for i in t.pts.size() - 1:
			_prims.append_array([t.pts[i].x, t.pts[i].y, t.pts[i + 1].x, t.pts[i + 1].y, float(t.r[i]), float(t.r[i + 1])])
	for c in plan.caves:
		if c.has("half"):
			var along: Vector2 = (c.dir as Vector2) * float(c.half.y)
			_prims.append_array([c.c.x - along.x, c.c.y - along.y, c.c.x + along.x, c.c.y + along.y, float(c.half.x), -1.0])
			continue
		_prims.append_array([c.c.x, c.c.y, c.c.x, c.c.y, float(c.r), float(c.r)])
	_bucket_prims()
	if _maze:
		for part in ["floor", "wall", "ceiling"]:
			_material(part, "maze").set_shader_parameter("origin", global_position)
	_build_rock()
	_build_light()
	_build_props()
	_build_monsters()
	_build_library()
	if _maze:
		_node_reach.resize(plan.nodes.size())
		_node_reach.fill(5.0)
		for c in plan.caves:
			_node_reach[int(c.node)] = maxf(5.0, float(c.r) + 1.0)
		thread = MazeThread.new()
		add_child(thread)
		thread.setup(self)
	if OS.get_cmdline_user_args().has("--dungeon"):
		var floating := 0
		for t in torches:
			if t is OmniLight3D:
				continue                      # (the campfire's light)
			if sdf(Vector2(t.position.x, t.position.z)) < -1.3:
				floating += 1
		print("TORCHES %d, %d away from the walls" % [torches.size(), floating])      # test
		if _maze:
			print("MAZE courts %s, halls %s, dead ends %d, mobs %s" % [plan.courts.map(func(c): return c.c), plan.bosses.map(func(b): return [b.c, b.dir]), plan.dead_ends.size(), plan.mob_spots.slice(0, 4)])      # test
	if _halls and OS.get_cmdline_user_args().has("--dungeon"):
		print("HALLS %s" % [plan.caves.map(func(c): return [c.c, c.half, c.dir])])      # test
	if OS.get_cmdline_user_args().has("--dungeon"):
		print("DUNGEON-AT zone %s index %d of %s, outside %s, seed %d" % [zone.cell, index, zone.dungeons.map(func(d): return d.kind), outside, seed_of(zone, index, round)])      # test
	print("DUNGEON %s round %d: %d tunnels, %d monsters, %d torches, built in %d ms" % [kind, round, plan.bosses.size(), enemies.size(), torches.size(), Time.get_ticks_msec() - t0])


## A gallery of the Necropolis as boxes, one a leg, each reaching past a corner by its
## half-width (so the corner is square) and past the way's two ends the same (into its halls;
## the way in: to behind the daylight).
func _box_tunnel(t: Dictionary) -> void:
	var pts: Array = t.pts
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var r := minf(float(t.r[i]), float(t.r[i + 1]))
		var u := (b - a).normalized()
		var ea := r
		var eb := r
		# Straight on (no corner): no wider at the joint, but still into the next piece when that
		# is as wide or wider (two boxes only touching left the field at nought across the way
		# there, as if rock: the hero could not walk out of the Necropolis past the entry's
		# narrowing).
		if i > 0 and absf((a - pts[i - 1]).normalized().dot(u)) > 0.99:
			ea = r if minf(float(t.r[i - 1]), float(t.r[i])) >= r - 0.01 else 0.0
		if i < pts.size() - 2 and absf(((pts[i + 2] as Vector2) - b).normalized().dot(u)) > 0.99:
			eb = r if minf(float(t.r[i + 1]), float(t.r[i + 2])) >= r - 0.01 else 0.0
		var a2 := a - u * ea
		var b2 := b + u * eb
		_prims.append_array([a2.x, a2.y, b2.x, b2.y, r, -1.0])


## Which prims are near each BUCKET m square (within BUCKET_REACH of it): sdf() looks at only
## those (the Labyrinth has some sixty, and the distance field is sampled tens of thousands
## of times).
func _bucket_prims() -> void:
	_buckets.clear()
	var i := 0
	while i < _prims.size():
		var r := maxf(_prims[i + 4], _prims[i + 5]) + BUCKET_REACH
		var lo := Vector2i(floori((minf(_prims[i], _prims[i + 2]) - r) / BUCKET), floori((minf(_prims[i + 1], _prims[i + 3]) - r) / BUCKET))
		var hi := Vector2i(floori((maxf(_prims[i], _prims[i + 2]) + r) / BUCKET), floori((maxf(_prims[i + 1], _prims[i + 3]) + r) / BUCKET))
		for bx in range(lo.x, hi.x + 1):
			for bz in range(lo.y, hi.y + 1):
				var b := Vector2i(bx, bz)
				if not _buckets.has(b):
					_buckets[b] = PackedInt32Array()
				var arr: PackedInt32Array = _buckets[b]
				arr.append(i)
				_buckets[b] = arr
		i += 6


## The open space's distance field (negative inside): a smooth union of the tunnels' capsules
## and the caves' circles, with noise on the walls. Far from all of them (BUCKET_REACH): only
## "rock", BUCKET_REACH m.
func sdf(q: Vector2) -> float:
	var d := 1e9
	var k := _smooth_k
	var near: PackedInt32Array = _buckets.get(Vector2i(floori(q.x / BUCKET), floori(q.y / BUCKET)), PackedInt32Array())
	if near.is_empty():
		return BUCKET_REACH
	for i in near:
		var ax := _prims[i]
		var az := _prims[i + 1]
		var bx := _prims[i + 2]
		var bz := _prims[i + 3]
		var px := q.x - ax
		var pz := q.y - az
		var ex := bx - ax
		var ez := bz - az
		var ll := ex * ex + ez * ez
		var di: float
		if _prims[i + 5] < 0.0:
			# A box: |along| and |across| from its middle against its half-sizes.
			var l := sqrt(ll)
			var ux := ex / l
			var uz := ez / l
			var mx := px - ex * 0.5
			var mz := pz - ez * 0.5
			var t := absf(mx * ux + mz * uz) - l * 0.5
			var s := absf(mz * ux - mx * uz) - _prims[i + 4]
			di = Vector2(maxf(t, 0.0), maxf(s, 0.0)).length() + minf(maxf(t, s), 0.0)
		else:
			var h := clampf((px * ex + pz * ez) / ll, 0.0, 1.0) if ll > 1e-6 else 0.0
			var dx := px - ex * h
			var dz := pz - ez * h
			var r := lerpf(_prims[i + 4], _prims[i + 5], h)
			di = sqrt(dx * dx + dz * dz) - r
		# Smooth minimum (polynomial): the tunnels open into the caves without a sharp edge.
		var m := maxf(k - absf(d - di), 0.0) / k
		d = minf(d, di) - m * m * k * 0.25
	return minf(d, BUCKET_REACH) + _noise.get_noise_2d(q.x, q.y) * _wall_noise


## Whether the straight way between two world points runs through the open (no rock between).
## open_between for two points in the dungeon's own plane (local x, z).
func _open2(a: Vector2, b: Vector2, margin := 0.0) -> bool:
	var steps := maxi(2, ceili(a.distance_to(b) / 0.5))
	for k in range(1, steps):
		if sdf(a.lerp(b, float(k) / steps)) > -margin:
			return false
	return true


func open_between(a: Vector3, b: Vector3) -> bool:
	var la := to_local(a)
	var lb := to_local(b)
	var steps := maxi(2, ceili(Vector2(lb.x - la.x, lb.z - la.z).length() / 0.7))
	for k in range(1, steps):
		var q := la.lerp(lb, float(k) / steps)
		if sdf(Vector2(q.x, q.z)) > 0.0:
			return false
	return true


func _grad(q: Vector2) -> Vector2:
	var e := 0.3
	var g := Vector2(sdf(q + Vector2(e, 0)) - sdf(q - Vector2(e, 0)), sdf(q + Vector2(0, e)) - sdf(q - Vector2(0, e)))
	return g.normalized() if g.length() > 1e-5 else Vector2(1, 0)


## A point of the wall over contour point p at height y: leaning in toward the vault, lumpy in
## between (nothing at the floor and the top, where it meets the floor and the vault).
func _wall_point(p: Vector2, g: Vector2, y: float) -> Vector3:
	var t := clampf(y / _wall_h, 0.0, 1.0)
	var bump := _bumps.get_noise_3d(p.x, y * 0.8, p.y) * _bump_amp * sin(PI * t)
	var q := p + g * (-_lean * t * t + bump)
	return Vector3(q.x, y, q.y)


## After a move (Player, Enemy): one standing closer to the rock than his radius plus how far the
## wall leans in and bulges by head height is set back out into the open, along the slope of the
## distance field. The trimesh alone let a body wedge into a corner where the floor curves up
## into a leaning wall, the feet in the ground (the Frozen Halls, the Labyrinth's corners, a
## charge round a corner). Only near the wall: far inside it (a gate, the way out) is left alone.
func keep_off_walls(body: Node3D, radius: float) -> void:
	if _no_keep_off:
		return
	var l := to_local(body.global_position)
	var q := Vector2(l.x, l.z)
	var d := sdf(q)
	var clear := radius + _lean * 0.25 + _bump_amp * 0.7
	if d <= -clear or d > 1.2:
		return
	var g := _grad(q)
	var q2 := q - g * (d + clear)
	var to := to_global(Vector3(q2.x, l.y, q2.y))
	body.global_position = Vector3(to.x, maxf(body.global_position.y, floor_at(to.x, to.z)), to.z)


static var _rock_only := OS.get_cmdline_user_args().has("--maze-rock-only")    # test: the maze's way as before (rock only)
static var _no_keep_off := OS.get_cmdline_user_args().has("--no-keep-off")     # test: as before


const WAY_CLEAR := 0.7            ## m a way keeps clear of the rock (a body's width: grazing a corner, they stuck)


## The way from a global point toward another in the maze (plan "nodes" and "links": its cells):
## the goal itself when the way there is open, else the furthest cell along the shortest route
## that is in the open from here (chasing straight at the hero, monsters ran into the walls).
## Elsewhere (tunnels and caves, the crypt, the tomb) round the rock and the props on the
## route grid (_grid_way).
func way_to(from: Vector3, to: Vector3) -> Vector3:
	var lf0 := to_local(from)
	var lt0 := to_local(to)
	if not plan.has("links"):
		return _grid_way(lf0, lt0, to)
	if _open2(Vector2(lf0.x, lf0.z), Vector2(lt0.x, lt0.z), WAY_CLEAR):
		return _round_props(lf0, lt0, to)
	var lf := to_local(from)
	var lt := to_local(to)
	var a := _near_cell(Vector2(lf.x, lf.z))
	var b := _near_cell(Vector2(lt.x, lt.z))
	if a < 0 or b < 0 or a == b:
		return to                                # (the same cell: straight on)
	# Breadth first over the cells.
	var nodes: Array = plan.nodes
	var links: Array = plan.links
	var prev := {a: -1}
	var queue := [a]
	while not queue.is_empty() and not prev.has(b):
		var c: int = queue.pop_front()
		for o: int in links[c]:
			if not prev.has(o):
				prev[o] = c
				queue.append(o)
	if not prev.has(b):
		return to
	var route: Array = [b]
	while route[0] != a:
		route.push_front(prev[route[0]])
	var here := Vector2(lf.x, lf.z)
	var best: Vector2 = nodes[route[0]]
	if route.size() > 1 and here.distance_to(best) < 2.0:
		best = nodes[route[1]]                   # at a cell already: on to the next (linked: open)
	for k in range(1, mini(route.size(), 5)):
		var q: Vector2 = nodes[route[k]]
		if _open2(here, q, WAY_CLEAR):
			best = q
		else:
			break
	return _round_props(lf, Vector3(best.x, lf.y, best.y), to_global(Vector3(best.x, lf.y, best.y)))


## In the maze: the straight way to the next point (lt, local; `to` the same, global) when no
## prop stands in it, else round the props on the route grid. The cells' way saw only the rock:
## kited through the Labyrinth, the monsters ran into an altar, a column or a light well's rim
## and stood there pushing.
func _round_props(lf: Vector3, lt: Vector3, to: Vector3) -> Vector3:
	if _rock_only:
		return to
	if _nav == null:
		_nav_build()
	if _nav_line(Vector2(lf.x, lf.z), Vector2(lt.x, lt.z)):
		return to
	return _grid_way(lf, lt, to)


## The route grid of the tunnels and caves (built the first time a monster asks): NAV_CELL m
## cells, blocked within NAV_CLEAR m of the rock and where a prop stands (a shelf in a niche, a
## cross or a coffin in the way, a crate, the brazier), grown by a body's width. Chasing straight
## at the hero, the monsters stuck at a corner or on a shelf; now they go round (Godot's A*).
const NAV_CELL := 0.5
const NAV_CLEAR := 0.55
const NAV_PROP_GROW := 0.4
var _nav: AStarGrid2D
var _nav_org := Vector2.ZERO


func _nav_build() -> void:
	var us := Time.get_ticks_usec()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var i := 0
	while i < _prims.size():
		var r := maxf(_prims[i + 4], _prims[i + 5]) + 1.0
		lo = lo.min(Vector2(minf(_prims[i], _prims[i + 2]) - r, minf(_prims[i + 1], _prims[i + 3]) - r))
		hi = hi.max(Vector2(maxf(_prims[i], _prims[i + 2]) + r, maxf(_prims[i + 1], _prims[i + 3]) + r))
		i += 6
	_nav_org = lo
	var size := Vector2i(ceili((hi.x - lo.x) / NAV_CELL) + 1, ceili((hi.y - lo.y) / NAV_CELL) + 1)
	_nav = AStarGrid2D.new()
	_nav.region = Rect2i(Vector2i.ZERO, size)
	_nav.cell_size = Vector2(NAV_CELL, NAV_CELL)
	_nav.offset = lo
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.update()
	_nav.fill_solid_region(_nav.region, true)
	# Open: only near a tunnel or cave (their boxes), where the field says so.
	var cand := {}
	i = 0
	while i < _prims.size():
		var r := maxf(_prims[i + 4], _prims[i + 5])
		var a := _nav_id(Vector2(minf(_prims[i], _prims[i + 2]) - r, minf(_prims[i + 1], _prims[i + 3]) - r))
		var b := _nav_id(Vector2(maxf(_prims[i], _prims[i + 2]) + r, maxf(_prims[i + 1], _prims[i + 3]) + r))
		for x in range(a.x, b.x + 1):
			for z in range(a.y, b.y + 1):
				cand[Vector2i(x, z)] = true
		i += 6
	for c: Vector2i in cand:
		if _nav.is_in_boundsv(c) and sdf(_nav_org + Vector2(c) * NAV_CELL) < -NAV_CLEAR:
			_nav.set_point_solid(c, false)
	# The props: every collision box (but the rock and the floor, and the light's unseen gate)
	# standing at a body's height.
	var inv := global_transform.affine_inverse()
	var props := 0
	for cs: CollisionShape3D in find_children("*", "CollisionShape3D", true, false):
		var body := cs.get_parent() as CollisionObject3D
		if body == null or not (body.collision_layer & 1) or cs.shape == null or cs.shape is ConcavePolygonShape3D or cs.has_meta("walked_on"):
			continue
		var box := _shape_box(cs.shape)
		if box.size == Vector3.ZERO:
			continue
		var lb: AABB = (inv * cs.global_transform) * box
		if lb.end.y < 0.25 or lb.position.y > 1.6 or lb.size.x > 8.0 or lb.size.z > 8.0:
			continue
		var a := _nav_id(Vector2(lb.position.x, lb.position.z) - Vector2.ONE * NAV_PROP_GROW)
		var b := _nav_id(Vector2(lb.end.x, lb.end.z) + Vector2.ONE * NAV_PROP_GROW)
		for x in range(a.x, b.x + 1):
			for z in range(a.y, b.y + 1):
				if _nav.is_in_bounds(x, z):
					_nav.set_point_solid(Vector2i(x, z), true)
		props += 1
	_nav_weigh(cand)
	if OS.get_cmdline_user_args().has("--dungeon"):
		print("NAV %dx%d, %d candidate cells, %d props, %.0f ms" % [size.x, size.y, cand.size(), props, (Time.get_ticks_usec() - us) / 1000.0])      # test


## Test (--nav-png): the route grid as a picture, 4 px a cell, north up (local -z): open white,
## clear of the rock but under a prop grey, rock black; `mark` "x,z" (local) a red dot.
func nav_png(path: String, mark: String) -> void:
	if _nav == null:
		_nav_build()
	var r := _nav.region
	var img := Image.create(r.size.x * 4, r.size.y * 4, false, Image.FORMAT_RGB8)
	for x in r.size.x:
		for z in r.size.y:
			var c := Color.BLACK
			if not _nav.is_point_solid(Vector2i(x, z)):
				c = Color.WHITE
			elif sdf(_nav_org + Vector2(x, z) * NAV_CELL) < -NAV_CLEAR:
				c = Color(0.5, 0.5, 0.5)
			img.fill_rect(Rect2i(x * 4, z * 4, 4, 4), c)
	if mark != "":
		var m := mark.split(",")
		var id := _nav_id(Vector2(float(m[0]), float(m[1])))
		img.fill_rect(Rect2i(id.x * 4 - 6, id.y * 4 - 6, 12, 12), Color.RED)
	img.save_png(path)
	print("NAV-PNG %s: origin %s, %d x %d cells of %.1f m" % [path, _nav_org, r.size.x, r.size.y, NAV_CELL])


## The route grid's open cells next to the rock or a prop cost more to cross (NAV_EDGE_COST by
## how many cells they are from it): the routes keep to the middle of a tunnel and round a
## prop with room to spare. Hugging every corner (the shortest way), the bigger monsters
## grazed them and stuck where a tunnel bent past a block of ice.
const NAV_EDGE_COST := [4.0, 2.0, 1.4]


func _nav_weigh(cand: Dictionary) -> void:
	var dist := {}
	var front: Array[Vector2i] = []
	for c: Vector2i in cand:
		if not _nav.is_in_boundsv(c) or _nav.is_point_solid(c):
			continue
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + o
			if not _nav.is_in_boundsv(n) or _nav.is_point_solid(n):
				dist[c] = 0
				front.append(c)
				break
	# Out from the edge, a ring at a time (breadth first), as far as there are costs.
	for ring in range(1, NAV_EDGE_COST.size()):
		var next: Array[Vector2i] = []
		for c in front:
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n := c + o
				if dist.has(n) or not _nav.is_in_boundsv(n) or _nav.is_point_solid(n):
					continue
				dist[n] = ring
				next.append(n)
		front = next
	for c: Vector2i in dist:
		_nav.set_point_weight_scale(c, NAV_EDGE_COST[int(dist[c])])


## A step of `reach` m along the route grid's way from `from` toward `to` (both global): where a
## monster wedged in a narrow spot goes next (Enemy._unwedge); INF if there is no way.
func route_step(from: Vector3, to: Vector3, reach: float) -> Vector3:
	if _nav == null:
		_nav_build()
	var lf := to_local(from)
	var lt := to_local(to)
	var a := _nav_open_near(Vector2(lf.x, lf.z))
	var b := _nav_open_near(Vector2(lt.x, lt.z))
	if a.x < 0 or b.x < 0:
		return Vector3.INF
	var route := _nav.get_point_path(a, b, true)
	if route.size() < 2:
		return Vector3.INF
	var here := Vector2(lf.x, lf.z)
	var best: Vector2 = route[1]
	for k in range(1, route.size()):
		if here.distance_to(route[k]) > reach:
			break
		best = route[k]
	return to_global(Vector3(best.x, lf.y, best.y))


static func _shape_box(sh: Shape3D) -> AABB:
	if sh is BoxShape3D:
		var e: Vector3 = (sh as BoxShape3D).size
		return AABB(-e * 0.5, e)
	if sh is CylinderShape3D:
		var c := sh as CylinderShape3D
		return AABB(Vector3(-c.radius, -c.height * 0.5, -c.radius), Vector3(c.radius * 2.0, c.height, c.radius * 2.0))
	if sh is CapsuleShape3D:
		var k := sh as CapsuleShape3D
		return AABB(Vector3(-k.radius, -k.height * 0.5, -k.radius), Vector3(k.radius * 2.0, k.height, k.radius * 2.0))
	if sh is SphereShape3D:
		var r := (sh as SphereShape3D).radius
		return AABB(-Vector3.ONE * r, Vector3.ONE * r * 2.0)
	if sh is ConvexPolygonShape3D:
		var pts := (sh as ConvexPolygonShape3D).points
		if pts.is_empty():
			return AABB()
		var bb := AABB(pts[0], Vector3.ZERO)
		for p in pts:
			bb = bb.expand(p)
		return bb
	return AABB()


func _nav_id(q: Vector2) -> Vector2i:
	return Vector2i(roundi((q.x - _nav_org.x) / NAV_CELL), roundi((q.y - _nav_org.y) / NAV_CELL))


## The open cell nearest to q (the hero's own may count as blocked: close by a wall or a prop).
func _nav_open_near(q: Vector2) -> Vector2i:
	var c := _nav_id(q)
	for r in 5:
		var best := Vector2i(-1, -1)
		var bd := INF
		for x in range(c.x - r, c.x + r + 1):
			for z in range(c.y - r, c.y + r + 1):
				if maxi(absi(x - c.x), absi(z - c.y)) != r or not _nav.is_in_bounds(x, z) or _nav.is_point_solid(Vector2i(x, z)):
					continue
				var d := Vector2(x - c.x, z - c.y).length()
				if d < bd:
					bd = d
					best = Vector2i(x, z)
		if bd < INF:
			return best
	return Vector2i(-1, -1)


## Whether the straight way from a to b keeps to open cells.
func _nav_line(a: Vector2, b: Vector2) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / (NAV_CELL * 0.5)))
	for k in range(1, steps):
		var c := _nav_id(a.lerp(b, float(k) / steps))
		if not _nav.is_in_boundsv(c) or _nav.is_point_solid(c):
			return false
	return true


## The middle of the open route-grid cell nearest to p (global), or INF if there is none near.
func open_spot_near(p: Vector3) -> Vector3:
	if _nav == null:
		_nav_build()
	var l := to_local(p)
	var c := _nav_open_near(Vector2(l.x, l.z))
	if c.x < 0:
		return Vector3.INF
	var q := _nav_org + Vector2(c) * NAV_CELL
	return to_global(Vector3(q.x, l.y, q.y))


## Whether something can stand at p (global): clear of the rock, and of the props too (the route grid; not
## in the maze, whose ways don't use it).
func can_stand(p: Vector3) -> bool:
	var l := to_local(p)
	var q := Vector2(l.x, l.z)
	if sdf(q) > -NAV_CLEAR:
		return false
	if plan.has("links"):
		return true
	if _nav == null:
		_nav_build()
	var c := _nav_id(q)
	return _nav.is_in_boundsv(c) and not _nav.is_point_solid(c)


## Whether the straight way between two points (global) keeps to the route grid's open floor:
## clear of the rock and the props by a body's width.
func open_way(a: Vector3, b: Vector3) -> bool:
	if _nav == null:
		_nav_build()
	var la := to_local(a)
	var lb := to_local(b)
	return _nav_line(Vector2(la.x, la.z), Vector2(lb.x, lb.z))


## Toward `to` round the rock and the props: straight when that way is open, else the furthest
## point of the route found that can be walked to straight from here.
func _grid_way(lf: Vector3, lt: Vector3, to: Vector3) -> Vector3:
	if _nav == null:
		_nav_build()
	var here := Vector2(lf.x, lf.z)
	var goal := Vector2(lt.x, lt.z)
	if _nav_line(here, goal):
		return to
	var a := _nav_open_near(here)
	var b := _nav_open_near(goal)
	if a.x < 0 or b.x < 0:
		return to
	var route := _nav.get_point_path(a, b, true)
	if route.size() < 2:
		return to
	var best: Vector2 = route[1]
	for k in range(2, mini(route.size(), 24)):
		if _nav_line(here, route[k]):
			best = route[k]
		else:
			break
	return to_global(Vector3(best.x, lf.y, best.y))


## The maze cell nearest to q with an open way to it; else (the entry passage, a chamber off
## the edge, the entry passage) simply the nearest cell.
func _near_cell(q: Vector2) -> int:
	var nodes: Array = plan.nodes
	var best := -1
	var bd := INF
	var any := -1
	var ad := INF
	for i in mini(nodes.size(), (plan.links as Array).size()):        # (only the linked cells: not the entry's node)
		var d := q.distance_to(nodes[i])
		if d < ad:
			ad = d
			any = i
		if d < bd and d < 14.0 and _open2(q, nodes[i]):
			bd = d
			best = i
	return best if best >= 0 else any


## The floor's height (global) at a global x, z: bumpy, and curving up toward the walls.
func floor_at(x: float, z: float) -> float:
	var l := to_local(Vector3(x, 0, z))
	var q := Vector2(l.x, l.z)
	return global_position.y + _floor_y(q, sdf(q))


func _floor_y(q: Vector2, d: float) -> float:
	if _halls:
		return 0.0                   # (laid flat: polished slabs to the walls)
	return _bumps.get_noise_2d(q.x * 0.7, q.y * 0.7) * 0.07 + 0.3 * smoothstep(-0.9, 0.2, d)


## The vault: a round arch over the tunnels (flat at its top, so no ridge along the middle) and
## a higher dome over the caves, lumpy.
## The tomb's: flat, the corridors' at WALL_H + 0.6, stepped up twice (corbelled) over the
## hall and the burial chambers.
func _ceil_y(q: Vector2, d: float) -> float:
	var x := maxf(0.0, -d - _lean)
	if _halls:
		# Flat and high, a cornice along the walls; over the halls coffered, stepped up twice
		# (the galleries, NECRO_R wide, stay under the first step).
		return _wall_h + 0.9 * smoothstep(0.0, 0.6, x) + 4.0 * smoothstep(3.9, 4.6, x) + 3.6 * smoothstep(7.0, 7.7, x)
	if _tomb:
		return WALL_H + 0.6 + 1.1 * smoothstep(2.5, 2.9, x) + 1.1 * smoothstep(3.7, 4.1, x)
	if _maze:
		# Flat (beams), just under the walls' top; higher over the wide rooms. (Over the light
		# wells a hole: _build_rock; their shafts are MazeDecor's.)
		if in_court(q):
			return MAZE_CEIL
		return MAZE_CEIL + 1.6 * smoothstep(2.6, 3.2, x)
	if _palace:
		# Smooth (plastered), springing from over the walls' top (upright walls: the vault met
		# them below it and the wall showed through in a jagged line).
		var ap := minf(x / 1.9, 1.0)
		return WALL_H + 0.62 + 1.4 * (1.0 - (1.0 - ap) * (1.0 - ap)) + 2.0 * smoothstep(1.9, 6.0, x)
	var a := minf(x / 1.7, 1.0)
	var arch := 1.3 * (1.0 - (1.0 - a) * (1.0 - a))
	var dome := 2.2 * smoothstep(1.7, 6.0, x)
	return WALL_H + arch + dome + _bumps.get_noise_2d(q.x * 1.3 + 40.0, q.y * 1.3) * 0.4 * smoothstep(0.0, 1.0, x)


## Floor, walls and vault as meshes (dirt floor, rock walls) with trimesh colliders for the
## walls and the vault (they stop the hero, the monsters and the camera); the floor is a plane.
func _build_rock() -> void:
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	var i := 0
	while i < _prims.size():
		var r := maxf(_prims[i + 4], _prims[i + 5]) + 2.0
		for j in [0, 2]:
			lo = Vector2(minf(lo.x, _prims[i + j] - r), minf(lo.y, _prims[i + j + 1] - r))
			hi = Vector2(maxf(hi.x, _prims[i + j] + r), maxf(hi.y, _prims[i + j + 1] + r))
		i += 6
	var nx := ceili((hi.x - lo.x) / CELL) + 1
	var nz := ceili((hi.y - lo.y) / CELL) + 1
	var d := PackedFloat32Array()
	d.resize(nx * nz)
	for z in nz:
		for x in nx:
			d[z * nx + x] = sdf(lo + Vector2(x, z) * CELL)
	var pt := func(x: int, z: int) -> Vector2: return lo + Vector2(x, z) * CELL
	# Floor and vault: height fields over the cells at the open space (and a little past the
	# walls, under and above them).
	var fl := SurfaceTool.new()
	fl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ce := SurfaceTool.new()
	ce.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in nz - 1:
		for x in nx - 1:
			var c := [z * nx + x, z * nx + x + 1, (z + 1) * nx + x + 1, (z + 1) * nx + x]
			# (Well past the walls: a small pillar of rock left by the noise had no vault over it,
			# and the camera rose through the hole.)
			if minf(minf(d[c[0]], d[c[1]]), minf(d[c[2]], d[c[3]])) > 3.0:
				continue
			var hole := _maze
			for k in 4:
				if hole and not in_court(pt.call([x, x + 1, x + 1, x][k], [z, z, z + 1, z + 1][k]), 0.3):
					hole = false
			var g := [Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x + 1, z + 1), Vector2i(x, z + 1)]
			var fv: Array[Vector3] = []
			var cv: Array[Vector3] = []
			for k in 4:
				var q: Vector2 = pt.call(g[k].x, g[k].y)
				fv.append(Vector3(q.x, _floor_y(q, d[c[k]]), q.y))
				cv.append(Vector3(q.x, _ceil_y(q, d[c[k]]), q.y))
			_quad(fl, fv, Vector3.UP)
			if not hole:                  # (under a light well's shaft: open)
				_quad(ce, cv, Vector3.DOWN)
	# Walls: the field's zero contour (marching squares), each piece raised into a strip of rows.
	var wl := SurfaceTool.new()
	wl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := {}
	var col := func(a: int, b: int) -> PackedVector3Array:
		# The wall column on the grid edge between points a and b (shared by both cells).
		var key := mini(a, b) * 4194304 + maxi(a, b)
		if columns.has(key):
			return columns[key]
		var ia := mini(a, b)
		var ib := maxi(a, b)
		var qa: Vector2 = pt.call(ia % nx, ia / nx)
		var qb: Vector2 = pt.call(ib % nx, ib / nx)
		var f := clampf(d[ia] / (d[ia] - d[ib]), 0.0, 1.0) if absf(d[ia] - d[ib]) > 1e-6 else 0.5
		var p := qa.lerp(qb, f)
		var gr := _grad(p)
		var out := PackedVector3Array()
		for row in ROWS + 1:
			var y := -0.3 + (_wall_h + 0.65) * float(row) / ROWS
			out.append(_wall_point(p, gr, y))
		columns[key] = out
		return out
	for z in nz - 1:
		for x in nx - 1:
			var c := [z * nx + x, z * nx + x + 1, (z + 1) * nx + x + 1, (z + 1) * nx + x]
			var code := 0
			for k in 4:
				if d[c[k]] < 0.0:
					code |= 1 << k
			if code == 0 or code == 15:
				continue
			# The cell's crossed edges (corner pairs), paired into contour pieces.
			var edges := []
			for k in 4:
				var a: int = c[k]
				var b: int = c[(k + 1) % 4]
				if (d[a] < 0.0) != (d[b] < 0.0):
					edges.append([a, b])
			if edges.size() == 4:
				# A saddle: by the cell's middle, either corners 1 and 3 are cut off (edges 0-1,
				# 2-3) or corners 0 and 2 (edges 3-0, 1-2).
				var mid := (d[c[0]] + d[c[1]] + d[c[2]] + d[c[3]]) * 0.25
				if (mid < 0.0) != (d[c[0]] < 0.0):
					edges = [edges[3], edges[0], edges[1], edges[2]]
			for e in range(0, edges.size(), 2):
				var ca: PackedVector3Array = col.call(edges[e][0], edges[e][1])
				var cb: PackedVector3Array = col.call(edges[e + 1][0], edges[e + 1][1])
				var mid2 := (Vector2(ca[0].x, ca[0].z) + Vector2(cb[0].x, cb[0].z)) * 0.5
				var inward := -_grad(mid2)
				for row in ROWS:
					_quad(wl, [ca[row], cb[row], cb[row + 1], ca[row + 1]], Vector3(inward.x, 0, inward.y))
	var floor_mesh := _finish(fl, "floor")
	var wall_mesh := _finish(wl, "wall")
	var ceil_mesh := _finish(ce, "ceiling")
	for m: ArrayMesh in [floor_mesh, wall_mesh, ceil_mesh]:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	for m: ArrayMesh in [wall_mesh, ceil_mesh]:
		var cs := CollisionShape3D.new()
		var shape := m.create_trimesh_shape()
		shape.backface_collision = true
		cs.shape = shape
		body.add_child(cs)
	var ground := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(hi.x - lo.x + 10.0, 1.0, hi.y - lo.y + 10.0)
	ground.shape = box
	ground.position = Vector3((lo.x + hi.x) * 0.5, -0.5, (lo.y + hi.y) * 0.5)
	body.add_child(ground)
	add_child(body)


## A quad as two triangles, wound so that its front faces `facing` (Godot: clockwise in front).
static func _quad(st: SurfaceTool, v: Array, facing: Vector3) -> void:
	for tri in [[v[0], v[1], v[2]], [v[0], v[2], v[3]]]:
		var a: Vector3 = tri[0]
		var b: Vector3 = tri[1]
		var c: Vector3 = tri[2]
		if (c - a).cross(b - a).dot(facing) < 0.0:
			var tmp := b
			b = c
			c = tmp
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)


func _finish(st: SurfaceTool, part: String) -> ArrayMesh:
	st.index()
	st.generate_normals()
	st.set_material(_material(part, _style))
	return st.commit()


## style: "" a dug cave, "crypt" (the Mausoleum's cut stone), "necro" (the Necropolis's basalt), "tomb" (the pyramid's painted
## sandstone), "tomb_out" (the same outside, at the entrance: no painted bands).
static func _material(part: String, style := "") -> ShaderMaterial:
	var key := part + "_" + style
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cave.gdshader")
	m.set_shader_parameter("rock_tex", load("res://assets/terrain/cliff.png"))
	m.set_shader_parameter("dirt_tex", load("res://assets/terrain/dirt.png"))
	m.set_shader_parameter("part", {"floor": 0, "wall": 1, "ceiling": 2}[part])
	m.set_shader_parameter("crypt", style == "crypt")
	m.set_shader_parameter("tomb", style.begins_with("tomb"))
	m.set_shader_parameter("ice", style == "ice")
	m.set_shader_parameter("necro", style == "necro")
	m.set_shader_parameter("palace", style.begins_with("palace"))
	m.set_shader_parameter("maze", style.begins_with("maze"))
	if style == "maze":
		for fi in FRESCO.size():
			if ResourceLoader.exists(FRESCO[fi]):
				m.set_shader_parameter("fresco%s_tex" % ("" if fi == 0 else str(fi + 1)), load(FRESCO[fi]))
				m.set_shader_parameter("has_fresco", true)
	m.set_shader_parameter("painted", not style.ends_with("_out"))
	if style == "palace" and ResourceLoader.exists(TILES):
		m.set_shader_parameter("tiles_tex", load(TILES))
		m.set_shader_parameter("has_tiles", true)
	if style.begins_with("tomb") and ResourceLoader.exists(FRIEZE):
		m.set_shader_parameter("frieze_tex", load(FRIEZE))
		m.set_shader_parameter("has_frieze", true)
	_mats[key] = m
	return m


## Light: torches along the walls (alternating sides every ~8 m, round the caves), the
## daylight at the start, and the camera's own environment (dark, warm, a little haze).
func _build_light() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.0, 0.0, 0.0)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var kd: Dictionary = KINDS.get(kind, KINDS.goblin_lair)
	_env.ambient_light_color = kd.get("ambient", Color(0.5, 0.42, 0.36))
	_env.ambient_light_energy = float(kd.get("ambient_energy", 0.1))
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_light_color = kd.get("fog", Color(0.03, 0.022, 0.016))
	_env.fog_density = 0.045
	_env.fog_sky_affect = 0.0
	_env.glow_enabled = true
	_env.glow_intensity = 0.5
	_env.glow_bloom = 0.05
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 0.95
	_env.adjustment_contrast = 1.08
	var side := 1.0
	for L in plan.get("lights", []):
		_wall_torch(L[0], L[1], MAZE_C * 0.5 + 0.5)
	for ti in plan.tunnels.size():
		if _maze and ti > 0 or _halls:
			break                        # (the Necropolis: NecroDecor lights its bays)
		var pts: Array = _densify(plan.tunnels[ti].pts)
		var gap := 7.0 if ti == 0 else 8.0
		var at := 4.0 if ti == 0 else 6.0       # (3 m in was still in the cave: a torch hung in the air)
		while at < pts.size() - 2:
			var q: Vector2 = pts[int(at)]
			var ahead: Vector2 = pts[mini(int(at) + 1, pts.size() - 1)] - q
			_wall_torch(q, Vector2(-ahead.y, ahead.x).normalized() * side)
			side = -side
			at += gap
	for ci in plan.caves.size():
		var c: Dictionary = plan.caves[ci]
		if c.get("court", false) or c.has("half"):
			continue                     # lit by the sky; the Necropolis's halls: NecroDecor's braziers
		var n := 4 if ci == 0 else 3
		for k in n:
			var a := TAU * (k + 0.5) / n + (0.3 if ci == 0 else 0.0)
			_wall_torch(c.c, Vector2(cos(a), sin(a)), float(c.r) + 2.0)
	_build_way_out()


## The way out at the start, where the hero came in (and leaves). A built dungeon's way ends in
## a wall at DOOR_Z with a doorway in it (the kind's shape: DOORS), a cave's tunnel just ends;
## behind the doorway, or right across the tunnel, a pane of daylight (the sky, the sunlit land
## outside), opaque and much bigger than the opening, so the doorway or the rock round it is its
## frame (a soft sprite floated in front of the tunnel's rounded end, rock all round it); beams
## of light falling in through it; the floor and the walls before it lit.
func _build_way_out() -> void:
	var at_mouth := Vector2(0, DOOR_Z)
	var d0 := sdf(at_mouth)
	# The tunnel's width and height where it ends (the field's: the noise moves the walls).
	var half := 0.0
	for s in [-1.0, 1.0]:
		var x := 0.0
		while x < 7.0 and sdf(Vector2(s * x, DOOR_Z)) < 0.0:
			x += 0.1
		half = maxf(half, x)
	var top := _ceil_y(at_mouth, d0)
	var open := Vector2(half * 2.0, top)        # the opening (a cave's: the tunnel's)
	var pane_z := DOOR_Z
	var light_at := Vector3(0, 2.4, 1.2)
	if door.size() > 0:
		var outline := _door_outline(String(door[0]), float(door[1]), float(door[2]))
		var widest := 0.0
		for v in outline:
			widest = maxf(widest, -v.x)
		open = Vector2(widest * 2.0, outline[outline.size() - 1].y)
		_build_door(outline, half + 1.5, top + 0.6)
		pane_z = DOOR_Z + DOOR_DEPTH - 0.01       # (just inside the reveals: no gap round it)
		# In the doorway: it lights the floor, the walls and the reveals before it, not the
		# door's wall (that faces away from it, dark against the light).
		light_at = Vector3(0, minf(2.4, open.y - 0.5), DOOR_Z + DOOR_DEPTH * 0.5)
	var day := MeshInstance3D.new()
	var q := QuadMesh.new()
	var pane := Vector2(open.x + 5.0, open.y + 3.0)
	q.size = pane
	q.center_offset = Vector3(0, pane.y * 0.5 - 1.0, 0)     # (from 1 m under the floor up)
	day.mesh = q
	var dm := ShaderMaterial.new()
	dm.shader = load("res://shaders/daylight.gdshader")
	dm.set_shader_parameter("open_size", open)
	# The zone outside, blurred, in the glow (tools/dungeon_outside.sh makes the pictures).
	var outside_pic := "res://assets/dungeon/outside_%s.png" % (zone.type if zone else "grassland")
	if ResourceLoader.exists(outside_pic):
		dm.set_shader_parameter("outside_tex", load(outside_pic))
		dm.set_shader_parameter("has_outside", 1.0)
	day.material_override = dm
	day.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	day.position = Vector3(0, 0, pane_z)
	day.rotation.y = PI                  # facing -Z, into the lair
	add_child(day)
	# The beams: from high in the opening down onto the floor some 5 m in.
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/light_beam.gdshader")
	bm.set_shader_parameter("against", 1.0)
	var k := clampf(open.x * 0.5 / ENTRY_R, 0.5, 1.0)
	var beam_y := clampf(open.y * 0.65, 2.2, 3.6)
	for b in [[-0.9, -0.6, 1.0], [0.3, 0.4, 1.3], [1.1, 1.3, 0.8]]:
		var top_at := Vector3(float(b[0]) * k, beam_y, pane_z - 0.15)
		var end := Vector3(float(b[1]), 0.05, DOOR_Z - 5.2)
		var y := (top_at - end).normalized()
		var x1 := (Vector3.RIGHT - y * y.dot(Vector3.RIGHT)).normalized()
		for x: Vector3 in [x1, y.cross(x1)]:
			var beam := MeshInstance3D.new()
			var bq := QuadMesh.new()
			bq.size = Vector2(float(b[2]) * k, top_at.distance_to(end))
			beam.mesh = bq
			beam.material_override = bm
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			beam.transform = Transform3D(Basis(x, y, x.cross(y)), (top_at + end) * 0.5)
			add_child(beam)
	var dl := OmniLight3D.new()
	dl.light_color = Color(0.86, 0.9, 1.0)
	dl.light_energy = 3.6
	dl.omni_range = 13.0
	dl.position = light_at
	add_child(dl)
	if door.size() > 0:
		# The daylight thrown back off the floor onto the doorway's wall (without it the wall
		# stood black round the light, its stones lost: the Mausoleum's, the Necropolis's).
		var fill := OmniLight3D.new()
		fill.light_color = Color(0.86, 0.9, 1.0)
		fill.light_energy = 0.9
		fill.omni_range = 6.0
		fill.position = Vector3(0, 2.0, DOOR_Z - 1.8)
		add_child(fill)
	# An unseen wall in front of the light: leaving is refused in combat, and the hero then
	# walked through the glow into the rock behind it. (The zone border's layer: it stops the
	# hero and the monsters, not the camera.)
	var gate := StaticBody3D.new()
	gate.collision_layer = Terrain.BORDER_LAYER
	gate.collision_mask = 0
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(9.0, 6.0, 0.4)
	gs.shape = gb
	gate.add_child(gs)
	gate.position = Vector3(0, 2.5, 2.1)
	add_child(gate)
	if OS.get_cmdline_user_args().has("--dungeon"):
		print("WAY OUT %s: tunnel %.1f wide, %.1f high; opening %.1f x %.1f, daylight at z %.2f" % [kind, half * 2.0, top, open.x, open.y, pane_z])      # test


## The doorway's left half (x <= 0) in the wall across the way's end: from its jamb's foot
## (under the floor) up to its top in the middle. shape: DOORS.
static func _door_outline(shape: String, w: float, spring: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(-w, -0.3), Vector2(-w, spring)])
	match shape:
		"pointed":
			# Each side an arc round a centre on the far side of the middle (0.3 w past it):
			# they meet in a point 1.26 w over the spring.
			var c := Vector2(0.3 * w, spring)
			var r := 1.3 * w
			var a1 := acos(-c.x / r)
			for i in range(1, 11):
				var a := lerpf(PI, a1, i / 10.0)
				out.append(c + Vector2(cos(a), sin(a)) * r)
		"horseshoe":
			# A circle a little wider than the jambs, its middle over their tops: the arch swells
			# out past them before it closes.
			var r := 1.15 * w
			var cy := spring + sqrt(r * r - w * w)
			var a0 := atan2(spring - cy, -w) + TAU
			for i in range(1, 15):
				var a := lerpf(a0, PI * 0.5, i / 14.0)
				out.append(Vector2(r * cos(a), cy + r * sin(a)))
		_:
			out.append(Vector2(0, spring))          # "flat": under a lintel
	return out


## The wall across the way's end (the walls' own stone, DOOR_DEPTH thick, half_w to each side
## and up to `height`, into the rock all round) with the doorway through it (`left`: its left
## half, _door_outline). Only its front and the doorway's sides (no one sees its back: the
## daylight fills the doorway behind them, and the camera stays in front: behind_door).
func _build_door(left: PackedVector2Array, half_w: float, height: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z0 := DOOR_Z
	var z1 := DOOR_Z + DOOR_DEPTH
	var front := Vector3(0, 0, -1)
	# The front, a half at a time (each a simple polygon: no hole): round the half's outer edge,
	# down the doorway's side.
	var poly := PackedVector2Array([Vector2(-half_w, -0.3), Vector2(-half_w, height), Vector2(0, height)])
	for i in range(left.size() - 1, -1, -1):
		poly.append(left[i])
	var tris := Geometry2D.triangulate_polygon(poly)
	for s in [-1.0, 1.0]:
		for t in range(0, tris.size(), 3):
			var v: Array[Vector3] = []
			for j in 3:
				var p := poly[tris[t + j]]
				v.append(Vector3(p.x * s, p.y, z0))
			_tri(st, v, [front, front, front], front)
	# The doorway's sides: the whole outline (the right half mirrored), each piece facing into
	# the opening; smooth round an arch, sharp at the corners.
	var full := left.duplicate()
	for i in range(left.size() - 2, -1, -1):
		full.append(Vector2(-left[i].x, left[i].y))
	var normals: Array[Vector2] = []
	for i in full.size() - 1:
		var e := (full[i + 1] - full[i]).normalized()
		normals.append(Vector2(e.y, -e.x))          # (going round clockwise: inside on the right)
	for i in normals.size():
		var n := normals[i]
		var na := n
		var nb := n
		if i > 0 and normals[i - 1].dot(n) > 0.9:
			na = (normals[i - 1] + n).normalized()
		if i < normals.size() - 1 and normals[i + 1].dot(n) > 0.9:
			nb = (normals[i + 1] + n).normalized()
		var a := full[i]
		var b := full[i + 1]
		var n3 := Vector3(n.x, n.y, 0)
		var na3 := Vector3(na.x, na.y, 0)
		var nb3 := Vector3(nb.x, nb.y, 0)
		_tri(st, [Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1)], [na3, nb3, nb3], n3)
		_tri(st, [Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1)], [na3, nb3, na3], n3)
	st.set_material(_material("wall", _style))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	add_child(mi)


## A triangle with its normals, wound so that its front faces `facing`.
static func _tri(st: SurfaceTool, v: Array, n: Array, facing: Vector3) -> void:
	var order := [0, 1, 2]
	if (v[2] - v[0]).cross(v[1] - v[0]).dot(facing) < 0.0:
		order = [0, 2, 1]
	for j in order:
		st.set_normal(n[j])
		st.add_vertex(v[j])


## Whether the camera at local point l would be behind the doorway's wall (Player._camera_room
## keeps it in front: from behind, the doorway's sides stood in the air). A cave has no wall
## there, its daylight is one-sided: the camera may go round behind it.
func behind_door(l: Vector3) -> bool:
	return door.size() > 0 and l.z > DOOR_Z - 0.4 and l.z < DOOR_Z + 4.0 and absf(l.x) < 5.0


## A torch on the wall: from `c` along `dir` to the wall, at 2 m height.
func _wall_torch(c: Vector2, dir: Vector2, reach := 5.0) -> void:
	var p := c
	var found := false
	for k in int(reach / 0.15):           # no wall within reach (an opening): no torch
		if sdf(p + dir * 0.15) > 0.0:
			found = true
			break
		p += dir * 0.15
	if not found:
		return
	var g := _grad(p)
	var w := _wall_point(p, g, 2.0)
	var kd: Dictionary = KINDS.get(kind, KINDS.goblin_lair)
	var t := DungeonEntrance.torch(9.5, kd.get("light", Color(1.0, 0.72, 0.45)), kd.get("flame", []))
	add_child(t)
	t.position = w - Vector3(g.x, 0, g.y) * DungeonEntrance.WALL_GAP       # (its bracket reaches back to w)
	t.rotation.y = atan2(-g.x, -g.y)       # +Z of the torch out of the wall, into the cave
	torches.append(t)


## The hub's campfire and crates, boulders by the walls, bones and crates in the boss chambers.
func _build_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_of(zone, index, round), "props"])
	var hub: Vector2 = plan.caves[0].c
	if _tomb:
		_build_tomb_props(rng)
		return
	if _ice or _palace or _maze:
		var deco: CryptDecor = IceDecor.new() if _ice else (PalaceDecor.new() if _palace else MazeDecor.new())
		add_child(deco)
		deco.build(self, rng)
		hall_decor = deco
		if OS.get_cmdline_user_args().has("--dungeon"):
			print("DECOR %s: %d pieces" % [kind, deco.facades])      # test
		return
	if _stone:
		_build_crypt_props(rng)
		return
	var fire := _prop("campfire", Vector3(hub.x, 0, hub.y), 1.3, rng.randf() * TAU)
	if fire:
		var f := DungeonEntrance.flames(1.2)
		f.position.y = 0.15
		fire.get_parent().add_child(f)
		f.position = Vector3(hub.x, 0.15, hub.y)
		var fl := OmniLight3D.new()
		fl.light_color = Color(1.0, 0.66, 0.38)
		fl.light_energy = 2.4
		fl.omni_range = 12.0
		fl.position = Vector3(hub.x, 1.0, hub.y)
		add_child(fl)
		torches.append(fl)
	for ci in plan.caves.size():
		var c: Dictionary = plan.caves[ci]
		if c.get("library", false):
			continue                     # (the bookshelf's: BookShelf)
		for k in (4 if ci == 0 else 2):
			var a := rng.randf() * TAU
			var p := _near_wall(c.c, Vector2(cos(a), sin(a)), 0.9)
			var cr := _prop("crate", Vector3(p.x, 0, p.y), rng.randf_range(0.75, 1.0), rng.randf() * TAU)
			if cr:
				Placement.add_box_collision(cr)
	for ti in range(1, plan.tunnels.size()):
		var pts: Array = _densify(plan.tunnels[ti].pts)
		var at := rng.randf_range(3.0, 7.0)
		while at < pts.size() - 1:
			var q: Vector2 = pts[int(at)]
			var ahead: Vector2 = pts[mini(int(at) + 1, pts.size() - 1)] - q
			var s := Vector2(-ahead.y, ahead.x).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
			var p := _near_wall(q, s, 0.2)
			_prop("boulder", Vector3(p.x, -0.3, p.y), rng.randf_range(1.2, 2.2), rng.randf() * TAU, true)
			at += rng.randf_range(6.0, 11.0)


## The crypt's: a green fire in a stone brazier in the hall; the dead in the walls round it
## (CryptDecor).
func _build_crypt_props(rng: RandomNumberGenerator) -> void:
	var kd: Dictionary = KINDS[kind]
	var hub: Vector2 = plan.caves[0].c
	if _halls:
		var nd := NecroDecor.new()       # (its own braziers, colonnades, statues, the throne)
		add_child(nd)
		nd.build(self, rng)
		decor = nd
		if OS.get_cmdline_user_args().has("--dungeon"):
			print("NECRO %d pieces, %d skulls, %d bones" % [nd.facades, nd._skulls.size(), nd._bones.size()])      # test
		return
	var block := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.2, 0.7, 1.2)
	block.mesh = bm
	block.material_override = _material("wall", _style)
	block.position = Vector3(hub.x, 0.35, hub.y)
	add_child(block)
	var f := DungeonEntrance.flames(1.1, kd.flame)
	f.position = Vector3(hub.x, 0.75, hub.y)
	add_child(f)
	var fl := OmniLight3D.new()
	fl.light_color = kd.light
	fl.light_energy = 2.2
	fl.omni_range = 12.0
	fl.position = Vector3(hub.x, 1.6, hub.y)
	add_child(fl)
	torches.append(fl)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bm.size
	cs.shape = bs
	body.add_child(cs)
	body.position = block.position
	add_child(body)
	# The dead in the walls: niches with coffins and skulls, crosses, gravestones (CryptDecor).
	var deco: CryptDecor = NecroDecor.new() if kind == "necropolis" else CryptDecor.new()
	add_child(deco)
	deco.build(self, rng)
	decor = deco
	if OS.get_cmdline_user_args().has("--dungeon"):
		print("CRYPT %d facades, %d skulls, %d bones" % [deco.facades, deco._skulls.size(), deco._bones.size()])      # test


## The tomb's: a fire in a bronze brazier in the hall, columns round it, the painted dead in the
## walls (TombDecor).
func _build_tomb_props(rng: RandomNumberGenerator) -> void:
	var deco := TombDecor.new()
	add_child(deco)
	deco.build(self, rng)
	tomb_decor = deco
	if OS.get_cmdline_user_args().has("--dungeon"):
		print("TOMB %d niches, %d props" % [deco.facades, deco.props])      # test


## Whether a local point is within a light well (the Labyrinth's courts), `grow` m past its wall.
func in_court(q: Vector2, grow := 0.0) -> bool:
	for c in plan.get("courts", []):
		if q.distance_to(c.c) < float(c.r) + grow:
			return true
	return false


## Whether a world point is on the Frozen Halls' slippery ice (Player: sliding).
func on_ice(at: Vector3) -> bool:
	if not _ice or hall_decor == null:
		return false
	var l := to_local(at)
	return (hall_decor as IceDecor).slippery(Vector2(l.x, l.z))


## From c along dir up to `keep` m short of the wall.
func _near_wall(c: Vector2, dir: Vector2, keep: float) -> Vector2:
	var p := c
	for k in 80:
		if sdf(p + dir * (0.15 + keep)) > 0.0:
			break
		p += dir * 0.15
	return p


func _prop(name: String, pos: Vector3, size: float, yaw: float, nature := false, by_height := false) -> Node3D:
	var path := ("res://assets/nature/%s.glb" if nature else "res://assets/props/%s.glb") % name
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = load(path).instantiate()
	add_child(n)
	var box := Placement._aabb(n)
	var s := size / maxf(box.size.y if by_height else maxf(box.size.x, box.size.z), 0.001)
	n.scale = Vector3.ONE * s
	n.rotation.y = yaw
	var c := box.get_center()
	var off := Basis(Vector3.UP, yaw) * Vector3(-c.x * s, 0, -c.z * s)
	n.position = Vector3(pos.x + off.x, pos.y - box.position.y * s, pos.z + off.z)
	return n


## Monsters: groups of 1-2 every ~10 m along the tunnels (at least GROUP_GAP apart) and one in
## the hub, all of champion strength, levels 5d..5d+1; a named boss in each boss chamber (5d+2) with his chest
## behind him, locked until he dies. Bosses killed this round stay dead (Quests.lairs).
const GROUP_GAP := 14.0           ## m at least between two groups' spots (Enemy.SOCIAL pulls within 10)
const LAIR_CLEAR := 3.0           ## m round a boss chamber where no group stands (patrols may walk in, _patrol_out)
const ENTRY_QUIET := 30.0         ## m round the way in where only the hub's group stands (or walks)


## Whether q (the dungeon's plane) lies in a boss chamber, or within `m` m of it.
func in_lair(q: Vector2, m := 0.0) -> bool:
	for c: Dictionary in plan.bosses:
		var d: Vector2 = q - (c.c as Vector2)
		if c.has("half"):
			var dir: Vector2 = c.dir
			if absf(d.dot(dir)) < float(c.half.y) + m and absf(d.cross(dir)) < float(c.half.x) + m:
				return true
		elif d.length() < float(c.r) + m:
			return true
	return false


## Where the groups stand: [[spot, the way on along its tunnel]...], the hub's first.
func group_spots(rng: RandomNumberGenerator) -> Array:
	var spots: Array = [[plan.caves[0].c + Vector2(rng.randf_range(-2, 2), rng.randf_range(-3.5, -2)), Vector2(0, 1)]]
	if plan.has("mob_spots"):
		spots = plan.mob_spots.duplicate()
	for ti in range(1, plan.tunnels.size() if not plan.has("mob_spots") else 0):
		var pts: Array = _densify(plan.tunnels[ti].pts)
		var at := rng.randf_range(9.0, 11.0)          # (nearer, they joined the hub's fight)
		while at < pts.size() - 3:
			var end := in_lair(pts[int(at)], LAIR_CLEAR)
			while at > 1.0 and in_lair(pts[int(at)], LAIR_CLEAR):
				at -= 1.0                        # (back out of the boss's chamber: he is alone in it)
			var q: Vector2 = pts[int(at)]
			var ahead: Vector2 = (pts[mini(int(at) + 1, pts.size() - 1)] - q).normalized()
			spots.append([q, ahead])
			if end:
				if OS.get_cmdline_user_args().has("--dungeon"):
					print("LAIR: a group moved out of a boss chamber")      # test (--dungeon)
				break
			at += rng.randf_range(10.0, 13.0)
	# The dead-end grottos: a group in each (keeping what it found there).
	for c in plan.get("sides", []):
		if c.get("grotto", false):
			spots.append([c.c, -(c.dir as Vector2)])
	if plan.has("library"):
		spots.append([plan.library.c, -(plan.library.dir as Vector2)])      # (guarding the books)
	spots = spots.slice(0, 1) + spots.slice(1).filter(func(sp): return not in_lair(sp[0], LAIR_CLEAR))
	# Room between the groups: none within GROUP_GAP of another in the open (where tunnels leave
	# a cave their first spots came close, and a pull brought 4-5 at once), so a pull brings one
	# group; behind a wall (the maze's next corridor) they don't hear it (Enemy._social_peers).
	var kept: Array = []
	for sp in spots:
		if kept.all(func(o): return (o[0] as Vector2).distance_to(sp[0]) >= GROUP_GAP or not _open2(o[0], sp[0])):
			kept.append(sp)
	# The way in stays quiet: only the hub's group within ENTRY_QUIET of where the hero comes in
	# (in the Pyramid Tomb three groups stood 20-26 m off and came at him together).
	# (Filters the spaced-out spots: rebuilt from all of them, 0.32 spawned every spot, packed.)
	var way_in := Vector2(SPAWN.x, SPAWN.z)
	spots = []
	for si in kept.size():
		if si == 0 or (kept[si][0] as Vector2).distance_to(way_in) >= ENTRY_QUIET:
			spots.append(kept[si])
	return spots


func _build_monsters() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_of(zone, index, round), "monsters"])
	var info: Dictionary = KINDS[kind]
	var spots := group_spots(rng)
	if OS.get_cmdline_user_args().has("--dungeon"):
		var close := INF
		for a in spots.size():
			for b in range(a + 1, spots.size()):
				if _open2(spots[a][0], spots[b][0]):
					close = minf(close, (spots[a][0] as Vector2).distance_to(spots[b][0]))
		print("LAIRS: %d groups in or by a boss chamber" % spots.filter(func(sp): return in_lair(sp[0], LAIR_CLEAR - 0.01)).size())
		print("GROUPS %d, closest in the open %.1f m" % [spots.size(), close])      # test (--dungeon)
	if OS.get_cmdline_user_args().has("--dungeon-bosses"):
		spots.clear()                    # test: only the bosses
	for sp in spots:
		var r := rng.randf()
		var n := 1 if r < 0.5 else 2          # (threes were too many at champion strength)
		var members: Array[Enemy] = []
		var across := Vector2(-sp[1].y, sp[1].x)
		for m in n:
			var k := _pick(info.mobs, rng)
			var ua := OS.get_cmdline_user_args()
			if ua.has("--dungeon-mob"):
				k = ua[ua.find("--dungeon-mob") + 1]       # test: all monsters of one kind
			var off: Vector2 = across * (float(m) - (n - 1) * 0.5) * 1.6 + sp[1] * rng.randf_range(-0.6, 0.6)
			var q: Vector2 = sp[0] + off
			members.append(_spawn(k, level + rng.randi_range(0, 1), q, "", "", "champion", rng))
		for e in members:
			e.group = members
		_patrol_out(members, sp)
	var dead: Array = World.player.quests.lair_dead(Quests.key_of(zone.cell), round) if World.player else []
	# Names and titles drawn without repeats (a lair had two bosses "the Fat").
	var names: Array = info.boss_names.duplicate()
	var titles: Array = info.boss_titles.duplicate()
	var king_at := king_index()
	for bi in plan.bosses.size():
		var c: Dictionary = plan.bosses[bi]
		var dir: Vector2 = c.dir
		var name := "%s %s" % [names.pop_at(rng.randi() % names.size()), titles.pop_at(rng.randi() % titles.size())]
		var mod: String = MODIFIERS[rng.randi() % MODIFIERS.size()]
		var bk := boss_kind(bi, rng)
		var own: Array = info.get("boss_titles_of", {}).get(bk, [])
		if not own.is_empty():
			name = "%s %s" % [name.get_slice(" ", 0), own[rng.randi() % own.size()]]
		if bi == king_at:
			name = "%s %s" % [info.king_names[rng.randi() % info.king_names.size()], info.king_titles[rng.randi() % info.king_titles.size()]]
		if OS.get_cmdline_user_args().has("--dungeon"):
			print("BOSS %d: %s (%s, %s)" % [bi, name, mod, bk])      # test (--dungeon)
		var boss: Enemy = null
		if not dead.has(bi) and not OS.get_cmdline_user_args().has("--dungeon-empty"):      # (test: no bosses either)
			boss = _spawn(bk, level + 2, c.c, name, mod, "boss", rng)
			boss.rotation.y = atan2(dir.x, dir.y)        # facing back down the tunnel (-Z forward)
			var g: Array[Enemy] = [boss]
			boss.group = g
			boss.set_meta("boss_index", bi)
		bosses.append(boss)
		var ch := Chest.new()
		ch.setup("lair:%s:%d:%d:%d" % [Quests.key_of(zone.cell), index, round, bi], level + 2, null)
		ch.rich = true
		if boss:
			ch.locked_by = boss
		var cp: Vector2 = c.get("chest", c.c + dir * (float(c.r) - 2.3))
		ch.position = Vector3(cp.x, 0, cp.y)
		ch.rotation.y = atan2(-dir.x, -dir.y)            # its front (+Z) toward the tunnel
		add_child(ch)
		chests.append(ch)
	if king_at >= 0 and bosses[king_at] != null and not OS.get_cmdline_user_args().has("--no-ward"):     # (test: unwarded, for pictures)
		_ward_king(bosses[king_at])
	# Now and then a chest at the back of a dead-end grotto (not locked: its group guards it).
	var sides: Array = plan.get("sides", [])
	for si in sides.size():
		var c: Dictionary = sides[si]
		if not c.get("grotto", false) or rng.randf() > 0.5:
			continue
		var dir: Vector2 = c.dir
		var ch := Chest.new()
		ch.setup("lair:%s:%d:%d:g%d" % [Quests.key_of(zone.cell), index, round, si], level, null)
		var cp: Vector2 = c.c + dir * (float(c.r) - 1.8)
		ch.position = Vector3(cp.x, 0, cp.y)
		ch.rotation.y = atan2(-dir.x, -dir.y)
		add_child(ch)
		chests.append(ch)


## The library's bookshelf against its back wall, its front toward the way in (BookShelf).
var shelf: BookShelf


func _build_library() -> void:
	if not plan.has("library"):
		return
	var c: Dictionary = plan.library
	var dir: Vector2 = c.dir
	var q := _near_wall(c.c, dir, 0.45 if _halls or _stone else 0.8)
	shelf = BookShelf.new()
	var key := "%s:%d:%d" % [Quests.key_of(zone.cell), index, round]
	var taken: bool = World.player != null and World.player.quests.book_taken(key)
	shelf.setup(key, BookShelf.title_of(seed_of(zone, index, round)), level + 2, taken)
	shelf.position = Vector3(q.x, _floor_y(q, sdf(q)), q.y)
	shelf.rotation.y = atan2(-dir.x, -dir.y)            # its front (+Z) toward the way in
	add_child(shelf)
	if OS.get_cmdline_user_args().has("--dungeon"):
		print("LIBRARY at %s (shelf %s), \"%s\"%s" % [c.c, q, shelf.book_title, " (taken)" if taken else ""])      # test


## The Undead King's ward: while any of his servants (the other bosses) lives he takes no
## harm, a pale green shell round him; it breaks when the last of them falls.
const WARD_COLOR := Color(0.55, 1.0, 0.45)


func _ward_king(king: Enemy) -> void:
	var guards := bosses.filter(func(b): return b != null and b != king and not b.stats.dead)
	if guards.is_empty():
		return
	king.stats.immune_until = 1e12
	var shell := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.9
	sm.height = 4.2
	shell.mesh = sm
	shell.position.y = 1.9
	shell.material_override = _ward_material()
	shell.name = "Ward"
	king.add_child(shell)
	king.set_meta("ward", shell)
	for g: Enemy in guards:
		g.stats.died.connect(func(_k): _ward_check(king), CONNECT_ONE_SHOT)


static var _ward_mat: ShaderMaterial


## The ward's shell: clear in the middle, glowing at its rim, slowly rippling.
static func _ward_material() -> ShaderMaterial:
	if _ward_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec3 color : source_color;
void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float ripple = 0.75 + 0.25 * sin(UV.y * 40.0 - TIME * 2.0 + sin(UV.x * 25.0 + TIME) * 1.5);
	ALBEDO = color;
	ALPHA = clamp(pow(rim, 2.5) * 0.9 * ripple + 0.03, 0.0, 1.0);
}
"""
		_ward_mat = ShaderMaterial.new()
		_ward_mat.shader = sh
		_ward_mat.set_shader_parameter("color", WARD_COLOR)
	return _ward_mat


func _ward_check(king: Enemy) -> void:
	if not is_instance_valid(king) or king.stats.dead:
		return
	var left := bosses.filter(func(b): return b != null and b != king and not b.stats.dead).size()
	if World.player == null:
		return
	if left > 0:
		World.player.message.emit("%s's ward weakens: %d of his servants still bind%s it." % [king.stats.display_name, left, "" if left > 1 else "s"])
		return
	king.stats.immune_until = 0.0
	if king.has_meta("ward"):
		(king.get_meta("ward") as Node).queue_free()
	World.player.message.emit("The ward round %s breaks!" % king.stats.display_name)


## A group near a boss chamber (within its radius + PATROL_NEAR) patrols out of it: back and
## forth to a spot PATROL_OUT m down the way it came (toward the hub), so it can be pulled out
## there without the boss.
const PATROL_NEAR := 12.0
const PATROL_OUT := 11.0


func _patrol_out(members: Array, sp: Array) -> void:
	var q: Vector2 = sp[0]
	var near := false
	for c: Dictionary in plan.bosses:
		if (c.c as Vector2).distance_to(q) < float(c.r) + PATROL_NEAR:
			near = true
	if not near:
		return
	var ahead: Vector2 = sp[1]
	# Away from the nearest chamber: the way along the spot's direction that leads off from it.
	var nearest: Vector2 = plan.bosses[0].c
	for c: Dictionary in plan.bosses:
		if (c.c as Vector2).distance_to(q) < nearest.distance_to(q):
			nearest = c.c
	var away := -ahead if (q + ahead).distance_to(nearest) < q.distance_to(nearest) else ahead
	for d in [PATROL_OUT, PATROL_OUT * 0.7]:
		var to: Vector2 = q + away * d
		if sdf(to) < -1.2 and _open2(q, to) and to.distance_to(nearest) > q.distance_to(nearest) \
				and to.distance_to(Vector2(SPAWN.x, SPAWN.z)) >= ENTRY_QUIET:
			for e: Enemy in members:
				var off := Vector2(e.position.x, e.position.z) - q
				var end := to + off
				if sdf(end) > -0.8:
					end = to
				e.patrol = [e.home, to_global(Vector3(end.x, 0.05, end.y))]
			return


static func _pick(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var r := rng.randf()
	for k in weights:
		r -= float(weights[k])
		if r <= 0.0:
			return k
	return weights.keys()[0]


func _spawn(k: String, lvl: int, q: Vector2, champion_name: String, mod: String, rank: String, rng: RandomNumberGenerator) -> Enemy:
	var e := Enemy.new()
	var local := Vector3(q.x, 0.05, q.y)
	e.setup(k, lvl, to_global(local), champion_name, mod, rank)
	e.no_respawn = true
	e.prepare()
	add_child(e)
	e.position = local
	e.home = to_global(local)
	e.rotation.y = rng.randf() * TAU
	enemies.append(e)
	return e


# --- going in and out -----------------------------------------------------------------------

## The hero walked into a zone's dungeon entrance: fade out, build the inside, put him in it.
static func enter(z: Zone, i: int) -> void:
	if _busy or World.dungeon != null or World.player == null:
		return
	_busy = true
	var d := Dungeon.new()
	d.setup(z, i)
	d._enter()


func _enter() -> void:
	var p := World.player
	var fade := await _fade(true)
	World.root.add_child(self)
	global_position = Vector3(outside.x, DEPTH, outside.z)
	build()
	World.dungeon = self
	_outdoor_enemies = World.enemies
	World.enemies = enemies
	World.zones.process_mode = Node.PROCESS_MODE_DISABLED
	World.zones.visible = false
	if Clutter.instance:
		Clutter.instance.visible = false
		Clutter.instance.process_mode = Node.PROCESS_MODE_DISABLED
	if DayNight.instance:
		DayNight.instance.set_indoor(true)
	p.camera.environment = _env
	if p.camp:
		p.break_camp()
	p.set_target(null)
	p.global_position = to_global(SPAWN)
	p.velocity = Vector3.ZERO
	p.rotation.y = 0.0
	p.cam_yaw = 0.0
	var hud = World.root.get("hud")
	if hud:
		hud.show_zone(title(kind), "Dungeon — monsters of level %d–%d, %d boss%s" % [level, level + 2, plan.bosses.size(), "" if plan.bosses.size() == 1 else "es"])
	if _maze:
		p.message.emit("You tie a red thread to the doorpost and let it run out behind you.")
	for q in p.quests.sync_lair(zone, index, plan.bosses.size()):
		p.message.emit("%s: complete! Ready to turn in." % q.title)
	p.quests_changed.emit()
	p.saved_point.emit()
	await _unfade(fade)
	_busy = false


## Out again (walking into the daylight): fade, back in front of the entrance.
func leave() -> void:
	if _leaving or _busy:
		return
	_leaving = true
	_busy = true
	var fade := await _fade(true)
	_restore(true)
	await _unfade(fade)
	# (Freed only now: freed in _restore, this coroutine died with it before clearing _busy, and
	# the entrance never let the hero in again.)
	_busy = false
	queue_free()


## The world back as it was; with `teleport` the hero in front of the entrance (dying inside
## he wakes at his checkpoint instead: Player._respawn).
func _restore(teleport: bool) -> void:
	var p := World.player
	World.dungeon = null
	World.enemies = _outdoor_enemies
	World.zones.process_mode = Node.PROCESS_MODE_INHERIT
	World.zones.visible = true
	if Clutter.instance:
		Clutter.instance.visible = true
		Clutter.instance.process_mode = Node.PROCESS_MODE_INHERIT
	if DayNight.instance:
		DayNight.instance.set_indoor(false)
	if p:
		p.camera.environment = null
		p.set_target(null)
		if teleport:
			p.global_position = Vector3(outside.x, World.height_at(outside.x, outside.z) + 0.3, outside.z)
			p.velocity = Vector3.ZERO
			p.rotation.y = outside_yaw
			p.cam_yaw = 0.0
			p.saved_point.emit()
	var hud = World.root.get("hud")
	if hud and zone:
		hud.show_zone(zone.zone_name, zone.subtitle())
	# Out of play until it is freed (its monsters would see the hero far above: distances are
	# measured flat).
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


## Dying inside: out without the walk (Player._respawn puts the hero at his checkpoint).
func leave_now() -> void:
	_leaving = true
	_restore(false)
	_busy = false
	queue_free()


static func _fade(_out: bool) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 90
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, 0)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(r)
	World.root.add_child(layer)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 1.0, 0.35)
	await tw.finished
	await World.root.get_tree().process_frame
	return layer


static func _unfade(layer: CanvasLayer) -> void:
	await World.root.get_tree().process_frame
	var r := layer.get_child(0) as ColorRect
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, 0.5)
	await tw.finished
	layer.queue_free()


func _physics_process(_dt: float) -> void:
	var p := World.player
	if p == null or World.dungeon != self or _leaving:
		return
	var l := to_local(p.global_position)
	if _maze and Combatant.now() > _seen_at:
		_seen_at = Combatant.now() + 0.2
		for i in plan.nodes.size():
			var nq: Vector2 = plan.nodes[i]
			if not seen.has(i) and Vector2(l.x - nq.x, l.z - nq.y).length() < _node_reach[i]:
				seen[i] = true
	# Fell out somehow (a gap in the rock): back to the start.
	if l.y < -6.0:
		p.global_position = to_global(SPAWN)
		p.velocity = Vector3.ZERO
	if l.z > EXIT_Z and absf(l.x) < 3.5 and not p.stats.dead:
		if p.stats.in_combat():
			if Combatant.now() > _exit_hint:
				_exit_hint = Combatant.now() + 3.0
				p.message.emit("You can't leave while in combat")
		else:
			leave()


## A boss died: counts for the lair quest (Quests.lairs; returns the quests now complete),
## unlocks his chest.
func boss_killed(e: Enemy) -> Array:
	var bi := int(e.get_meta("boss_index", -1))
	if bi < 0:
		return []
	World.player.message.emit("%s is slain! His treasure chest is open." % e.champion)
	return World.player.quests.lair_boss(zone, bi, round, plan.bosses.size())


## The minimap inside: the tunnels and caves, the daylight, chests, monsters.
func minimap_shapes() -> Dictionary:
	return {"tunnels": plan.tunnels, "caves": plan.caves}
