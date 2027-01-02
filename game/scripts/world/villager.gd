class_name Villager
extends Node3D
## Village people (design/world.md, 7): the merchant stands at the stall, villagers stroll
## between spots on the plaza and pause. No collision (they keep apart: PERSONAL), no combat; they turn to face the hero
## when close. Zone-local position under the settlement.

const WALK := 1.3                 ## m/s

var outfit := "villager"
var wander := true
var home := Vector3.ZERO          ## zone-local
var terrain: Terrain
var _model: Humanoid
var _target := Vector3.ZERO
var _wait := 0.0
var _rng := RandomNumberGenerator.new()
## A guard (Settlement, at the palisade's gates): its own look (Humanoid cfg), standing still,
## facing `face` (world yaw) unless the hero is close.
var look := {}
var face := NAN
## Guards fight: monsters that come for the village (chasing someone, or inside the palisade)
## within SIGHT m of the post are run down and struck (STRIKE of their health a blow, every
## SWING s). A monster a guard has struck gives the hero nothing when it dies (Enemy.guard_hit):
## no XP, no loot, no quest credit. A monster a guard strikes turns on him (Enemy.turn_on_guard)
## and leaves the hero alone while he keeps after it; his health isn't counted (no losing). Past LEASH m from the
## post, or when the monster dies or turns back, the guard walks back to the gate.
var guard := false
var wall_r := Palisade.RADIUS      ## m to the wall it guards
const SIGHT := 19.2                ## m (was 24)
const LEASH := 34.0
const REACH := 2.0
const RUN := 5.5                  ## m/s
const SWING := 1.6
const STRIKE := 0.24              ## of the monster's max health per blow (doubled from 0.12)
var _foe: Enemy
var _scan_at := 0.0
var _swing_at := 0.0
var _stats: Combatant             ## the guard as a damage source (no health of its own to lose)


func setup(p_outfit: String, p_home: Vector3, p_terrain: Terrain, p_wander: bool, seed: int) -> void:
	outfit = p_outfit
	home = p_home
	terrain = p_terrain
	wander = p_wander
	_rng.seed = seed


## Townsfolk on the MakeHuman bodies (Humanoid._build_mh), dressed in plain cloth: a man or a
## woman, earthy shirts and trousers, leather boots, hair from black to fair.
const TOWNSFOLK := ["villager", "villager2", "merchant"]
const SHIRTS := [Color(0.45, 0.36, 0.24), Color(0.42, 0.18, 0.12), Color(0.26, 0.32, 0.2), Color(0.55, 0.48, 0.36),
	Color(0.27, 0.29, 0.31), Color(0.46, 0.29, 0.16), Color(0.34, 0.31, 0.28)]
const TROUSERS := [Color(0.25, 0.2, 0.14), Color(0.3, 0.28, 0.24), Color(0.2, 0.22, 0.26), Color(0.38, 0.3, 0.2)]
const HAIR := [Color(0.08, 0.06, 0.05), Color(0.2, 0.12, 0.07), Color(0.35, 0.22, 0.12), Color(0.55, 0.4, 0.22),
	Color(0.62, 0.5, 0.32), Color(0.45, 0.2, 0.1), Color(0.26, 0.16, 0.09)]      # no grey: young bodies, old hair looked odd


const MERCHANT_LOOK := {"mh": "male", "dress": {"gear/cloth_robe": Color(0.36, 0.08, 0.1), "trousers": Color(0.28, 0.07, 0.08),
	"gear/belt": Color(0.62, 0.48, 0.2), "shoes": Color(0.22, 0.13, 0.07), "gear/cloth_cap": Color(0.15, 0.3, 0.22),
	"beard_full": Color(0.32, 0.2, 0.1)}}


