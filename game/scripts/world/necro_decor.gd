class_name NecroDecor
extends CryptDecor
## The Necropolis's halls (Dungeon kind "necropolis", Dungeon._necro_plan; design/dungeons.md
## 10b): the Undead King's residence, a palace under the earth, nothing like the Mausoleum's
## crypt (no niches of the dead in the walls, no coffins, no crosses). Black basalt (the walls'
## own: shaders/cave.gdshader, "necro"), walls upright and high.
## - The galleries: pilasters with a skull on the capital every BAY m along both walls; in the
##   bays between them, in turn, a torch, a banner (his crowned skull) and a statue of the king.
## - The great hall: two colonnades, a royal carpet down the middle between two braziers,
##   guardian statues either side of the king's way and of the way in, urns in the corners.
## - A necromancer's hall: his ritual circle (CryptDecor), four columns round it, braziers by
##   the far wall, sarcophagi along the sides.
## - A side hall a gallery runs through: rows of sarcophagi, candles, urns.
## - A burial vault: a sarcophagus heaped with skulls, urns, skulls, a sigil glowing on the wall.
## - The throne hall: a colonnade, statues of the king between the columns, the carpet up to a
##   stepped dais with his throne (gold spikes along its back like his crown's), banners behind
##   it, braziers before it, his treasure heaped round it: he wants it seen.
## The statues, columns, braziers, banners, urns, treasure and sarcophagi are models
## (game_src/batch25.sh, batch26.sh); the pilasters, dais, throne and carpet are built here.

const P := "res://assets/props/necropolis/"
const STATUE := P + "king_statue.glb"
const COLUMN := P + "skull_column.glb"
const BRAZIER := P + "brazier.glb"
const BANNER := P + "banner.glb"
const TREASURE := P + "treasure.glb"
const URN := P + "urn.glb"
const SARCOPHAGUS := P + "sarcophagus.glb"
const SARCOPHAGUS_BONES := P + "sarcophagus_bones.glb"

const BAY := 4.5                               ## m between two pilasters
const PIER_W := 0.9
const PIER_D := 0.32                           ## m a pilaster stands out of the wall
const COLUMN_H := 10.0                         ## the column model's height, on its pedestal...
const PEDESTAL_H := 2.9                        ## ...up to the ceiling (Dungeon._ceil_y: the wall's top and cornice)
const PEDESTAL_W := 2.0
const STATUE_H := 4.2
const GUARD_H := 6.4                           ## the great hall's guardians
const BANNER_H := 5.0
const BANNER_TOP := 9.4                        ## (under the upper frieze)
const WAX := Color(0.78, 0.74, 0.6)
const FLAME := Color(0.8, 1.0, 0.45)           ## the candles' (unshaded: the glow mesh)
const SIGIL := Color(0.55, 1.0, 0.32)
const GOLD := Color(0.72, 0.55, 0.2)
const CARPET := Color(0.2, 0.06, 0.2)          ## royal purple, faded
const CARPET_EDGE := Color(0.55, 0.42, 0.15)

var _pieces := 0


func build(p_dg: Dungeon, rng: RandomNumberGenerator) -> void:
	dg = p_dg
	_rng = rng
	_stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	_props.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plan: Dictionary = dg.plan
	var king_at := dg.king_index()
	_great_hall(plan.caves[0])
	for bi in plan.bosses.size():
		if bi == king_at:
			_throne_hall(plan.bosses[bi])
		elif dg.boss_kind(bi) == "death_knight":
			_knight_hall(plan.bosses[bi])
		else:
			_necromancer_hall(plan.bosses[bi])
	for c in plan.get("sides", []):
		if c.get("grotto", false):
			_vault(c)
		else:
			_side_hall(c)
	# The king's way (the tunnel after the way in): the carpet from the great hall to the
	# throne hall.
	if king_at >= 0:
		var pts: Array = plan.tunnels[king_at + 1].pts
		for i in pts.size() - 1:
			_carpet(pts[i], pts[i + 1], 0.002 * (i + 1))
	for ti in plan.tunnels.size():
		_gallery(plan.tunnels[ti], ti == 0, ti == king_at + 1)
	facades = _pieces
	_finish()


