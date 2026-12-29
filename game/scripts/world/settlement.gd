class_name Settlement
extends Node3D
## The zone's settlement and road shrines (design/world.md, section 3): the inn north of the
## plaza, houses around it (clear of the roads), a well on the plaza, and a checkpoint shrine
## halfway along each long road. Entering the town makes its inn the respawn point (quietly);
## coming close to the inn outside of combat heals fully.

const CHECK_RADIUS := 6.0
## The gate guards in each land's own dress, on the MakeHuman body (Humanoid._build_mh): knights
## in plate and great helms in the green countryside, berserkers in leather and mail with wild
## hair in the north, nomads in sand-coloured robes and hoods in the desert, the temple guardians'
## white robes by the pyramids, hoplites in bronze with closed helmets by the Mediterranean,
## monster-hunters in dark leathers and masks in the unholy lands.
const STEEL := Color(0.52, 0.52, 0.51)
const RINGS := Color(0.42, 0.41, 0.4)
const BRONZE := Color(0.62, 0.45, 0.22)
const HIDE := Color(0.36, 0.22, 0.12)
const DARK := Color(0.12, 0.1, 0.09)
const GUARD_LOOKS := {
	"grassland": {"mh": "male", "dress": {"gear/mail_chest": RINGS, "gear/plate_chest": STEEL, "gear/plate_shoulders": STEEL,
		"gear/plate_arms": STEEL, "gear/belt_plate": Color(0.2, 0.12, 0.06), "gear/mail_legs": RINGS, "gear/plate_legs": STEEL, "gear/plate_skirt": STEEL, "gear/plate_hands": STEEL,
		"gear/plate_feet": STEEL, "gear/plate_head": STEEL},
		"weapon": "res://assets/characters/warrior/sword.glb", "shield": "res://assets/weapons/shield.glb"},
	"north": {"mh": "male", "dress": {"gear/leather_chest": HIDE, "gear/belt": Color(0.2, 0.12, 0.06), "gear/mail_legs": RINGS,
		"gear/leather_hands": Color(0.29, 0.18, 0.1), "gear/leather_feet": Color(0.25, 0.15, 0.08), "hair_wild": Color(0.62, 0.42, 0.2),
		"beard_full": Color(0.58, 0.38, 0.18)},
		"weapon": "res://assets/weapons/axe.glb", "shield": "res://assets/weapons/shield.glb"},
	"desert": {"mh": "male", "dress": {"gear/cloth_robe": Color(0.7, 0.6, 0.42), "trousers": Color(0.6, 0.5, 0.35),
		"gear/belt": Color(0.45, 0.2, 0.1), "shoes": Color(0.3, 0.2, 0.1), "gear/cloth_head": Color(0.78, 0.72, 0.6)},
		"weapon": "res://assets/characters/warrior/sword.glb"},
	"ancient": {"mh": "male", "dress": {"gear/cloth_robe": Color(0.85, 0.83, 0.77), "trousers": Color(0.75, 0.72, 0.66),
		"gear/belt": Color(0.6, 0.48, 0.2), "shoes": Color(0.35, 0.25, 0.12), "hair_crop": Color(0.06, 0.05, 0.05)},
		"weapon": "res://assets/weapons/mace.glb", "shield": "res://assets/weapons/shield.glb"},
	"mediterranean": {"mh": "male", "dress": {"shirt": Color(0.55, 0.16, 0.1), "gear/plate_chest": BRONZE,
		"gear/plate_shoulders": BRONZE, "gear/belt_plate": Color(0.3, 0.16, 0.08), "gear/leather_legs": HIDE, "gear/plate_legs": BRONZE, "gear/plate_skirt": BRONZE, "gear/leather_feet": Color(0.25, 0.15, 0.08),
		"gear/plate_head_barbute": BRONZE},
		"weapon": "res://assets/characters/warrior/sword.glb", "shield": "res://assets/weapons/shield.glb"},
	"unholy": {"mh": "male", "dress": {"gear/leather_chest": DARK, "gear/belt": Color(0.06, 0.05, 0.05), "gear/leather_legs": DARK,
		"gear/leather_hands": DARK, "gear/leather_feet": DARK, "gear/leather_head": Color(0.08, 0.07, 0.07)},
		"weapon": "res://assets/characters/warrior/sword.glb"},
	# The plague towns' watch: a plague doctor's leather and a beaked-looking leather mask.
	"undead": {"mh": "male", "dress": {"gear/leather_coat": Color(0.18, 0.16, 0.12), "gear/belt": Color(0.1, 0.08, 0.06), "gear/leather_legs": Color(0.12, 0.11, 0.09),
		"gear/leather_hands": Color(0.08, 0.07, 0.06), "gear/leather_feet": Color(0.1, 0.08, 0.06), "gear/leather_head": Color(0.2, 0.18, 0.13)},
		"weapon": "res://assets/weapons/mace.glb"},
}