## The town's wizard (Settlement): a deep blue Embroidered Robe with gold thread, the mage's hat, a long grey beard.
const WIZARD_LOOK := {"mh": "male", "dress": {
	"gear/ornate_robe": [Color(0.1, 0.13, 0.36), 0, Color(0.78, 0.58, 0.24)], "trousers": Color(0.08, 0.1, 0.26), "gear/belt": Color(0.7, 0.55, 0.2),
	"shoes": Color(0.12, 0.09, 0.07), "gear/mage_head": Color(0.1, 0.13, 0.36), "beard_full": Color(0.7, 0.7, 0.72)}}
const WIZARD_NAMES := ["Aldous", "Merrin", "Thalben", "Ozric", "Belamir", "Fennick", "Quillon", "Erasmus", "Tobias",
	"Alaric", "Cornelius", "Ignatius", "Barnaby", "Lucan", "Mordecai", "Percival", "Septimus", "Wendel"]
## The town's tanner (Settlement): a leather apron over his shirt, gloves, rolled sleeves.
const TANNER_LOOK := {"mh": "male", "dress": {"shirt": Color(0.62, 0.55, 0.42), "gear/leather_chest": Color(0.34, 0.2, 0.1),
	"trousers": Color(0.26, 0.2, 0.14), "gear/belt": Color(0.18, 0.1, 0.05), "gear/leather_hands": Color(0.2, 0.1, 0.08),
	"shoes": Color(0.2, 0.12, 0.06), "beard_chin": Color(0.3, 0.18, 0.09)}}
const TANNER_NAMES := ["Hobb", "Wat", "Dickon", "Gervase", "Osric", "Ranulf", "Tibbot", "Hamon", "Jocelin", "Ulric",
	"Ellis", "Godwin", "Piers", "Randal", "Stephen", "Warin"]
## The crafters by their houses (Settlement, Workshop: they reforge armour, Player.reforge_item).
## The blacksmith in a leather apron over a dark shirt, bare-headed, a full beard, his hammer in hand.
const BLACKSMITH_LOOK := {"mh": "male", "dress": {"shirt": Color(0.24, 0.22, 0.2), "gear/leather_chest": Color(0.2, 0.13, 0.08),
	"trousers": Color(0.16, 0.14, 0.12), "gear/belt": Color(0.1, 0.07, 0.05), "gear/leather_hands": Color(0.14, 0.1, 0.07),
	"shoes": Color(0.12, 0.08, 0.05), "beard_full": Color(0.12, 0.08, 0.05)},
	"weapon": "res://assets/weapons/smith_hammer.glb"}     # (a cross-peen forging hammer: tools/pipeline/smith_hammer.py)
## The leatherworker in his own work: a brigandine coat, breeches, boots.
const LEATHERWORKER_LOOK := {"mh": "male", "dress": {"gear/leather_coat": [Color(0.46, 0.3, 0.16), 1, Color(0.66, 0.52, 0.26)],
	"gear/belt": Color(0.2, 0.12, 0.06), "gear/leather_legs": Color(0.3, 0.2, 0.12), "gear/leather_feet": Color(0.24, 0.14, 0.08),
	"beard_chin": Color(0.42, 0.28, 0.14)}}
## The tailor in a fine tunic with a sash and a cap, the best-dressed in town.
const TAILOR_LOOK := {"mh": "male", "dress": {"gear/cloth_chest": Color(0.14, 0.2, 0.42), "gear/sash": Color(0.7, 0.58, 0.3),
	"trousers": Color(0.3, 0.1, 0.12), "shoes": Color(0.16, 0.1, 0.06), "gear/cloth_cap": Color(0.42, 0.07, 0.06)}}