# --- the halls ----------------------------------------------------------------------------------

## A point of a hall: `x` across (to its right, looking along its dir), `z` along its dir, from
## its middle.
static func _at(c: Dictionary, x: float, z: float) -> Vector2:
	var d: Vector2 = c.dir
	return (c.c as Vector2) + Vector2(-d.y, d.x) * x + d * z


## The yaw that turns a model's front (+Z) toward `face` (x, z). (A unit's front is -Z: the
## test views' spots turn by _yaw(-face).)
static func _yaw(face: Vector2) -> float:
	return atan2(face.x, face.y)


static func _v3(q: Vector2, y := 0.0) -> Vector3:
	return Vector3(q.x, y, q.y)


func _great_hall(c: Dictionary) -> void:
	var h: Vector2 = c.half
	var d: Vector2 = c.dir
	for sx: float in [-1.0, 1.0]:
		for z in [-6.6, -2.2, 2.2, 6.6]:
			_column(_at(c, sx * 7.5, z))
		# The guardians either side of the king's way (the far wall) and of the way in, beyond
		# its braziers.
		_statue(_at(c, sx * 6.0, h.y - 1.1), -d, GUARD_H)
		_statue(_at(c, sx * 6.0, -h.y + 1.1), d, GUARD_H)
		for sz: float in [-1.0, 1.0]:
			_urn(_at(c, sx * (h.x - 1.0), sz * (h.y - 1.0)))
	_carpet(_at(c, 0, -h.y), _at(c, 0, h.y), 0.0)
	_way_braziers(c)
	_hall_walls(c, 2)
	spots.append(["great_hall", _v3(_at(c, 0, -h.y + 2.0)), _yaw(-d)])


func _necromancer_hall(c: Dictionary) -> void:
	var h: Vector2 = c.half
	var d: Vector2 = c.dir
	_ritual_circle(c.c)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_column(_at(c, sx * 4.8, sz * 3.6))
		_brazier(_at(c, sx * 3.2, h.y - 1.4), 1.4, true)
		_statue(_at(c, sx * 4.4, -h.y + 1.0), d, STATUE_H)
		_sarcophagus(_at(c, sx * (h.x - 1.3), 0.0), d, _rng.randf() < 0.3)
		_skull_heap(_at(c, sx * (h.x - 1.1), sx * (h.y - 1.2)), _rng.randi_range(7, 11))
		_urn(_at(c, sx * (h.x - 0.9), -sx * (h.y - 1.0)))
	_hall_walls(c, 1)
	spots.append(["circle", _v3(_at(c, 0, -h.y + 2.0)), _yaw(-d)])


## A death knight's hall: his open tomb on a low plinth behind him (where he rose from; his
## chest beyond it),
## his fallen companions' sarcophagi along the walls, braziers, the banners of the king.
func _knight_hall(c: Dictionary) -> void:
	var h: Vector2 = c.half
	var d: Vector2 = c.dir
	var back := _at(c, 0, h.y - 3.9)
	var xf := Transform3D(Basis(Vector3.UP, _yaw(-d)), _v3(back))
	box(_stone, xf, Vector3(0, 0.15, 0), Vector3(4.0, 0.3, 2.2))
	box(_stone, xf, Vector3(0, 0.36, 0), Vector3(3.5, 0.14, 1.7))
	_collide_steps(xf, Vector4(-2.3, 2.3, -1.4, 1.4), Vector4(-1.65, 1.65, -0.75, 0.75), 0.43)      # (his way to the chest)
	var tomb := _model(SARCOPHAGUS_BONES, back, 2.6, -d, false, 0.43)       # (across the hall)
	if tomb:
		Placement.add_box_collision(tomb, 0.8)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_column(_at(c, sx * 4.8, sz * 3.6))
		_brazier(_at(c, sx * 3.4, h.y - 3.0), 1.6, true)
		_statue(_at(c, sx * 4.4, -h.y + 1.0), d, STATUE_H)
		for z in [-2.0, 2.0]:
			_sarcophagus(_at(c, sx * (h.x - 1.3), z), d, _rng.randf() < 0.3)
		_urn(_at(c, sx * (h.x - 0.9), h.y - 0.9))
	_hall_walls(c, 1)
	spots.append(["knight", _v3(_at(c, 0, -h.y + 2.0)), _yaw(-d)])


