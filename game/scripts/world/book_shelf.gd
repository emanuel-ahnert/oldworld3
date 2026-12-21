class_name BookShelf
extends Node3D
## A little bookshelf in a dungeon's library (Dungeon: now and then a room more for it). Built of
## boxes: the boards, rows of old books, a candle on top. One book stands out a little, its gilt
## glowing faintly: the hero takes it on coming close (Player.take_book) and is left wondering
## who'd want it; a town's wizard does (Player.hand_in_book). Its front is +Z.

const W := 1.3                    ## m: the shelf's width, height, depth
const H := 1.6
const D := 0.38
const BOARD := 0.05
const REACH := 2.6                ## m: this close, the hero takes the book

## Its titles, made of two halves (title_of).
const OPENINGS := [
	"On the Binding of", "A Treatise upon", "The Lesser Keys of", "Meditations on", "A Grammar of",
	"Concerning", "The Book of", "Notes on", "The Secret Names of", "A Short History of",
	"Twelve Lectures on", "The Mirror of",
]
const SUBJECTS := [
	"Shades", "the Seventh Star", "Wandering Fires", "Bone and Ash", "the Drowned Moon",
	"Salt and Silver", "the Unquiet Dead", "the Old Tongues", "Ember Spirits", "the Grey Hours",
	"Lost Sigils", "the Winter Court", "Mirrors", "the Sleeping Mountain",
]

var key := ""                     ## "x,z:dungeon:round": which shelf (Quests.books)
var book_title := ""
var level := 1                    ## the quest's (its reward)
var taken := false
var _book: MeshInstance3D


## The book's title for a dungeon's layout seed.
static func title_of(seed: int) -> String:
	var h := hash([seed, "book"])
	return "%s %s" % [OPENINGS[absi(h) % OPENINGS.size()], SUBJECTS[absi(h / 97) % SUBJECTS.size()]]


func setup(p_key: String, p_title: String, p_level: int, p_taken: bool) -> void:
	key = p_key
	book_title = p_title
	level = p_level
	taken = p_taken
	name = "BookShelf"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([p_key, "shelf"])
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.33, 0.21, 0.12)
	wood.roughness = 0.85
	# The frame: sides, top, bottom, back, two shelves between.
	_box(Vector3(BOARD, H, D), Vector3(-W * 0.5 + BOARD * 0.5, H * 0.5, 0), wood)
	_box(Vector3(BOARD, H, D), Vector3(W * 0.5 - BOARD * 0.5, H * 0.5, 0), wood)
	_box(Vector3(W + 0.04, BOARD, D + 0.04), Vector3(0, H - BOARD * 0.5, 0), wood)
	_box(Vector3(W, 0.08, D), Vector3(0, 0.04, 0), wood)
	_box(Vector3(W, H, 0.02), Vector3(0, H * 0.5, -D * 0.5 + 0.01), wood)
	var floors := [0.08, 0.08 + (H - 0.08) / 3.0, 0.08 + (H - 0.08) * 2.0 / 3.0]
	for k in [1, 2]:
		_box(Vector3(W - 2.0 * BOARD, BOARD * 0.6, D - 0.02), Vector3(0, float(floors[k]) - BOARD * 0.3, 0.01), wood)
	# The books: leather in dark reds, browns, greens and blues, now and then a gap or one leaning.
	var leathers := [Color(0.42, 0.12, 0.1), Color(0.3, 0.18, 0.1), Color(0.16, 0.26, 0.15), Color(0.14, 0.18, 0.32),
		Color(0.45, 0.3, 0.16), Color(0.24, 0.1, 0.18), Color(0.5, 0.42, 0.3)]
	var mats: Array = []
	for c: Color in leathers:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.75
		mats.append(m)
	var quest_row := 1
	var quest_at := rng.randf_range(-0.2, 0.2)
	for row in 3:
		var y: float = floors[row]
		var room := (H - 0.08) / 3.0 - BOARD - 0.04
		var x := -W * 0.5 + BOARD + 0.02
		while x < W * 0.5 - BOARD - 0.08:
			if rng.randf() < 0.08:
				x += rng.randf_range(0.06, 0.16)          # a gap
				continue
			var bw := rng.randf_range(0.035, 0.075)
			var bh := minf(room, rng.randf_range(0.24, 0.36))
			var bd := rng.randf_range(0.22, 0.28)
			if row == quest_row and _book == null and x + bw * 0.5 > quest_at:
				# The book: a little wider, pulled out a hand's breadth, its gilt glowing.
				bw = 0.075
				bh = minf(room, 0.34)
				var gm := StandardMaterial3D.new()
				gm.albedo_color = Color(0.36, 0.08, 0.3)
				gm.emission_enabled = true
				gm.emission = Color(1.0, 0.78, 0.4)
				gm.emission_energy_multiplier = 0.55
				_book = _box(Vector3(bw, bh, bd), Vector3(x + bw * 0.5, y + bh * 0.5, -D * 0.5 + bd * 0.5 + 0.09), gm)
				_book.visible = not taken
				x += bw + 0.004
				continue
			var b := _box(Vector3(bw, bh, bd), Vector3(x + bw * 0.5, y + bh * 0.5, -D * 0.5 + bd * 0.5 + 0.03), mats[rng.randi() % mats.size()])
			if rng.randf() < 0.06 and x < W * 0.5 - 0.3:
				b.rotation.z = -0.28                         # leaning on the next
				b.position.x += 0.04
				x += 0.04
			x += bw + 0.004
	# A candle on top, lit: the library's light.
	var wax := StandardMaterial3D.new()
	wax.albedo_color = Color(0.9, 0.86, 0.74)
	var cm := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.035
	cyl.bottom_radius = 0.04
	cyl.height = 0.18
	cm.mesh = cyl
	cm.material_override = wax
	cm.position = Vector3(W * 0.3, H + 0.09, 0.02)
	add_child(cm)
	var fl := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.022
	sph.height = 0.06
	fl.mesh = sph
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.8, 0.4)
	fl.material_override = fm
	fl.position = cm.position + Vector3(0, 0.12, 0)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fl)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.72, 0.42)
	light.light_energy = 1.6
	light.omni_range = 7.0
	light.position = cm.position + Vector3(0, 0.25, 0.4)
	add_child(light)
	# Solid: the hero and the monsters go round it.
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(W, H, D)
	cs.shape = bx
	cs.position = Vector3(0, H * 0.5, 0)
	body.add_child(cs)
	add_child(body)


func _box(size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	add_child(mi)
	return mi


func _process(_dt: float) -> void:
	if taken:
		return
	var p := World.player
	if p == null or p.stats.dead or World.dungeon == null:
		return
	var front := to_global(Vector3(0, 0, D))
	if Vector2(p.global_position.x - front.x, p.global_position.z - front.z).length() < REACH:
		taken = true
		_book.visible = false
		p.take_book(key, book_title, level)