const CRAFTER_LOOKS := {"blacksmith": BLACKSMITH_LOOK, "leatherworker": LEATHERWORKER_LOOK, "tailor": TAILOR_LOOK}
const CRAFTER_NAMES := {
	"blacksmith": ["Wulfric", "Brand", "Hrothgar", "Eadric", "Torvald", "Gunnar", "Aldwin", "Bjorn", "Cuthbert", "Ivo", "Leofric", "Rowan"],
	"leatherworker": ["Ailwin", "Saer", "Odo", "Baldric", "Herve", "Fulke", "Lambert", "Ivor", "Wystan", "Garnier", "Hugo", "Reyner"],
	"tailor": ["Jasper", "Lucian", "Fabian", "Percival", "Cedric", "Orlando", "Valentin", "Laurent", "Benedict", "Silvan", "Florian", "Damon"],
}
## The tailor when it is a woman: a long gown in the same blue, a gold belt.
const SEAMSTRESS_LOOK := {"mh": "female", "dress": {"gear/cloth_robe": Color(0.14, 0.2, 0.42), "trousers": Color(0.3, 0.1, 0.12),
	"gear/belt": Color(0.7, 0.58, 0.3), "shoes": Color(0.16, 0.1, 0.06), "hair": Color(0.35, 0.22, 0.12)}}
const SEAMSTRESS_NAMES := ["Arabella", "Celestine", "Dorothy", "Evangeline", "Felicity", "Genevieve", "Linnet", "Marguerite", "Octavia", "Rosamund", "Sylvia", "Verity"]
var title := ""
var role := ""                    ## under the name, in angle brackets: <Merchant>, <Wizard>, <Gambler>
## The town's gambler (Settlement): a dashing green doublet with gold, a feathered cap.
const GAMBLER_LOOK := {"mh": "male", "dress": {"shirt": Color(0.12, 0.32, 0.18), "trousers": Color(0.12, 0.1, 0.08),
	"gear/belt": Color(0.75, 0.6, 0.2), "shoes": Color(0.15, 0.09, 0.05), "gear/cloth_cap": Color(0.55, 0.1, 0.12),
	"beard_full": Color(0.2, 0.13, 0.08)}}
## The other towns' gamblers: names you'd count your fingers after shaking hands with.
const GAMBLER_NAMES := ["Slick Vesper", "Three-Fingered Dobb", "Crooked Ambrose", "Weasel Jory", "Silvertongue Fitch",
	"Shifty Barnum", "One-Eyed Cutter", "Greasy Pell", "Quickhands Tobble", "Lucky Snell", "Snake-Eye Morrow",
	"Grubby Lem", "Velvet Crake", "Dicey Mungo", "Smiling Grift", "Rat Wicklow"]
var spots: Array = []             ## zone-local places it strolls between (a farmer), else round home
const MERCHANT_NAMES := ["Godric", "Hamish", "Bertram", "Oswald", "Tobin", "Wilmot", "Ansel", "Crispin", "Dunstan",
	"Edgar", "Fulke", "Gilbert", "Hubert", "Jasper", "Lambert", "Matthias", "Roderick", "Silas"]                   ## a name over the head (the wizard)


## Farmers (Farm): plain linen and wool, work boots; men and women, hair from dark to fair.
static func farmer_look(rng: RandomNumberGenerator, body := "") -> Dictionary:
	var shirts := [Color(0.72, 0.66, 0.54), Color(0.55, 0.47, 0.34), Color(0.44, 0.38, 0.3), Color(0.6, 0.56, 0.5)]
	var mh := body if body != "" else ("male" if rng.randf() < 0.6 else "female")
	return {"mh": mh, "dress": {
		"shirt": shirts[rng.randi() % shirts.size()], "trousers": Color(0.3, 0.24, 0.16).lerp(Color(0.24, 0.26, 0.2), rng.randf()),
		"shoes": Color(0.2, 0.12, 0.06), "hair": HAIR[rng.randi() % HAIR.size()]}}


## The desert lands' people (Desert, Ancient Desert: ROBED_LANDS), whatever their trade: a white
## robe to the ankles and a white cloth over the head and shoulders, a belt or sash, sandals;
## the whites a little apart (bleached, cream, ivory). Beards stay; the cloth hides the hair.
const ROBED_LANDS := ["desert", "ancient"]
var robed := false                ## dressed for the desert (Settlement, Farm)