func _throne_hall(c: Dictionary) -> void:
	var h: Vector2 = c.half
	var d: Vector2 = c.dir
	var across := Vector2(-d.y, d.x)
	var dz := h.y - 2.8                              # the dais's middle
	for sx: float in [-1.0, 1.0]:
		for z in [-9.0, -4.5, 0.0, 4.5]:
			_column(_at(c, sx * 6.0, z))
		for z in [-6.75, -2.25, 2.25]:
			_statue(_at(c, sx * (h.x - 1.0), z), across * -sx, STATUE_H)
		_brazier(_at(c, sx * 4.4, dz - 3.4), 1.6, true)
		_treasure(_at(c, sx * (h.x - 1.6), h.y - 1.4), 2.6)
		_urn(_at(c, sx * (h.x - 0.9), -h.y + 1.0))
	# His treasure beside the dais (the chest stands on the other side: _necro_plan).
	var chest: Vector2 = c.chest
	var other := -1.0 if (chest - (c.c as Vector2)).dot(across) > 0.0 else 1.0
	_treasure(_at(c, other * 4.9, dz + 0.4), 2.4)
	_treasure(_at(c, other * 4.4, dz - 2.0), 1.6)
	_dais_and_throne(_at(c, 0, dz), -d)
	_carpet(_at(c, 0, -h.y), _at(c, 0, dz - 2.5), 0.0)
	for x in [-3.0, 0.0, 3.0]:
		_banner(_at(c, x, h.y), -d, 6.6 if x == 0.0 else BANNER_H, 9.8 if x == 0.0 else BANNER_TOP)
	_way_braziers(c)
	_hall_walls(c, 2, true)
	spots.append(["throne", _v3(_at(c, 0, dz - 7.0)), _yaw(-d)])


func _side_hall(c: Dictionary) -> void:
	var h: Vector2 = c.half
	var d: Vector2 = c.dir
	for sx: float in [-1.0, 1.0]:
		for z in [-2.3, 2.3]:
			_sarcophagus(_at(c, sx * 3.9, z), d, _rng.randf() < 0.25)
		_candles(_at(c, sx * 3.9, 0.0), _rng.randi_range(4, 7), 0.3)
		for sz: float in [-1.0, 1.0]:
			_urn(_at(c, sx * (h.x - 0.9), sz * (h.y - 0.9)))
	_hall_walls(c, 1)
	spots.append(["side_hall", _v3(_at(c, 0, -h.y + 1.5)), _yaw(-d)])


func _vault(c: Dictionary) -> void:
	var h: Vector2 = c.half
	var d: Vector2 = c.dir
	var sx := 1.0 if _rng.randf() < 0.5 else -1.0
	_sarcophagus(_at(c, sx * (h.x - 1.4), 0.2), d, true)
	_urn(_at(c, -sx * (h.x - 0.8), h.y - 0.8))
	_urn(_at(c, sx * (h.x - 0.8), h.y - 0.8))
	_skull_heap(_at(c, -sx * (h.x - 1.0), -0.6), _rng.randi_range(8, 12))
	_candles(_at(c, sx * (h.x - 1.2), -h.y + 1.6), _rng.randi_range(5, 8), 0.35)
	var back: Vector2 = _at(c, 0, h.y)
	_sigil(Transform3D(Basis(Vector3.UP, _yaw(-d)), _v3(back) - Vector3(d.x, 0, d.y) * 0.02), Vector3(0, 3.0, 0), 0.8)
	spots.append(["vault", _v3(_at(c, 0, -h.y + 1.2)), _yaw(-d)])