var _at_inn := false
## The plaza's people spread round it (Terrain.TOWN_KEEP keeps the roads off them): the merchant
## by his stall (north-east), the wizard on the west side, the gambler south-east, room left
## round the notice board (north-west) for those reading it.
const WIZARD_AT := Vector3(-15.0, 0, -2.0)     ## zone-local, the plaza's west side
const BOARD_AT := Vector3(-9.0, 0, -19.0)      ## the notice board (quests)
const BOARD_REACH := 6.0
## The mailbox (Mail, Mailbox) beside the board, inside the ground the roads keep clear of anyway.
const MAILBOX_AT := Vector3(-5.6, 0, -18.6)
const MAILBOX_REACH := 3.5
const BOARD_TURN_IN := 10.0           ## (the new game's start, by the inn, is just inside)
const WIZARD_REACH := 5.0
const GAMBLER_AT := Vector3(13.0, 0, 7.0)      ## zone-local, the plaza's south-east
const GAMBLER_REACH := 5.0
## The tanner (dyes armour: Player.dye_item), his hide rack and dye vats beside him (HideRack).
const TANNER_AT := Vector3(-12.0, 0, 10.0)     ## zone-local, the plaza's south-west
const TANNER_REACH := 5.0
const RACK_AT := Vector3(-15.2, 0, 11.6)
var tanner_name := ""
var _at_tanner := false
## The crafters (reforge armour: Player.reforge_item), each before a house of the town with the
## things of the trade (Workshop): {trade, name, at (zone-local)}. The blacksmith takes the
## smithy where the land has one.
const CRAFTER_REACH := 4.5
var crafters: Array[Dictionary] = []
var _at_crafter := ""
## The grassland start town's gambler (in every other town a name drawn like the others').
const GAMBLER_HOME_NAME := "Mirco Chudoba"
var gambler_name := ""
var _at_gambler := false
var _at_board := false
var _shrines: Array[Vector3] = []        ## zone-local
const SHRINE_REACH := 6.0
## Each land's own road shrine (game_src/batch32.sh): [height (m), its light's colour, the light's height].
const SHRINES := {
	"grassland": [2.6, Color(1.0, 0.72, 0.36), 1.2],         # a mossy fieldstone niche with a candle
	"north": [3.0, Color(0.4, 0.75, 1.0), 1.4],              # a rune post under a snowy roof
	"desert": [2.9, Color(1.0, 0.75, 0.4), 1.4],             # a domed pavilion, turquoise ribs
	"ancient": [2.7, Color(1.0, 0.8, 0.45), 1.4],            # a cat goddess in her painted naos
	"mediterranean": [3.0, Color(1.0, 0.9, 0.7), 1.3],       # a marble aedicula with an urn
	"unholy": [3.4, Color(1.0, 0.2, 0.12), 1.2],             # a black gothic chapel, red within
	"undead": [2.7, Color(0.35, 1.0, 0.45), 1.1],            # skulls and green candles under a broken arch
}
var wizard_name := ""
var merchant_name := ""
const MERCHANT_AT := Vector3(8.0, 0, -18.5)    ## zone-local, beside the stall
const MERCHANT_REACH := 5.0
## The townsfolk with a trade greet the hero only this close (once while he stays within their
## REACH, where he can trade): from their trading range, every walk across the plaza set them all
## talking.
const GREET_REACH := 3.0
var _greeted := {}                ## who has greeted the hero on this visit (by trade)


## Whether `who` (at d m, trading within `reach`) greets the hero now: on coming within
## GREET_REACH, once until he has left the reach again.
func _greet(who: String, d: float, reach: float) -> bool:
	if d >= reach:
		_greeted.erase(who)
		return false
	if d >= GREET_REACH or _greeted.has(who):
		return false
	_greeted[who] = true
	return true
var _at_wizard := false
var _at_merchant := false
var board_name: Label3D                 ## the notice board's name, its quest mark over it (SideQuests.town_marks)
var board_name_h := 0.0
var _marks_at := 0.0
const MARKS_EVERY := 0.4                ## s
const MARKS_NEAR := 130.0               ## m from the town's middle
var _in_town = null             ## null until first checked (starting in the town: no banner)
var checkpoints: Array[Dictionary] = []     ## {name, pos, spawn}


## Shrine spots, computed before vegetation so trees keep clear of them.
static func shrine_spots(terrain: Terrain) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for pts in terrain.roads:
		var total := 0.0
		for k in pts.size() - 1:
			total += pts[k].distance_to(pts[k + 1])
		if total < 180.0:
			continue
		# Halfway along, or the nearest place to it along the road where it stands dry (the
		# middle of a road can be in a river's ford: a shrine stood in the water).
		var found := false
		for step in 24:
			var off := ceilf(step / 2.0) * 8.0 * (1.0 if step % 2 == 0 else -1.0)
			var at := _along(pts, total * 0.5 + off)
			for sg: float in [1.0, -1.0]:
				var sp: Vector2 = at[0] + Vector2(-(at[1] as Vector2).y, (at[1] as Vector2).x) * 7.0 * sg
				if terrain.lake_distance(sp.x, sp.y) > 5.0:
					out.append(Vector3(sp.x, terrain.height_at(sp.x, sp.y), sp.y))
					found = true
					break
			if found:
				break
	return out