static func desert_dress(look: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var white := Color(0.93, 0.92, 0.88).lerp(Color(0.9, 0.86, 0.76), rng.randf())
	var dress := {"gear/cloth_robe": white, "trousers": white * 0.92, "gear/belt": Color(0.42, 0.3, 0.18).lerp(Color(0.6, 0.55, 0.45), rng.randf()),
		"shoes": Color(0.36, 0.24, 0.13), "gear/cloth_head": white.lerp(Color(0.97, 0.97, 0.95), 0.5)}
	for part: String in look.get("dress", {}):
		if part.begins_with("beard"):
			dress[part] = look.dress[part]
	if String(look.get("mh", "")) in ["boy", "girl"]:
		dress.erase("gear/belt")            # (it stood out of a small robe at the sides)
	if look.get("dress", {}).has("gear/ornate_robe"):
		dress.erase("gear/cloth_robe")      # (the wizard: his Embroidered Robe, in white and gold)
		dress["gear/ornate_robe"] = [white, 0, Color(0.74, 0.55, 0.2)]
	var out := look.duplicate()
	out.dress = dress
	return out


## A child (tools/build_children.sh), "boy" or "girl": bright, simple clothes; some girls in a long
## dress.
static func child_look(rng: RandomNumberGenerator, body: String) -> Dictionary:
	var tops := [Color(0.62, 0.24, 0.2), Color(0.25, 0.4, 0.58), Color(0.3, 0.48, 0.28), Color(0.72, 0.56, 0.24), Color(0.68, 0.62, 0.5), Color(0.5, 0.34, 0.5)]
	var top: Color = tops[rng.randi() % tops.size()]
	var hair: Color = HAIR[rng.randi() % HAIR.size()]
	var shoes := Color(0.25, 0.15, 0.08)
	var legs := Color(0.36, 0.28, 0.19).lerp(Color(0.26, 0.28, 0.32), rng.randf())
	if body == "girl":
		if rng.randf() < 0.6:
			return {"mh": body, "dress": {"gear/cloth_robe": top, "trousers": legs, "shoes": shoes, "hair": hair}}
		return {"mh": body, "dress": {"shirt": top, "trousers": legs, "shoes": shoes, "hair": hair}}
	return {"mh": body, "dress": {"shirt": top, "trousers": legs, "shoes": shoes, ["hair", "hair_messy", "hair_neat"][rng.randi() % 3]: hair}}


static func townsfolk_look(rng: RandomNumberGenerator) -> Dictionary:
	return {"mh": "male" if rng.randf() < 0.55 else "female", "dress": {
		"shirt": SHIRTS[rng.randi() % SHIRTS.size()], "trousers": TROUSERS[rng.randi() % TROUSERS.size()],
		"shoes": Color(0.22, 0.13, 0.07).lerp(Color(0.32, 0.22, 0.12), rng.randf()),
		"hair": HAIR[rng.randi() % HAIR.size()]}}


func _ready() -> void:
	BlobShadow.attach(self, 0.5)
	if look.is_empty() and outfit == "merchant":
		look = MERCHANT_LOOK                # (a rich robe and a cap: told apart from the villagers)
	elif look.is_empty() and outfit == "wizard":
		look = WIZARD_LOOK
	elif look.is_empty() and outfit == "gambler":
		look = GAMBLER_LOOK
	elif look.is_empty() and outfit == "tanner":
		look = TANNER_LOOK
	elif look.is_empty() and outfit in TOWNSFOLK:
		look = townsfolk_look(_rng)
	if robed and look.has("mh"):
		look = desert_dress(look, _rng)
	position = home
	position.y = terrain.height_at(home.x, home.z)
	rotation.y = atan2(home.x, home.z) if is_nan(face) else face      # face the plaza's center (units face -Z)
	_target = home
	_wait = _rng.randf_range(1.0, 6.0)
	if World.player == null:
		_build()                            # (no hero to come near: a picture)
	if title != "":
		add_to_group("npc")
		var l := NameTag.new()
		l.text = title + ("\n<%s>" % role if role != "" else "")
		l.head_drop = HEAD_DROP
		l.font_size = 20
		l.outline_size = 7
		l.modulate = Color(0.65, 0.75, 1.0)
		l.position.y = 2.15 * size * tall
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM      # (two lines: they grow upward, clear of the head)
		l.visibility_range_end = 40.0
		add_child(l)
		_name_h = (ThemeDB.fallback_font.get_height(l.font_size) * (2 if role != "" else 1) + l.line_spacing + l.outline_size * 0.5) * l.pixel_size


## The figure itself, made when the hero comes within SLEEP m, one person a frame, the nearest first
## (build_some, ZoneManager): a town's or a castle's people all made as their zone came in, 20-60 ms
## each, held the game at 7-10 frames a second for seconds.
func _build() -> void:
	if _model != null:
		return
	_model = Humanoid.new()
	add_child(_model)
	_model.build(look if not look.is_empty() else {"outfit": "res://assets/characters/%s/%s" % [outfit, outfit], "pick": [1, 1, 1, 1, 1]})
	_model.scale = Vector3.ONE * size
	for gi in _model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).visibility_range_end = 90.0