## A brazier left and right of every way out of a hall (where its wall opens), a little into
## the hall: they mark the ways and keep the floor between them free.
func _way_braziers(c: Dictionary) -> void:
	var h: Vector2 = c.half
	var d: Vector2 = c.dir
	var across := Vector2(-d.y, d.x)
	# [middle, along the wall, into the hall, length]
	var walls := [[_at(c, 0, h.y), across, -d, 2.0 * h.x], [_at(c, 0, -h.y), across, d, 2.0 * h.x],
		[_at(c, h.x, 0), d, -across, 2.0 * h.y], [_at(c, -h.x, 0), d, across, 2.0 * h.y]]
	const STEP := 0.25
	for w: Array in walls:
		var mid: Vector2 = w[0]
		var along: Vector2 = w[1]
		var into: Vector2 = w[2]
		var half := float(w[3]) * 0.5
		var run_from := INF
		var t := -half + 0.5
		while t <= half - 0.5 + STEP:
			var open := t <= half - 0.5 and dg.sdf(mid + along * t - into * 0.5) < 0.0
			if open and run_from == INF:
				run_from = t
			elif not open and run_from != INF:
				if t - run_from > 2.0:
					for e: float in [run_from - 0.9, t + 0.9 - STEP]:
						if absf(e) < half - 0.8:
							_brazier(mid + along * e + into * 1.3, 1.6, true)
				run_from = INF
			t += STEP


## A hall's walls: pilasters at even steps from each wall's middle (where it runs flat: not in
## an opening), a banner in most bays between them, a torch in `torches` of each side wall's.
func _hall_walls(c: Dictionary, torches: int, no_far_banners := false) -> void:
	var h: Vector2 = c.half
	var d: Vector2 = c.dir
	var across := Vector2(-d.y, d.x)
	# A soft light high up: the vault and the upper frieze (the fires light only the floor).
	var up := OmniLight3D.new()
	up.light_color = Color(0.8, 0.85, 0.7)
	up.light_energy = 0.9
	up.omni_range = maxf(h.x, h.y) + 8.0
	up.omni_attenuation = 0.6
	up.position = _v3(c.c, dg._wall_h * 0.8)
	add_child(up)
	# [middle, along the wall, into the hall, length, the far wall]
	var walls := [[_at(c, 0, h.y), across, -d, 2.0 * h.x, true], [_at(c, 0, -h.y), across, d, 2.0 * h.x, false],
		[_at(c, h.x, 0), d, -across, 2.0 * h.y, false], [_at(c, -h.x, 0), d, across, 2.0 * h.y, false]]
	for wi in walls.size():
		var w: Array = walls[wi]
		var into: Vector2 = w[2]
		var m := int(floor((float(w[3]) - 2.4) / BAY))
		var piers: Array = []
		for i in m + 1:
			var t := (float(i) - m * 0.5) * BAY
			var p: Vector2 = (w[0] as Vector2) + (w[1] as Vector2) * t
			piers.append(_pilaster(p, into) if _flat_wall(p, into, 0.7) else null)
		var lit := 0
		for i in piers.size() - 1:
			if piers[i] == null or piers[i + 1] == null:
				continue
			var mid: Vector2 = ((piers[i] as Vector2) + (piers[i + 1] as Vector2)) * 0.5
			if not _flat_wall(mid, into, 1.2):
				continue
			if wi >= 2 and lit < torches and i % 2 == 1:
				dg._wall_torch(mid + into * 1.0, -into, 2.0)
				lit += 1
			elif not (bool(w[4]) and no_far_banners):
				_banner(mid, into, BANNER_H, BANNER_TOP)


# --- the galleries ------------------------------------------------------------------------------