## The land's shrine at `s`, its front toward the road, a little light in it.
func _shrine(type: String, terrain: Terrain, s: Vector3) -> void:
	var look: Array = SHRINES.get(type, SHRINES.grassland)
	var yaw := 0.0
	var best := INF
	for k in 16:
		var a := TAU * k / 16.0
		var d := terrain.road_distance(s.x + sin(a) * 5.0, s.z + cos(a) * 5.0)
		if d < best:
			best = d
			yaw = a
	var n := _place("res://assets/buildings/shrines/%s.glb" % (type if SHRINES.has(type) else "grassland"), terrain, s, float(look[0]), yaw, true)
	if n == null:
		return
	var l := OmniLight3D.new()
	l.light_color = look[1]
	l.light_energy = 1.1
	l.omni_range = 4.5
	l.position = Vector3(s.x, terrain.height_at(s.x, s.z) + float(look[2]), s.z) + Vector3(sin(yaw), 0, cos(yaw)) * 0.8
	l.distance_fade_enabled = true
	l.distance_fade_begin = 50.0
	l.distance_fade_length = 15.0
	add_child(l)


## [point, direction] at distance d along a road.
static func _along(pts: PackedVector2Array, d: float) -> Array:
	for k in pts.size() - 1:
		var seg := pts[k].distance_to(pts[k + 1])
		if d <= seg or k == pts.size() - 2:
			return [pts[k].lerp(pts[k + 1], clampf(d / maxf(seg, 0.001), 0.0, 1.0)), (pts[k + 1] - pts[k]).normalized()]
		d -= seg
	return [pts[0], Vector2.RIGHT]