static var _waiting: Array = []    ## villagers near the hero without their figure yet
var _asked := false


## Makes the nearest waiting villager's figure; true when it made one.
static func build_some() -> bool:
	var best: Villager = null
	var best_d := INF
	var live: Array = []
	for v in _waiting:
		if not is_instance_valid(v) or not (v as Villager).is_inside_tree():
			if is_instance_valid(v):
				(v as Villager)._asked = false
			continue
		live.append(v)
		var d: float = World.view_pos().distance_squared_to((v as Villager).global_position)
		if d < best_d:
			best_d = d
			best = v
	_waiting = live
	if best == null:
		return false
	_waiting.erase(best)
	best._build()
	return true


const HEAD_DROP := 0.5             ## m from the name down to the face (NameTag)


## The quest mark over the head: "!", "?" or "" (QuestMark).
func mark(kind: String) -> void:
	QuestMark.put(self, kind, (2.15 if title != "" else 1.95) * size * tall, _name_h, _bubble)


## Says something: a speech bubble over the name (SpeechBubble), `seconds` long (0: long
## enough to read it).
func say(text: String, seconds := 0.0) -> void:
	if _bubble == null:
		_bubble = SpeechBubble.new()
		_bubble.speaker = self
		_bubble.height = (2.15 if title != "" else 1.95) * size * tall
		_bubble.name_h = _name_h                  # (over the name's lines)
		add_child(_bubble)
	_bubble.show_text(text, seconds)
	if World.player and not driven and World.player.global_position.distance_to(global_position) < 40.0:      # (not the children's shouts at play)
		World.player.heard.emit(title if title != "" else outfit.capitalize(), text)
	if OS.get_cmdline_user_args().has("--print-speech"):
		print("SAY %s: %s" % [title if title != "" else outfit, text])      # test


var _bubble: SpeechBubble
var _name_h := 0.0                 ## the name's height over the head (SpeechBubble.name_h)
## Called somewhere (Farm: by the pig pen while the hero is after one of the pigs): walks there
## (zone-local) and stands, facing `stay_face` (world yaw) unless the hero is close. INF: free.
var stay := Vector3.INF
var stay_face := 0.0
## The way to `stay` where it isn't straight (Farm: through the house's door): these points first.
var route: Array[Vector3] = []
var ground := Callable()          ## (x, z) -> the height there, zone-local (Farmhouse.ground: its steps and floor); not set: the terrain
var stay_speed := WALK * 1.4      ## m/s on the way there (a child following the hero runs)
var size := 1.0                   ## the figure's scale
## A child (child_look): how tall as a share of a grown-up, for its name, its speech and its stride.
const CHILD_TALL := 0.7
var tall := 1.0
var driven := false               ## moved by someone else (Children: drive)


var _far_at := 0.0
var _far := false
const SLEEP := 130.0               ## m from the hero: nobody sees them (drawn to 90): they stand still