## A gallery's walls, leg by leg: pilasters every BAY m (where the wall runs flat), and in the
## bays between them in turn a torch, a banner, a statue of the king, a banner (the way in:
## no statues; the king's way: statues in two bays of four).
func _gallery(t: Dictionary, entry: bool, kings_way: bool) -> void:
	var pts: Array = t.pts
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var r := minf(float(t.r[i]), float(t.r[i + 1]))
		var u := (b - a).normalized()
		var length := a.distance_to(b)
		var m := int(floor((length - 2.0) / BAY))
		if m < 1:
			continue
		var t0 := (length - m * BAY) * 0.5
		for side: float in [-1.0, 1.0]:
			var n := Vector2(-u.y, u.x) * side          # out of the gallery
			var piers: Array = []
			for k in m + 1:
				var p := a + u * (t0 + k * BAY) + n * r
				piers.append(_pilaster(p, -n) if _flat_wall(p, -n, 0.7) else null)
			for k in m:
				if piers[k] == null or piers[k + 1] == null:
					continue
				var mid: Vector2 = ((piers[k] as Vector2) + (piers[k + 1] as Vector2)) * 0.5
				if not _flat_wall(mid, -n, 1.2):
					continue
				var slot := (k + (2 if side > 0.0 else 0)) % 4
				if slot == 0:
					dg._wall_torch(mid - n * 1.0, n, 2.0)
				elif (slot == 2 and not entry) or (kings_way and slot == 3):
					_statue(mid - n * 0.8, -n, STATUE_H)
				else:
					_banner(mid, -n, BANNER_H, BANNER_TOP)


## Whether the wall at p (on it; `n` into the room) runs flat `half` m either way: rock just
## behind it, open in front.
func _flat_wall(p: Vector2, n: Vector2, half: float) -> bool:
	var t := Vector2(-n.y, n.x)
	for e: float in [-half, 0.0, half]:
		var q := p + t * e
		if dg.sdf(q - n * 0.3) < 0.0 or dg.sdf(q + n * 0.6) > -0.25:
			return false
	return true


# --- pieces -------------------------------------------------------------------------------------

## A pilaster against the wall at p (n into the room): a pier of the wall's basalt the walls'
## height, a base and a capital, a skull on the capital. Returns p.
func _pilaster(p: Vector2, n: Vector2) -> Vector2:
	var xf := Transform3D(Basis(Vector3.UP, _yaw(n)), _v3(p))
	var top := dg._wall_h
	box(_stone, xf, Vector3(0, top * 0.5, PIER_D * 0.5 - 0.15), Vector3(PIER_W, top, PIER_D + 0.3))
	box(_stone, xf, Vector3(0, 0.28, PIER_D * 0.5 - 0.1), Vector3(PIER_W + 0.24, 0.56, PIER_D + 0.32))
	box(_stone, xf, Vector3(0, top - 0.55, PIER_D * 0.5 - 0.1), Vector3(PIER_W + 0.24, 0.3, PIER_D + 0.32))
	box(_stone, xf, Vector3(0, top - 0.2, PIER_D * 0.5 - 0.1), Vector3(PIER_W + 0.36, 0.4, PIER_D + 0.44))
	_skull_at(xf, Vector3(0, top - 0.95, PIER_D + 0.02), 1.6)
	_collide_box(p + n * (PIER_D * 0.5), _yaw(n), Vector3(PIER_W + 0.24, 2.0, PIER_D + 0.1))
	return p


## A model from the batch, its footprint's middle at q on the floor (or at `y`), sized by its
## height (or its width), its front (+Z) turned toward `face`.
func _model(path: String, q: Vector2, size: float, face: Vector2, by_height := true, y := 0.0) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = load(path).instantiate()
	add_child(n)
	var bb := Placement._aabb(n)
	var s := size / maxf(bb.size.y if by_height else maxf(bb.size.x, bb.size.z), 0.001)
	var yaw := _yaw(face)
	n.scale = Vector3.ONE * s
	n.rotation.y = yaw
	var c := bb.get_center()
	var off := Basis(Vector3.UP, yaw) * Vector3(-c.x * s, 0, -c.z * s)
	n.position = Vector3(q.x + off.x, y - bb.position.y * s, q.y + off.z)
	_pieces += 1
	return n