## Ancient Desert landmarks (Oldworld2 world.md 2.3.4): two pyramid groups 70–180 m from the
## settlement, clear of roads, lakes and each other. Computed before vegetation and enemies.
static func landmark_spots(terrain: Terrain, info: Dictionary, seed: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if not info.get("landmarks", false):
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 90
	for tries in 600:
		var a := rng.randf() * TAU
		var d := rng.randf_range(70.0, 180.0)
		var x := sin(a) * d
		var z := cos(a) * d
		if terrain.road_distance(x, z) < 34.0 or terrain.lake_distance(x, z) < 30.0 or terrain.normal_at(x, z).y < 0.93:
			continue
		var p := Vector3(x, terrain.height_at(x, z), z)
		if out.any(func(q): return q.distance_to(p) < 120.0):
			continue
		if shrine_spots(terrain).any(func(q): return q.distance_to(p) < 40.0):
			continue
		out.append(p)
		if out.size() >= 2:
			break
	return out


var _grime := 0.5                ## weathering of the buildings (zone type's "grime", Placement.weather)


func build(zone: Zone, seed: int) -> void:
	_grime = float(zone.info.get("grime", 0.5))
	var terrain := zone.terrain
	var origin := zone.position
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 70
	# The inn north of the plaza, its front toward the plaza center.
	var inn_pos := Vector3(0, 0, -30)
	_place(zone.info.inn, terrain, inn_pos, Placement.door_fit(zone.info.inn, float(zone.info.get("inn_size", 13.0 if zone.type == "grassland" else 18.0))), 0.0)
	checkpoints.append({"name": "the inn", "pos": inn_pos + origin, "spawn": Vector3(0, 0, -16) + origin})
	# Houses on a ring around the plaza, not on roads and not in front of the inn.
	# The whole footprint clear of the road (the middle 11 m off it let a big house reach onto
	# it); a second, wider ring when the first has too few free places.
	# Each town draws its houses from the land's in a shuffled order (no model twice before every
	# one has stood: towns showed the same one or two over and over).
	var houses: Array = zone.info.houses.duplicate()
	var hrng := RandomNumberGenerator.new()
	hrng.seed = hash([seed, "houses"])
	for i in range(houses.size() - 1, 0, -1):
		var j := hrng.randi_range(0, i)
		var t = houses[i]
		houses[i] = houses[j]
		houses[j] = t
	var placed := 0
	var spots: Array = []                  # [position, size] of the houses placed
	var cursor := 0
	for ring in [[31.0, 12, 0.2], [37.0, 16, 0.0]]:
		for i in int(ring[1]):
			if placed >= int(zone.info.get("town_houses", 5)):
				break
			var a := TAU * i / float(ring[1]) + float(ring[2])
			var p := Vector3(sin(a) * float(ring[0]), 0, -cos(a) * float(ring[0]))
			# The next house in turn that fits this spot (one too big for it, now that houses are
			# sized by their doors, goes to a later spot instead of holding up the rest).
			var house := ""
			var size := 0.0
			for k in houses.size():
				var h: String = houses[(cursor + k) % houses.size()]
				if TownHouse.is_chapel(h) and spots.any(func(sp): return String(sp[4]) == h):
					continue                           # (one to a town)
				var sz := Placement.door_fit(h, rng.randf_range(8.5, 10.0))
				if terrain.road_distance(p.x, p.z) < sz * 0.71 + Terrain.ROAD_WIDTH + 1.5 or p.distance_to(inn_pos) < 15.0 + sz * 0.5:
					continue
				if float(ring[0]) + sz * 0.71 > Palisade.RADIUS - 1.5:
					continue                           # (inside the palisade)
				var clear := true
				for q: Array in spots:
					if (q[0] as Vector3).distance_to(p) < (sz + float(q[1])) * 0.6:
						clear = false
						break
				if not clear:
					continue
				house = h
				size = sz
				cursor += k + 1                        # (the next spot: the house after this one)
				break
			if house == "":
				continue
			var yaw := atan2(p.x, p.z) + PI        # face the plaza
			var hn := _place(house, terrain, p, size, yaw)
			if OS.get_cmdline_user_args().has("--town-report"):
				print("HOUSE %s %s (%.1f m) at %s: %.1f m clear of the road's edge" % [zone.type, house.get_file(), size, p.snapped(Vector3.ONE), terrain.road_distance(p.x, p.z) - size * 0.71 - Terrain.ROAD_WIDTH])   # test
			spots.append([p, size, hn, yaw, house])
			placed += 1
	# The inn's notice board (quests) and the merchant's stall, on the plaza in front of the inn.
	# The notice board, big and with its name over it: where the quests are.
	_place("res://assets/props/noticeboard.glb", terrain, BOARD_AT, 3.8, atan2(-BOARD_AT.x, -BOARD_AT.z), true)     # its face toward the plaza's middle
	var bl := Label3D.new()
	bl.text = "Notice Board\n<Quests>"
	bl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bl.fixed_size = true
	bl.pixel_size = 0.0011
	bl.font_size = 24
	bl.outline_size = 8
	bl.modulate = Color(1.0, 0.85, 0.4)
	bl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	bl.visibility_range_end = 45.0
	add_child(bl)
	bl.position = BOARD_AT + Vector3(0, terrain.height_at(BOARD_AT.x, BOARD_AT.z) + 4.1, 0)
	board_name = bl
	board_name_h = (ThemeDB.fallback_font.get_height(bl.font_size) * 2.0 + bl.line_spacing + bl.outline_size * 0.5) * bl.pixel_size
	Mailbox.build(self, terrain, MAILBOX_AT, atan2(-MAILBOX_AT.x, -MAILBOX_AT.z))
	_place("res://assets/props/stall.glb", terrain, Vector3(11, 0, -17), 4.0, -0.4)
	# Village people: the merchant beside the stall, two villagers strolling over the plaza.
	var people := [["merchant", MERCHANT_AT, false], ["villager", Vector3(-5, 0, -3), true], ["villager2", Vector3(4, 0, 5), true]]
	var mrng := RandomNumberGenerator.new()
	mrng.seed = hash([seed, "merchant"])
	merchant_name = Villager.MERCHANT_NAMES[mrng.randi() % Villager.MERCHANT_NAMES.size()]
	for i in people.size():
		Zone.breathe()
		var pp: Array = people[i]
		if not ResourceLoader.exists("res://assets/characters/%s/%s_color.png" % [pp[0], pp[0]]):
			continue
		var v := Villager.new()
		if pp[0] == "merchant":
			v.title = merchant_name
			v.role = "Merchant"
		v.setup(pp[0], pp[1], terrain, pp[2], seed + i)
		v.robed = zone.type in Villager.ROBED_LANDS
		add_child(v)
	# The wizard (draws enchantments out of weapons into orbs: Player.extract_enchant), across
	# the plaza from the merchant, by the notice board.
	Zone.breathe()
	var wz := Villager.new()
	var wrng := RandomNumberGenerator.new()
	wrng.seed = hash([seed, "wizard"])
	wizard_name = Villager.WIZARD_NAMES[wrng.randi() % Villager.WIZARD_NAMES.size()]
	wz.title = wizard_name
	wz.role = "Wizard"
	wz.setup("wizard", WIZARD_AT, terrain, false, seed + 7)
	wz.robed = zone.type in Villager.ROBED_LANDS
	add_child(wz)
	# The gambler (Diablo 2 style: base items, what they are comes out once bought).
	Zone.breathe()
	var gb := Villager.new()
	var grng := RandomNumberGenerator.new()
	grng.seed = hash([seed, "gambler"])
	gambler_name = Villager.GAMBLER_NAMES[grng.randi() % Villager.GAMBLER_NAMES.size()]
	var wseed := World.zones.world_seed if World.zones else Game.seed
	if zone.type == "grassland" and zone.cell == ZoneTypes.nearest("grassland", wseed):
		gambler_name = GAMBLER_HOME_NAME
	gb.title = gambler_name
	gb.role = "Gambler"
	gb.setup("gambler", GAMBLER_AT, terrain, false, seed + 9)
	gb.robed = zone.type in Villager.ROBED_LANDS
	add_child(gb)
	# The tanner (dyes armour), by his rack of hides and his vats.
	Zone.breathe()
	var tn := Villager.new()
	var trng := RandomNumberGenerator.new()
	trng.seed = hash([seed, "tanner"])
	tanner_name = Villager.TANNER_NAMES[trng.randi() % Villager.TANNER_NAMES.size()]
	tn.title = tanner_name
	tn.role = "Tanner"
	tn.setup("tanner", TANNER_AT, terrain, false, seed + 11)
	tn.robed = zone.type in Villager.ROBED_LANDS
	add_child(tn)
	HideRack.build(self, terrain, RACK_AT, deg_to_rad(-55.0))
	_build_crafters(zone, terrain, spots, seed)
	Well.build(self, terrain, Vector3(6, 0, -6), 0.3)
	# The children, playing tag round all that (Children).
	Children.build(self, terrain, seed, zone.type in Villager.ROBED_LANDS, [[Vector3(6, 0, -6), 1.7], [Vector3(11, 0, -17), 3.0],
		[BOARD_AT, 1.9], [MAILBOX_AT, 0.7], [RACK_AT, 1.8], [TANNER_AT, 1.4], [WIZARD_AT, 0.8], [GAMBLER_AT, 1.2], [MERCHANT_AT, 0.8]])
	Zone.breathe()
	Waterfront.harbor(self, terrain, rng)          # (a harbour town's pier and boats)
	# The palisade round the village, open to the roads; two guards inside each gate, facing out.
	Zone.breathe()
	var wall := Palisade.new()
	add_child(wall)
	wall.build(terrain, seed)
	for gi in wall.gates().size():
		Zone.breathe()
		var g: Dictionary = wall.gates()[gi]
		var out: Vector3 = g.out
		var side := Vector3(out.z, 0, -out.x)
		for k in [-1.0, 1.0]:
			var gv := Villager.new()
			gv.look = GUARD_LOOKS.get(zone.type, GUARD_LOOKS.grassland)
			gv.face = atan2(-out.x, -out.z)               # looking out of the gate (units face -Z)
			gv.guard = true
			gv.setup("guard", Vector3(g.pos) + side * k * (Palisade.GATE * 0.5 - 0.6), terrain, false, seed + 40 + gi * 2 + int(k))
			add_child(gv)
	# Road shrines: no checkpoints any more; resting by one out of combat restores the hero like
	# a camp fire (Player._shrine_process; Settlement._process).
	for s in shrine_spots(terrain):
		_shrine(zone.type, terrain, s)
		_shrines.append(s)
	for i in zone.graveyards.size():
		Zone.breathe()
		Graveyard.build(self, terrain, zone.graveyards[i], seed + 300 + i)
	for r: Dictionary in zone.ruins:
		# Abandoned houses out in the wild (Ruins).
		_place(String(r.model), terrain, r.pos, Placement.door_fit(String(r.model), float(r.size)), float(r.yaw))
		if OS.get_cmdline_user_args().has("--town-report"):
			print("RUIN %s at %s" % [String(r.model).get_file(), (r.pos as Vector3).snapped(Vector3.ONE)])   # test
	for i in zone.dungeons.size():
		Zone.breathe()
		if Dungeon.in_graveyard(zone.dungeons[i].kind):
			Graveyard.build_big(self, terrain, zone.dungeons[i].pos, seed + 360 + i, zone.dungeons[i].kind)
		DungeonEntrance.build(self, terrain, zone, i)
	for i in zone.farms.size():
		Zone.breathe()
		Farm.build(self, terrain, zone.farms[i], zone.type, zone.info, seed + 400 + i, i)
	if zone.info.get("landmarks", false):
		# Two obelisks in front of the temple (inn); each pyramid group: a big pyramid facing the
		# settlement, two small ones beside it, a pharaoh statue or a sphinx in front.
		const A := "res://assets/props/ancient/"
		for x in [-13.0, 13.0]:
			_place(A + "obelisk.glb", terrain, Vector3(x, 0, -19), 6.0, 0.0, true)
		for i in zone.landmarks.size():
			var c: Vector3 = zone.landmarks[i]
			var yaw := atan2(-c.x, -c.z)          # the entrance (+Z of the model) toward the settlement
			var fwd := Vector3(sin(yaw), 0, cos(yaw))
			var side := Vector3(fwd.z, 0, -fwd.x)
			_place(A + "pyramid.glb", terrain, c, 38.0, yaw)
			_place(A + "pyramid.glb", terrain, c + side * 31.0 - fwd * 6.0, 16.0, yaw)
			_place(A + "pyramid.glb", terrain, c - side * 31.0 - fwd * 6.0, 16.0, yaw)
			if i == 0 or not ResourceLoader.exists(A + "statue.glb"):
				# (Off to the side when the pyramid tomb's gateway is in this pyramid: it lay
				# across the way in.)
				var tomb := i == 0 and zone.dungeons.any(func(dg): return dg.kind == "pyramid")
				_place(A + "sphinx.glb", terrain, c + fwd * (34.0 if tomb else 32.0) + side * (16.0 if tomb else 0.0), 10.0, yaw)
			else:
				_place(A + "statue.glb", terrain, c + fwd * 28.0, 5.0, yaw, true)


func _build_crafters(zone: Zone, terrain: Terrain, spots: Array, seed: int) -> void:
	# (nobody sets up shop before a chapel)
	var free: Array = spots.filter(func(sp): return sp[2] != null and not TownHouse.is_chapel(String(sp[4])))
	for trade: String in ["blacksmith", "leatherworker", "tailor"]:
		Zone.breathe()
		var at := Vector3.INF
		var yaw := 0.0
		var pick := -1
		if not free.is_empty():
			pick = 0
		var center := Vector3.INF
		if pick >= 0:
			var sp: Array = free[pick]
			free.remove_at(pick)
			yaw = float(sp[3])
			# In front of the house's door: its front (+Z of the model, toward the plaza) by its bounds.
			var hn := sp[2] as Node3D
			var box := Placement._aabb(hn)
			var front := (box.end.z - box.get_center().z) * hn.scale.z + 0.3
			if TownHouse.is_one(String(sp[4])):
				front = TownHouse.front_of(String(sp[4]))
			at = Vector3(sp[0]) + Basis(Vector3.UP, yaw) * Vector3(0, 0, front)
			if trade == "blacksmith":
				# His own open smithy in the house's place (Workshop.build_smithy).
				center = Vector3(sp[0])
				hn.free()
		else:
			# (No house left for the trade: on the plaza's south side, clear of the roads.)
			for k in 12:
				var a := PI * 0.5 + TAU * (k + 0.5) / 12.0 * 0.5 + (0.0 if trade == "tailor" else 0.3)
				var q := Vector3(sin(a) * 19.0, 0, -cos(a) * 19.0)
				if terrain.road_distance(q.x, q.z) > Terrain.ROAD_WIDTH + 4.0 and crafters.all(func(cr): return (cr.at as Vector3).distance_to(q) > 9.0):
					at = q
					yaw = atan2(q.x, q.z) + PI
					break
			if at == Vector3.INF:
				continue
			if trade == "blacksmith":
				center = at + Basis(Vector3.UP, yaw) * Vector3(0, 0, -3.0)
		if center != Vector3.INF:
			# No grass through its floor (Clutter): the footprint and a little more.
			zone.bare_rects.append([Vector2(center.x, center.z), yaw, Vector2(Workshop.SMITHY.w / 2.0 + 0.4, Workshop.SMITHY.d / 2.0 + 0.4)])
		var ws := Workshop.build_smithy(self, terrain, center, yaw, _grime) if center != Vector3.INF else Workshop.build(self, terrain, at, yaw, trade)
		var crng := RandomNumberGenerator.new()
		crng.seed = hash([seed, trade])
		var names: Array = Villager.CRAFTER_NAMES[trade]
		var nm := String(names[crng.randi() % names.size()])
		var v := Villager.new()
		v.title = nm
		v.role = trade.capitalize()
		v.look = Villager.CRAFTER_LOOKS[trade]
		var cp := ws.crafter_pos()
		var out := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
		v.face = atan2(-out.x, -out.z)                 # facing out from the house (units face -Z)
		v.setup(trade, cp, terrain, false, seed + 60 + crafters.size())
		v.robed = zone.type in Villager.ROBED_LANDS
		add_child(v)
		crafters.append({"trade": trade, "name": nm, "at": cp})
		if OS.get_cmdline_user_args().has("--town-report"):
			print("CRAFTER %s %s at %s" % [trade, nm, cp.snapped(Vector3.ONE * 0.1)])   # test


func _place(path: String, terrain: Terrain, pos: Vector3, size: float, yaw: float, by_height := false) -> Node3D:
	Zone.breathe()
	if not ResourceLoader.exists(path):
		return null
	if TownHouse.is_one(path):
		return TownHouse.place(self, terrain, path, pos, yaw, _grime)
	var n: Node3D = load(path).instantiate()
	add_child(n)
	Placement.put_on_ground(n, terrain, pos, size, yaw, by_height, 0.15)
	Placement.add_footing(n, path)
	Placement.add_planks(n, path)          # (wooden doors, boards and a floor where the grass showed inside)
	if path.get_file() == "pyramid.glb":
		Placement.add_hull_collision(n)        # its sloping sides right to the foot
	else:
		Placement.add_box_collision(n)
	Placement.weather(n, path, _grime)
	return n


## The townsfolk's greetings, one picked at random each time the hero walks up (each still says
## what they do; never which key to press).
const MERCHANT_SAYS := [
	"Welcome, traveller! Fine wares, fair prices. Anything to sell?",
	"Back from the wilds? Whatever you dragged home, I'll weigh it in silver.",
	"Potions, blades, a good pair of boots. And I buy what the monsters were carrying.",
	"Mind the mud on my floor. Now, buying or selling?",
	"Fresh stock in this week! Well, fresh-ish. Have a look.",
	"You look like someone with heavy bags and light pockets. I can fix that.",
	"No haggling before noon. After noon, still no haggling. What do you need?",
]
const WIZARD_SAYS := [
	"Enchanted steel? I can extract the enchant into an orb. Or send you to any land you have walked before. For a price.",
	"An enchant can be drawn out of a blade and kept in an orb, the steel unharmed. And the roads are long; I can fold them, to places you know.",
	"Mind the circles on the floor. Did you come for an orb, or to travel where you have been before?",
	"The stars say you have far to go. I say: one gold and I send you to any land you have seen.",
	"I pull enchantments into orbs and send travellers across the world. The second one is trickier on the stomach.",
	"Careful, that jar bites. Now: an enchant to extract, or a journey to make?",
]
const GAMBLER_SAYS := [
	"Feeling lucky? Pick one, pay up, and see what you get.",
	"Every blade a mystery until it's yours! Rusty or legendary, the gods decide. And my prices.",
	"Step up, step up! Plain steel today, a hero's heirloom tomorrow. Who knows? Not me, honest.",
	"Last fellow walked off with a sword fit for a king. The one before with a very ordinary helmet.",
	"Fortune favours the bold. And the ones with coin. Pick one.",
	"Plain to look at, but what it really is, nobody knows till you pay. That's half the fun. The other half is my cut.",
]
const TANNER_SAYS := [
	"Tired of that colour? Leather, cloth, even steel: I dye it, blacken it, gild it. For a price.",
	"That armour's seen better days, and duller colours. Let me give it a new one.",
	"Black for the night roads, red to frighten the goblins, gold to impress the innkeeper. Your choice.",
	"Smells like the tannery, I know. You get used to it. What colour will it be?",
	"Any hide, any cloth, any plate. Bring it here and it walks out looking new.",
	"Blood stains? I've seen worse. I'll dye over them, no questions asked.",
]

const CRAFTER_SAYS := {
	"blacksmith": [
		"Don't like the cut of your steel? I'll beat it into another shape. Same metal, same strength.",
		"Skirt or no skirt on those legplates, helm or kettle hat: the anvil doesn't care. Bring them here.",
		"Mail or plate, I'll reforge it to a new pattern. It'll guard you just as well, only look better doing it.",
		"Mind the sparks. Now, what needs reshaping?",
	],
	"leatherworker": [
		"A jerkin, a brigandine with rivets, a mantle over the shoulders: I can recut your leathers as you like.",
		"Good hide keeps its strength, whatever the cut. Let me make it over for you.",
		"Leather's patient. It'll take any shape you want, if you pay me to give it one.",
	],
	"tailor": [
		"A robe, a tunic, a mantle or a sash? I'll retailor anything of cloth. Its virtues stay sewn in.",
		"Cap or hood, it's all the same cloth to me. Tell me what you'd rather wear.",
		"Darling, that cut does nothing for you. Let me fix it.",
	],
}


func _process(_dt: float) -> void:
	var p := World.player
	if p == null or p.stats.dead:
		return
	# The inn's merchant: buy and sell in the bags window (B) while close to the inn.
	# The notice board: quests are handed in and taken on when arriving at the inn.
	# Quests are handed in and taken on at the notice board (within BOARD_TURN_IN m of it; it was
	# anywhere within 24 m of the inn).
	var bt := to_global(BOARD_AT)
	var near_inn := Vector2(p.global_position.x - bt.x, p.global_position.z - bt.z).length() < BOARD_TURN_IN
	# The merchant: buy and sell in the bags window (B) while standing by him.
	var mg := to_global(MERCHANT_AT)
	var md := Vector2(p.global_position.x - mg.x, p.global_position.z - mg.z).length()
	var near_merchant := md < MERCHANT_REACH
	var greet_merchant := _greet("merchant", md, MERCHANT_REACH)
	if near_merchant:
		if greet_merchant:
			if p.lamp_at() >= 0:
				p.sell_lamp(merchant_name)                                  # (the djinn's golden lamp sold: GoldenLamp)
			elif p.figure_at(Quests.key_of((get_parent() as Zone).cell)) >= 0:
				p.hand_in_figure(get_parent() as Zone, merchant_name)      # (the golden figure back: GoldenFigure)
			elif SideQuests.greet(self, p, "merchant", merchant_name):
				pass                                                        # (his caravan: SideQuests)
			else:
				p.npc_say(merchant_name, MERCHANT_SAYS.pick_random())
		p.merchant_until = Combatant.now() + 0.5
		p.merchant_key = Quests.key_of((get_parent() as Zone).cell)
		p.merchant_name = merchant_name
	_at_merchant = near_merchant
	if near_inn:
		if not _at_inn or (p.turn_in_waiting and p.bag.size() < Items.BAG_SIZE):
			p.visit_inn(get_parent() as Zone)      # (again once room is made in the bags for a waiting quest's reward)
	_at_inn = near_inn
	# Into the town (inside the palisade): its name, like a zone's.
	var c0 := to_global(Vector3.ZERO)
	var in_town := Vector2(p.global_position.x - c0.x, p.global_position.z - c0.z).length() < Palisade.RADIUS
	if in_town and _in_town == false:
		var z := get_parent() as Zone
		p.entered_town.emit(z.town_name, z.zone_name)
	if in_town and _in_town != true:
		_bind(p)                              # (starting in the town too: no banner, but the inn)
		var mail := Mail.waiting(Game.slot).size()
		if mail > 0:
			p.message.emit("You have mail: %d item%s in the mailbox by the notice board." % [mail, "" if mail == 1 else "s"])
	_in_town = in_town
	var wg := to_global(WIZARD_AT)
	var wd := Vector2(p.global_position.x - wg.x, p.global_position.z - wg.z).length()
	var near_wizard := wizard_name != "" and wd < WIZARD_REACH
	var greet_wizard := _greet("wizard", wd, WIZARD_REACH)
	if near_wizard:
		# A book from a dungeon's library: he takes it (on arriving; again once there is room
		# in the bags for the reward).
		var books := p.quests.book_quests()
		var handed := false
		if not books.is_empty() and (not _at_wizard or p.bag.size() < Items.BAG_SIZE):
			handed = true
			p.hand_in_book(books[0], get_parent() as Zone, wizard_name)
		if greet_wizard and not handed and not SideQuests.greet(self, p, "wizard", wizard_name):
			p.npc_say(wizard_name, WIZARD_SAYS.pick_random())
		p.wizard_until = Combatant.now() + 0.5
		p.wizard_name = wizard_name
	_at_wizard = near_wizard
	# By the mailbox: its panel in the bags window (B).
	var pg := to_global(MAILBOX_AT)
	if Vector2(p.global_position.x - pg.x, p.global_position.z - pg.z).length() < MAILBOX_REACH:
		p.mailbox_until = Combatant.now() + 0.5
	# By a road shrine: the hero rests as at a camp fire (out of combat only: Player).
	for sh in _shrines:
		var sg := to_global(sh)
		if Vector2(p.global_position.x - sg.x, p.global_position.z - sg.z).length() < SHRINE_REACH:
			p.shrine_until = Combatant.now() + 0.3
			break
	# At the notice board with nothing on it for the hero: it says so (once per visit).
	var bg := to_global(BOARD_AT)
	var at_board := Vector2(p.global_position.x - bg.x, p.global_position.z - bg.z).length() < BOARD_REACH
	if at_board and not _at_board:
		var key := Quests.key_of((get_parent() as Zone).cell)
		if not p.quests.closed and not p.quests.active.any(func(q): return q.zone == key and not q.has("farm") and not q.has("figure") and not q.has("lamp") and not q.has("find")):      # (outgrown: the board's own message)
			p.message.emit("The notice board is empty: no work posted here for now.")
	_at_board = at_board
	var gg := to_global(GAMBLER_AT)
	var gd := Vector2(p.global_position.x - gg.x, p.global_position.z - gg.z).length()
	var near_gambler := gambler_name != "" and gd < GAMBLER_REACH
	var greet_gambler := _greet("gambler", gd, GAMBLER_REACH)
	if near_gambler:
		if greet_gambler:
			p.npc_say(gambler_name, GAMBLER_SAYS.pick_random())
		p.gambler_until = Combatant.now() + 0.5
		p.gambler_name = gambler_name
	_at_gambler = near_gambler
	var tg := to_global(TANNER_AT)
	var td := Vector2(p.global_position.x - tg.x, p.global_position.z - tg.z).length()
	var near_tanner := tanner_name != "" and td < TANNER_REACH
	var greet_tanner := _greet("tanner", td, TANNER_REACH)
	if near_tanner:
		if greet_tanner and not SideQuests.greet(self, p, "tanner", tanner_name):
			p.npc_say(tanner_name, TANNER_SAYS.pick_random())
		p.tanner_until = Combatant.now() + 0.5
		p.tanner_name = tanner_name
	_at_tanner = near_tanner
	var at_crafter := ""
	for cr: Dictionary in crafters:
		var cg := to_global(cr.at)
		var cd := Vector2(p.global_position.x - cg.x, p.global_position.z - cg.z).length()
		if _greet(String(cr.trade), cd, CRAFTER_REACH) and not SideQuests.greet(self, p, String(cr.trade), String(cr.name)):
			p.npc_say(cr.name, (CRAFTER_SAYS[cr.trade] as Array).pick_random())
		if cd < CRAFTER_REACH and at_crafter == "":
			at_crafter = cr.trade
			p.crafter_until = Combatant.now() + 0.5
			p.crafter_name = cr.name
			p.crafter_trade = cr.trade
	_at_crafter = at_crafter
	SideQuests.town_process(self, p)      # (the soldier's wife, the kidnapped child's mother)
	if Combatant.now() >= _marks_at and p.global_position.distance_to(c0) < MARKS_NEAR:
		_marks_at = Combatant.now() + MARKS_EVERY
		SideQuests.town_marks(self, p)
	if p.stats.in_combat():
		return
	for i in checkpoints.size():
		var c: Dictionary = checkpoints[i]
		if p.global_position.distance_to(c.pos) < CHECK_RADIUS + (6.0 if c.name == "the inn" else 0.0):
			if p.stats.hp < p.stats.max_hp:
				p.stats.hp = p.stats.max_hp
			var cs: Vector3 = c.spawn
			if Vector2(p.checkpoint.x - cs.x, p.checkpoint.z - cs.z).length() >= 1.5:
				_set_checkpoint(p, i)             # (not already his)


## Into the town: its inn becomes the hero's checkpoint at once (in combat too), quietly.
func _bind(p: Player) -> void:
	for i in checkpoints.size():
		if checkpoints[i].name == "the inn":
			var cs: Vector3 = checkpoints[i].spawn
			if Vector2(p.checkpoint.x - cs.x, p.checkpoint.z - cs.z).length() >= 1.5:
				_set_checkpoint(p, i)             # (not already his)
			return


## The checkpoint set and the game saved; no message (it said "Checkpoint: the inn" each time).
func _set_checkpoint(p: Player, i: int) -> void:
	var sp: Vector3 = checkpoints[i].spawn
	p.checkpoint = Vector3(sp.x, World.height_at(sp.x, sp.z) + 0.3, sp.z)
	p.saved_point.emit()