func _process(dt: float) -> void:
	_far_at -= dt
	if _far_at <= 0.0:
		_far_at = 0.5
		var pl := World.player
		var far := pl != null and _foe == null and pl.global_position.distance_to(global_position) > SLEEP
		if far != _far:
			_far = far
			if _model:
				_model.process_mode = Node.PROCESS_MODE_DISABLED if far else Node.PROCESS_MODE_INHERIT
		if _model == null and not far and not _asked:
			_asked = true
			_waiting.append(self)
	if _far or _model == null:
		return
	if guard and _fight(dt):
		return
	if stay != Vector3.INF:
		_stay(dt)
		return
	if driven:
		return
	var p := World.player
	var close := p != null and p.global_position.distance_to(global_position) < 6.0
	var to := _target - position
	to.y = 0.0
	if close and to.length() < 0.5 or (close and not wander):
		# Face the hero.
		var d := p.global_position - global_position
		_turn_steps(_face(Vector3(d.x, 0, d.z), dt), dt)
		return
	if not wander:
		var was := rotation.y
		if not is_nan(face):
			rotation.y = lerp_angle(rotation.y, face, minf(1.0, dt * 3.0))      # back to the post
		_turn_steps(absf(angle_difference(was, rotation.y)), dt)
		return
	var others := _others()
	if to.length() < 0.3 or (to.length() < TAKEN_R and _taken(_target, others)):
		_target = Vector3(position.x, 0, position.z)          # (someone stands there: here will do)
		var apart := _apart(others, PERSONAL)
		if apart.length() > 0.01:
			# Too close to another standing about: a few slow steps away.
			position += apart.normalized() * minf(WALK * 0.5 * dt, apart.length())
			position.y = _ground()
			_target = Vector3(position.x, 0, position.z)
			_model.anim.set_move("walk", 0.5 * WALK / float(CharAnimator.CLIP_SPEED.walk))
			return
		_model.anim.set_move("idle")
		_wait -= dt
		if _wait <= 0.0:
			_target = _next_spot(others)
			_wait = _rng.randf_range(3.0, 10.0)
		return
	var dir := to.normalized()
	# Keeping clear of the others: pushed off the ones close by, and one ahead in the way walked
	# round on the right (both turn their own right: they pass).
	var push := _apart(others, PERSONAL * 1.6)
	for o: Villager in others:
		var d := o.position - position
		d.y = 0.0
		if d.length() < PERSONAL * 2.5 and d.length() < to.length() and dir.dot(d.normalized()) > 0.7:
			push += dir.cross(Vector3.UP) * (1.0 - d.length() / (PERSONAL * 2.5))
	if push.length() > 0.001:
		dir = (dir + push * 1.5).normalized()
	var step := dir * minf(WALK * dt, to.length())
	position += step
	position.y = _ground()
	_face(dir, dt)
	_model.anim.set_move("walk", WALK / float(CharAnimator.CLIP_SPEED.walk))


## One step of someone else's steering (Children): to `next` (zone-local) at `vel`.
func drive(next: Vector3, vel: Vector3, dt: float) -> void:
	position = next
	position.y = _ground()
	var speed := Vector2(vel.x, vel.z).length()
	if _model == null:
		return                              # (not made yet: nobody near)
	if speed < 0.2:
		_model.anim.set_move("idle")
		return
	_face(vel, dt)
	if speed > 2.0:
		_model.anim.set_move("run", speed / float(CharAnimator.CLIP_SPEED.run) / tall)
	else:
		_model.anim.set_move("walk", speed / float(CharAnimator.CLIP_SPEED.walk) / tall)


## Turns on the spot toward `dir` (world).
func turn_to(dir: Vector3, dt: float) -> void:
	_turn_steps(_face(Vector3(dir.x, 0, dir.z), dt), dt)


func _ground() -> float:
	return float(ground.call(position.x, position.z)) if ground.is_valid() else terrain.height_at(position.x, position.z)