## A column with a skull capital on a square pedestal of the walls' basalt (scaled up to the
## high ceiling it grew too thick: the pedestal takes the rest).
func _column(q: Vector2) -> void:
	var xf := Transform3D(Basis(), _v3(q))
	var w := PEDESTAL_W
	box(_stone, xf, Vector3(0, 0.25, 0), Vector3(w + 0.3, 0.5, w + 0.3))
	box(_stone, xf, Vector3(0, PEDESTAL_H * 0.5, 0), Vector3(w, PEDESTAL_H, w))
	box(_stone, xf, Vector3(0, PEDESTAL_H - 0.15, 0), Vector3(w + 0.24, 0.3, w + 0.24))
	for k in 4:
		var out := Vector2.from_angle(k * PI / 2.0)
		_skull_at(Transform3D(Basis(Vector3.UP, _yaw(out)), _v3(q)), Vector3(0, PEDESTAL_H * 0.55, w * 0.5 + 0.02), 1.5)
	_collide_box(q, 0.0, Vector3(w + 0.3, 2.0, w + 0.3))
	_model(COLUMN, q, COLUMN_H, Vector2(0, 1), true, PEDESTAL_H)


func _statue(q: Vector2, face: Vector2, h: float) -> void:
	var n := _model(STATUE, q, h, face)
	if n:
		Placement.add_box_collision(n, 0.6)
		spots.append(["statue", _v3(q + face * 3.0), _yaw(face)])


func _urn(q: Vector2) -> void:
	var n := _model(URN, q, _rng.randf_range(1.0, 1.25), Vector2.from_angle(_rng.randf() * TAU))
	if n:
		Placement.add_box_collision(n, 0.7)


func _treasure(q: Vector2, w: float) -> void:
	var n := _model(TREASURE, q, w, Vector2.from_angle(_rng.randf() * TAU), false)
	if n:
		Placement.add_box_collision(n, 0.6)
	var light := OmniLight3D.new()                     # (the gold catching the light)
	light.light_color = Color(1.0, 0.82, 0.45)
	light.light_energy = 0.5
	light.omni_range = 3.5
	light.position = _v3(q, 1.4)
	add_child(light)


## A sarcophagus lengthwise along `along` (its long side: the model's x), sometimes heaped with
## skulls (the bones model).
func _sarcophagus(q: Vector2, along: Vector2, bones: bool) -> void:
	var face := along.orthogonal() * (1.0 if _rng.randf() < 0.5 else -1.0)
	var n := _model(SARCOPHAGUS_BONES if bones else SARCOPHAGUS, q, _rng.randf_range(2.1, 2.3), face, false)
	if n:
		Placement.add_box_collision(n, 0.8)


## A banner on the wall at p (n into the room), its top at `top`.
func _banner(p: Vector2, n: Vector2, h: float, top: float) -> void:
	_model(BANNER, p + n * 0.08, h, n, true, top - h)


## A standing brazier of bronze with the yellow-green fire, a light over it.
func _brazier(q: Vector2, h: float, light: bool) -> void:
	var n := _model(BRAZIER, q, h, Vector2(0, 1))
	var top := h
	if n:
		Placement.add_box_collision(n, 0.5)
	else:
		box(_stone, Transform3D(Basis(), _v3(q)), Vector3(0, 0.45, 0), Vector3(0.9, 0.9, 0.9))
		_collide_box(q, 0.0, Vector3(0.9, 0.9, 0.9))
		top = 0.9
	var kd: Dictionary = Dungeon.KINDS[dg.kind]
	var f := DungeonEntrance.flames(1.0, kd.flame)
	f.position = _v3(q, top - 0.12)
	add_child(f)
	if light:
		var l := OmniLight3D.new()
		l.light_color = kd.light
		l.light_energy = 2.0
		l.omni_range = 13.0
		l.position = _v3(q, top + 0.9)
		add_child(l)
		dg.torches.append(l)


## The royal carpet from a to b (on the floor; `lift` apart where two meet): faded purple, a
## gold border; past each end by half its width (square where two legs meet).
func _carpet(a: Vector2, b: Vector2, lift: float) -> void:
	var u := (b - a).normalized()
	var w := 2.6
	var a2 := a - u * w * 0.5
	var b2 := b + u * w * 0.5
	var xf := Transform3D(Basis(Vector3.UP, _yaw(u)), _v3((a2 + b2) * 0.5, 0.012 + lift))
	var l := a2.distance_to(b2)
	box(_props, xf, Vector3.ZERO, Vector3(w, 0.012, l), CARPET)
	for sx: float in [-1.0, 1.0]:
		box(_props, xf, Vector3(sx * (w * 0.5 - 0.16), 0.004, 0), Vector3(0.12, 0.012, l), CARPET_EDGE)