func _stay(dt: float) -> void:
	while not route.is_empty() and Vector2(route[0].x - position.x, route[0].z - position.z).length() < 0.35:
		route.pop_front()
	var to := (route[0] if not route.is_empty() else stay) - position
	to.y = 0.0
	if to.length() > 0.3:
		var dir := to.normalized()
		var speed := stay_speed
		if route.is_empty():
			var push := _apart(_others(), PERSONAL)
			if push.length() > 0.001 and to.length() > 1.0:
				dir = (dir + push * 1.5).normalized()
		else:
			# One after the other through a door: behind one just ahead, a little slower.
			for o: Villager in _others():
				var d := o.position - position
				d.y = 0.0
				if d.length() < PERSONAL and d.dot(dir) > 0.0 and (d.dot(dir) > 0.05 or o.get_index() < get_index()):
					speed *= 0.45
					break
		position += dir * minf(speed * dt, to.length())
		position.y = _ground()
		_face(dir, dt)
		if stay_speed > 2.6:
			_model.anim.set_move("run", stay_speed / float(CharAnimator.CLIP_SPEED.run) / (size * tall))
		else:
			_model.anim.set_move("walk", stay_speed / float(CharAnimator.CLIP_SPEED.walk) / (size * tall))
		_target = Vector3(position.x, 0, position.z)
		return
	var p := World.player
	var was := rotation.y
	if p != null and p.global_position.distance_to(global_position) < 4.0:
		var d := p.global_position - global_position
		_face(Vector3(d.x, 0, d.z), dt)
	else:
		rotation.y = lerp_angle(rotation.y, stay_face, minf(1.0, dt * 4.0))
	_turn_steps(absf(angle_difference(was, rotation.y)), dt)
	_target = Vector3(position.x, 0, position.z)


## Villagers keep apart (they have no collision): PERSONAL m between them, a spot within
## TAKEN_R m of one standing there is taken (walking there ends short of it), and the next spot
## is one nobody stands at or walks to (the farmer and his wife shared their spots and ended up
## in one another, or walked through each other).
const PERSONAL := 1.1
const TAKEN_R := 1.6


## The other strolling villagers beside this one (the same farm or plaza).
func _others() -> Array:
	var out := []
	var par := get_parent()
	if par == null:
		return out
	for c in par.get_children():
		if c != self and c is Villager and (c as Villager).wander and not (c as Villager).guard:
			out.append(c)
	return out


## Away from the others nearer than `within` m: summed, more the nearer.
func _apart(others: Array, within: float) -> Vector3:
	var push := Vector3.ZERO
	for o: Villager in others:
		var d := position - o.position
		d.y = 0.0
		var l := d.length()
		if l < within:
			push += (d / l if l > 0.01 else Vector3(cos(float(get_instance_id() % 628) / 100.0), 0, sin(float(get_instance_id() % 628) / 100.0))) * (within - l) / within
	return push


## Whether another villager stands (or is about to: walking there, close) at `at`.
func _taken(at: Vector3, others: Array) -> bool:
	for o: Villager in others:
		var op := Vector3(o.position.x, 0, o.position.z)
		var ot := Vector3(o._target.x, 0, o._target.z)
		if op.distance_to(at) < TAKEN_R or ot.distance_to(at) < TAKEN_R:
			return true
	return false


## Where to go next: one of its places (a farmer) or somewhere on the plaza round home, one
## nobody else stands at or heads for (a few tries; else the last one).
func _next_spot(others: Array) -> Vector3:
	var at := Vector3(position.x, 0, position.z)
	for k in 8:
		if not spots.is_empty():
			var sp: Vector3 = spots[_rng.randi() % spots.size()]
			at = Vector3(sp.x, 0, sp.z)
		else:
			var a := _rng.randf() * TAU
			var r := _rng.randf_range(3.0, 12.0)
			at = home + Vector3(cos(a) * r, 0, sin(a) * r)
		if not _taken(at, others):
			break
	return at


## Turns toward dir; returns how far it turned (radians).
func _face(dir: Vector3, dt: float) -> float:
	if dir.length() < 0.01:
		return 0.0
	var want := atan2(-dir.x, -dir.z)        # units face -Z
	var was := rotation.y
	rotation.y = lerp_angle(rotation.y, want, minf(1.0, dt * 5.0))
	return absf(angle_difference(was, rotation.y))


## Standing, turned by `turned` radians this frame: turning on the spot takes small shuffling
## steps, the hero's own (the walk cycle, slowly: Player's turn on the spot); else idle.
var _yaw_rate := 0.0                   ## rad/s, smoothed (as Player's)

func _turn_steps(turned: float, dt: float) -> void:
	_yaw_rate = lerpf(_yaw_rate, turned / maxf(dt, 0.001), 1.0 - exp(-10.0 * dt))
	if _model == null:
		return
	if _yaw_rate > 0.6:
		_model.anim.set_move("walk", clampf(_yaw_rate / Player.TURN_SPEED, 0.4, 1.0) * 0.9)
	else:
		_model.anim.set_move("idle")


## The post in world space (home is zone-local).
func _post() -> Vector3:
	return get_parent().to_global(home) if get_parent() is Node3D else home


## The guard's fight (true while busy with it: chasing a monster, striking or walking back).
func _fight(dt: float) -> bool:
	var t := Combatant.now()
	var post := _post()
	if t >= _scan_at:
		_scan_at = t + 0.3
		if _foe == null or not _wants(_foe, post, LEASH):
			_foe = null
			var best := SIGHT
			for e in World.enemies:
				var d := e.global_position.distance_to(post)
				if d < best and _wants(e, post, SIGHT):
					best = d
					_foe = e
	if _foe != null:
		var to := _foe.global_position - global_position
		to.y = 0.0
		var reach := REACH + float(_foe.data.get("radius", 0.5))
		if to.length() > reach:
			_move(to, RUN, dt)
			_model.anim.set_move("run", RUN / float(CharAnimator.CLIP_SPEED.run))
		else:
			_face(to, dt)
			_model.anim.set_move("idle")
			if t >= _swing_at:
				_swing_at = t + SWING
				_strike(_foe)
		return true
	# No monster: back to the post.
	var back := post - global_position
	back.y = 0.0
	if back.length() > 0.4:
		_move(back, RUN * 0.6, dt)
		_model.anim.set_move("run", RUN * 0.6 / float(CharAnimator.CLIP_SPEED.run))
		return true
	return false


## Whether the guard goes for monster `e`: alive, near the post, and coming for the village
## (in a chase, or inside the wall); a polymorphed sheep is left alone.
func _wants(e: Enemy, post: Vector3, within: float) -> bool:
	if not is_instance_valid(e) or e.stats == null or e.stats.dead or not e.visible or e.is_sheep() or e.controller != null:
		return false                 # (a hunter's beast or one under Mind Control: on the hero's side)
	if e.global_position.distance_to(post) > within:
		return false
	var inside: bool = get_parent() is Node3D and (e.global_position - (get_parent() as Node3D).global_position).length() < wall_r
	return e.state == Enemy.State.CHASE or inside


func _move(dir: Vector3, speed: float, dt: float) -> void:
	var step := dir.normalized() * minf(speed * dt, dir.length())
	global_position += step
	position.y = terrain.height_at(position.x, position.z)
	_face(dir, dt)


func _strike(e: Enemy) -> void:
	if _stats == null:
		_stats = Combatant.new()
		_stats.name = "Stats"
		_stats.display_name = "Guard"
		_stats.body = self
		add_child(_stats)
		_stats.setup(10, {"hp": 1000.0, "attack": 20.0, "defense": 20.0})
	_model.anim.play_shot("attack1")
	e.mark_guard_hit()
	e.turn_on_guard(self)                 # the monster fights him now, not the hero
	e.stats.take_damage(maxi(1, roundi(e.stats.max_hp * STRIKE * randf_range(0.85, 1.0))), false, _stats)
	Audio.hit("sword", false, -4.0, e.surface())