## The dais (three steps) and the Undead King's throne at c facing `face`: a tall back of
## basalt with gold spikes along its top like his crown's, skulls on its corners and arms, a
## purple cushion and back cloth, a gold rim.
func _dais_and_throne(c: Vector2, face: Vector2) -> void:
	var xf := Transform3D(Basis(Vector3.UP, _yaw(face)), _v3(c))
	var steps := [[7.4, 5.2], [5.8, 4.2], [4.2, 3.2]]
	for i in steps.size():
		var s: Array = steps[i]
		box(_stone, xf, Vector3(0, 0.07 + 0.14 * i, -0.3 * i), Vector3(s[0], 0.14, s[1]))
		box(_props, xf, Vector3(0, 0.14 * (i + 1) + 0.002, -0.3 * i + float(s[1]) * 0.5 - 0.05), Vector3(float(s[0]) - 0.02, 0.006, 0.08), GOLD)
	_collide_steps(xf, Vector4(-4.1, 4.1, -2.7, 3.0), Vector4(-1.7, 1.7, -2.1, 0.6), 0.42)
	_collide_box(c - face * 1.05, _yaw(face), Vector3(3.1, 6.5, 2.3))       # (the throne on it)
	var t := xf * Transform3D(Basis(), Vector3(0, 0.42, -0.9))
	var k := 1.45                                      # (sized for a giant: Enemy scale 1.35)
	box(_stone, t, Vector3(0, 0.5 * k, 0.1), Vector3(1.7, 1.0, 1.4) * k)                  # the seat
	box(_stone, t, Vector3(0, 2.4 * k, -0.62 * k), Vector3(1.9 * k, 3.8 * k, 0.32 * k))    # the back
	for sx: float in [-1.0, 1.0]:
		box(_stone, t, Vector3(sx * 0.95 * k, 1.25 * k, 0.05), Vector3(0.26, 0.5, 1.45) * k)       # the arms
		box(_stone, t, Vector3(sx * 0.95 * k, 4.35 * k, -0.62 * k), Vector3(0.34, 0.3, 0.38) * k)
		_skull_at(t, Vector3(sx * 0.95 * k, 1.5 * k, 0.62 * k), 1.6)
		_skull_at(t, Vector3(sx * 0.95 * k, 4.5 * k, -0.55 * k), 1.8)
	_skull_at(t, Vector3(0, 4.45 * k, -0.5 * k), 2.4)
	box(_props, t, Vector3(0, 1.04 * k, 0.12), Vector3(1.4, 0.08, 1.15) * k, CARPET)                # the cushion
	box(_props, t, Vector3(0, 2.3 * k, -0.45 * k), Vector3(1.35, 2.4, 0.03) * k, CARPET)            # the back cloth
	box(_props, t, Vector3(0, 4.28 * k, -0.44 * k), Vector3(1.95, 0.1, 0.05) * k, GOLD)
	box(_props, t, Vector3(0, 1.02 * k, 0.82 * k), Vector3(1.75, 0.08, 0.05) * k, GOLD)
	# The spikes, tallest in the middle.
	for i in 9:
		var sh := (1.5 - absf(i - 4) * 0.22) * k
		_spike(t, Vector3((i - 4) * 0.22 * k, 4.33 * k, -0.62 * k), 0.09 * k, sh, GOLD)
	_taken.append([c, 3.0])
	spots.append(["dais", _v3(c + face * 5.5), _yaw(face)])


## A four-sided spike of gold from base b (half-width w) up h.
func _spike(xf: Transform3D, b: Vector3, w: float, h: float, col: Color) -> void:
	var tip := xf * (b + Vector3(0, h, 0))
	var cs := [Vector3(-w, 0, -w), Vector3(w, 0, -w), Vector3(w, 0, w), Vector3(-w, 0, w)]
	for i in 4:
		var p0: Vector3 = xf * (b + cs[i])
		var p1: Vector3 = xf * (b + cs[(i + 1) % 4])
		var nrm := (p1 - p0).cross(tip - p0).normalized()
		_tri(_props, p0, tip, p1, -nrm, -nrm, -nrm, col)


## A cluster of candles round c (n, spread r m): wax in several heights, some melted to stubs,
## a yellow-green flame on each; a small light.
func _candles(c: Vector2, n: int, r: float) -> void:
	_glow_begin()
	for k in n:
		var a := _rng.randf() * TAU
		var p := c + Vector2(cos(a), sin(a)) * r * sqrt(_rng.randf())
		var h := _rng.randf_range(0.06, 0.32)
		var cw := _rng.randf_range(0.035, 0.055)
		var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(p.x, 0, p.y))
		box(_props, xf, Vector3(0, h * 0.5, 0), Vector3(cw, h, cw), WAX.darkened(_rng.randf() * 0.25))
		box(_props, xf, Vector3(0, 0.008, 0), Vector3(cw * 1.8, 0.016, cw * 1.8), WAX.darkened(0.1))      # the melted wax
		box(_glow, xf, Vector3(0, h + 0.03, 0), Vector3(0.016, 0.05, 0.016), FLAME)
		box(_glow, xf * Transform3D(Basis(Vector3.UP, PI / 4), Vector3.ZERO), Vector3(0, h + 0.025, 0), Vector3(0.014, 0.035, 0.014), FLAME)
	var light := OmniLight3D.new()
	light.light_color = FLAME
	light.light_energy = 0.7
	light.omni_range = 3.5
	light.position = Vector3(c.x, 0.5, c.y)
	add_child(light)


## A necromantic sigil on a wall (local p: its middle on the front, size r): a double ring,
## a five-pointed star inside, ticks round the rim, an eye in the middle; glowing.
func _sigil(xf: Transform3D, p: Vector3, r: float) -> void:
	_glow_begin()
	var n := 32
	for ring in [r, r * 0.84]:
		for k in n:
			var a := TAU * (k + 0.5) / n
			var q := p + Vector3(cos(a) * ring, sin(a) * ring, 0)
			box(_glow, xf * Transform3D(Basis(Vector3.BACK, a), q), Vector3.ZERO, Vector3(0.025, TAU * ring / n + 0.008, 0.01), SIGIL)
	for k in 12:
		var a := TAU * k / 12.0
		var q := p + Vector3(cos(a), sin(a), 0) * r * 1.1
		box(_glow, xf * Transform3D(Basis(Vector3.BACK, a), q), Vector3.ZERO, Vector3(0.07, 0.022, 0.01), SIGIL)
	var pts: Array[Vector3] = []
	for k in 5:
		var a := TAU * k / 5.0 + PI * 0.5
		pts.append(p + Vector3(cos(a), sin(a), 0) * r * 0.82)
	for k in 5:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[(k + 2) % 5]
		var d := b - a
		box(_glow, xf * Transform3D(Basis(Vector3.BACK, atan2(d.y, d.x)), (a + b) * 0.5), Vector3.ZERO, Vector3(d.length(), 0.02, 0.01), SIGIL)
	ellipsoid(_glow, xf, p + Vector3(0, 0, 0.005), Vector3(r * 0.16, r * 0.08, 0.008), SIGIL, 3, 8)
	box(_props, xf, p + Vector3(0, 0, 0.008), Vector3(r * 0.07, r * 0.12, 0.004), DARK)        # the eye's slit
	var light := OmniLight3D.new()
	light.light_color = SIGIL
	light.light_energy = 0.8
	light.omni_range = 5.0
	light.position = xf * (p + Vector3(0, 0, 0.8))
	add_child(light)


func _glow_begin() -> void:
	if not _glow_used:
		_glow.begin(Mesh.PRIMITIVE_TRIANGLES)
		_glow_used = true


func stone_material() -> Material:
	return Dungeon._material("wall", "necro")
