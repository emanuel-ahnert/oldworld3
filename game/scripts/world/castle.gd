class_name Castle
extends Node3D
## A castle built by its seed (design/world.md, section 3): always a closed wall, a gatehouse and a
## keep; the outline, the walls' height, the towers, a second ring, a moat, the keep's kind and what
## stands in the bailey (stables, chapel, barracks, smithy, well, garden) differ from one to the next.
## plan() decides all that (the terrain reads it: how high it stands, its moat), build() makes it
## (Fortress, StoneKit), in its site's space: its middle at the origin.

const OUTLINES := ["square", "long", "hex", "oct", "shield", "wedge", "round"]
const KEEPS := ["square", "round", "hall", "twin"]
const MOAT_W := 9.0                ## m
const MOAT_DEEP := 3.0             ## m, its bed under the bank
const MOAT_LOW := 0.9              ## m, its water under the bank

var plan_ := {}
var gates: Array[Dictionary] = []
var lord_at := Vector3.ZERO        ## before the keep's door
var keep_at := Vector3.ZERO        ## the keep's middle
var lord_yaw := 0.0
var yard: Array[Vector3] = []      ## places for people in the bailey, clear of its buildings
var taken: Array = []              ## [place, radius] of what stands in it
var ups: Array = []                ## the ways up to the walk (Fortress._way_up)
var things := {}                   ## "stables" .. -> {pos, yaw}
var _shut: Node3D                  ## the portcullis when it is down
var _ground_y := 0.0


## What the castle is like. `dir`: where its gate looks. `hub`: a settlement in it, so more room.
static func plan(seed: int, land: String, dir: Vector2, friendly: bool, own := {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var p := {"seed": seed, "dir": dir, "friendly": friendly, "land": land}
	p.place = ["hill", "moat", "plain", "hill", "moat"][rng.randi() % 5]
	if land in ["desert", "ancient", "north"] and p.place == "moat":
		p.place = "hill"                              # (no water to spare; it would be ice)
	p.rise = {"hill": rng.randf_range(8.0, 14.0), "plain": rng.randf_range(1.5, 4.0), "moat": 0.5}[p.place]
	p.outline = OUTLINES[rng.randi() % OUTLINES.size()]
	p.h = rng.randf_range(6.5, 10.5)
	p.round = rng.randf() < 0.55 and land not in ["ancient", "desert"]
	p.tr = rng.randf_range(2.9, 4.0)
	p.th = rng.randf_range(2.5, 6.0)
	p.spires = [0.0, 0.0, 0.5, 1.0][rng.randi() % 4] if land not in ["desert", "ancient"] else 0.0
	p.keep = KEEPS[rng.randi() % KEEPS.size()]
	p.keep_h = rng.randf_range(19.0, 27.0)
	p.keep_roof = rng.randf() < 0.5 and land not in ["desert", "ancient"]
	p.inner = not friendly and rng.randf() < 0.45
	p.mirror = rng.randf() < 0.5
	p.wall = ["field", "ashlar", "rubble"][rng.randi() % 3] if land == "grassland" else String(Fortress.STONE[land][0])
	p.trim = String(Fortress.STONE[land][1])
	p.roof = ["slate", "tile", "slate"][rng.randi() % 3] if land == "grassland" else String(Fortress.STONE[land][2])
	p.coat = rng.randi() % 4
	# (a story's own: {stone: [wall, trim, roof], tint, spires, keep, h, glow: Color, fires})
	if own.has("stone"):
		p.wall = own.stone[0]
		p.trim = own.stone[1]
		p.roof = own.stone[2]
	for what: String in ["spires", "keep", "keep_roof", "h", "th", "round", "place", "inner", "outline"]:
		if own.has(what):
			p[what] = own[what]
	if own.has("place"):
		p.rise = {"hill": 11.0, "plain": 2.5, "moat": 0.5}[p.place]
	p.own = own
	p.pts = _outline(p, rng)
	return p


static func _outline(p: Dictionary, rng: RandomNumberGenerator) -> PackedVector2Array:
	# In the frame of the gate (it looks along +y), the corners going round with the outside on the right.
	var c: Array[Vector2] = []
	match String(p.outline):
		"square":
			c = [Vector2(-45, 45), Vector2(45, 45), Vector2(45, -45), Vector2(-45, -45)]
		"long":
			var w := rng.randf_range(38.0, 42.0)
			c = [Vector2(-w, 50), Vector2(w, 50), Vector2(w + 2, 2), Vector2(w, -50), Vector2(-w, -50), Vector2(-w - 2, 2)]
		"hex", "oct":
			var n := 6 if p.outline == "hex" else 8
			for i in n:
				var a := TAU * (i - 0.5) / n
				c.append(Vector2(sin(a), cos(a)) * (56.0 if n == 6 else 53.0))
		"shield":
			c = [Vector2(-40, 46), Vector2(40, 46), Vector2(48, 4), Vector2(0, -60), Vector2(-48, 4)]
			c = [Vector2(-40, 46), Vector2(40, 46), Vector2(50, 2), Vector2(26, -46), Vector2(0, -58), Vector2(-26, -46), Vector2(-50, 2)]
		"wedge":
			c = [Vector2(-34, 47), Vector2(34, 47), Vector2(50, -10), Vector2(44, -44), Vector2(-44, -44), Vector2(-50, -10)]
		_:
			var n := rng.randi_range(9, 11)
			for i in n:
				var a := TAU * (i - 0.5) / n
				c.append(Vector2(sin(a), cos(a)) * (52.0 if i < 2 else rng.randf_range(47.0, 56.0)))
	var out := PackedVector2Array()
	var d: Vector2 = p.dir
	var yaw := atan2(d.x, d.y)
	for q in c:
		if p.mirror:
			q.x = -q.x
		out.append(Vector2(q.x * cos(yaw) + q.y * sin(yaw), -q.x * sin(yaw) + q.y * cos(yaw)))
	if p.mirror:
		out.reverse()
	return out


static func _shape(p: Dictionary) -> Dictionary:
	return {"pts": p.pts, "wall": p.wall, "trim": p.trim, "roof": p.roof, "h": p.h, "thick": 2.2, "round": p.round, "tr": p.tr, "th": p.th,
		"spires": p.spires, "steps": 2, "gate_w": 5.6, "gate_roofs": p.spires > 0.4, "banner": true}


## `terrain`: as seen from the castle's middle. `keep_off`: [[place, radius] ..] that stay free (a
## settlement's inn and plaza).
func build(terrain: Terrain, p: Dictionary, grime: float, keep_off: Array = []) -> void:
	plan_ = p
	name = "Castle"
	var land := String(p.land)
	set_meta("ground", terrain)
	_ground_y = terrain.height_at(0, 0)
	position.y = _ground_y
	var k := StoneKit.new(int(p.seed))
	var o := _shape(p)
	var g := Fortress.gate_on(p.pts, p.dir, 12.0)
	o.gates = [g]
	gates = Fortress.ring(k, o)
	ups = o.get("ups", [])
	Zone.breathe()
	var yaw := atan2((p.dir as Vector2).x, (p.dir as Vector2).y)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(p.seed), "bailey"])
	taken = keep_off.duplicate()
	for q in 7:
		taken.append([Vector3(p.dir.x, 0, p.dir.y) * (q * 9.0), 4.5])      # (the way from the gate)
	# The keep: at the back, or wherever the rest leaves room.
	var kr := 12.5
	var spot := _keep_spot(p, kr)
	var kp: Vector3 = spot[0]
	var kyaw: float = spot[1]
	if p.inner:
		_inner(k, o, p, kp, kyaw)
	_keep(k, p, kp, kyaw, rng)
	taken.append([kp, 25.0 if p.inner else kr + 2.5])
	var fwd := Vector3(sin(kyaw), 0, cos(kyaw))
	lord_at = kp + fwd * (kr + 3.5)
	keep_at = kp
	lord_yaw = kyaw
	taken.append([lord_at, 5.0])
	# The ways up to the walk stay open: before the foot of the steps, and along them.
	for u: Dictionary in ups:
		taken.append([Fortress._v3(u.foot - u.dir * 1.6), 2.0])
		for q in range(1, int(u.run), 3):
			taken.append([Fortress._v3(u.foot + u.dir * float(q)), 1.2])
	Zone.breathe()
	# Against the walls: the rest.
	var want := ["stables", "chapel", "barracks", "garden"]
	if not p.friendly:
		want = ["barracks", "stables", "smithy", "chapel", "barracks"]
	for what: String in want:
		_lot(k, p, what, rng, terrain, grime)
		Zone.breathe()
	if not p.friendly:
		_drill(k, p, rng)
	_clutter(k, p, rng)
	_paving(k, p)
	k.finish(self, TownHouse.LAND_OF[land], grime, int(p.coat))
	if p.place == "moat":
		_bridge(k, grime)
	_dress_own(p.get("own", {}))
	# Where people can stand.
	for tries in 400:
		if yard.size() >= 14:
			break
		var q := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 46.0)
		if Geometry2D.is_point_in_polygon(q, _shrunk(p.pts, 6.0)) and taken.all(func(t): return Vector2(t[0].x - q.x, t[0].z - q.y).length() > float(t[1]) + 1.0) \
				and yard.all(func(y): return Vector2(y.x - q.x, y.z - q.y).length() > 6.0):
			yard.append(Vector3(q.x, 0, q.y))


## What a story's own villain has in his castle: fires in iron bowls, their light and the keep's in his colour.
func _dress_own(own: Dictionary) -> void:
	if not own.has("glow"):
		return
	var c: Color = own.glow
	var g: Dictionary = gates[0]
	var side := Vector3((g.out as Vector3).z, 0, -(g.out as Vector3).x)
	var iron := SideQuests.mat(Color(0.1, 0.1, 0.11), 0.6, 0.6)
	var right := Vector3(cos(lord_yaw), 0, -sin(lord_yaw))
	for at: Vector3 in [(g.at as Vector3) + (g.out as Vector3) * 2.0 + side * 4.3, (g.at as Vector3) + (g.out as Vector3) * 2.0 - side * 4.3, lord_at + right * 4.6, lord_at - right * 4.6]:
		var q := Vector3(at.x, 0, at.z)
		SideQuests.part(self, SideQuests.cyl(0.09, 0.3, 1.5, 8), iron, q + Vector3(0, 0.75, 0))
		SideQuests.part(self, SideQuests.cyl(0.52, 0.26, 0.34, 14), iron, q + Vector3(0, 1.6, 0))
		var f := DungeonEntrance.flames(2.4, [c.lerp(Color(1, 1, 0.9), 0.45), Color(c.r * 0.7, c.g * 0.5, c.b * 0.5, 0.0)])
		f.position = q + Vector3(0, 1.75, 0)
		f.visibility_range_end = 160.0
		add_child(f)
		var l := OmniLight3D.new()
		l.light_color = c
		l.light_energy = 2.6
		l.omni_range = 13.0
		l.position = q + Vector3(0, 2.6, 0)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 110.0
		l.distance_fade_length = 30.0
		add_child(l)


## Whether a house of breadth `size` fits at p, inside the walls and clear of what stands there.
func room(p: Vector3, size: float) -> bool:
	return Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), _shrunk(plan_.pts, 2.4 + size * 0.5)) \
		and taken.slice(2).all(func(t): return Vector2(t[0].x - p.x, t[0].z - p.z).length() > float(t[1]) + size * 0.55)


static func _shrunk(pts: PackedVector2Array, by: float) -> PackedVector2Array:
	var r := Geometry2D.offset_polygon(pts, -by)
	return r[0] if not r.is_empty() else pts


## The keep's place: as far back from the gate as it fits, clear of what must stay free.
func _keep_spot(p: Dictionary, r: float) -> Array:
	var in_ := _shrunk(p.pts, r + 3.2)
	var best := Vector3.ZERO
	var score := -INF
	var d: Vector2 = p.dir
	for x in range(-48, 49, 3):
		for z in range(-48, 49, 3):
			var q := Vector2(x, z)
			if not Geometry2D.is_point_in_polygon(q, in_):
				continue
			var s := -q.dot(d) * (0.5 if p.inner else 1.0) - absf(q.dot(d.orthogonal())) * 0.35
			if p.inner:
				s -= q.length() * 0.9
			for t: Array in taken:
				s -= maxf(0.0, r + float(t[1]) + 1.0 - Vector2(t[0].x - q.x, t[0].z - q.y).length()) * 12.0
			if s > score:
				score = s
				best = Vector3(x, 0, z)
	# Facing the middle (along the nearest wall's line would do as well): toward the gate for a keep right behind it.
	var yaw := atan2(d.x, d.y) if absf(Vector2(best.x, best.z).dot(d.orthogonal())) < 14.0 else atan2(-best.x, -best.z)
	return [best, yaw]


## A second, higher ring round the keep, its gate facing the first's.
func _inner(k: StoneKit, o: Dictionary, p: Dictionary, c: Vector3, _yaw: float) -> void:
	var was := k.at
	k.at = Transform3D(Basis(), c)
	var n := 6
	var pts := PackedVector2Array()
	var d: Vector2 = p.dir
	var a0 := atan2(d.x, d.y)
	for i in n:
		var a := a0 + TAU * (i - 0.5) / n
		pts.append(Vector2(sin(a), cos(a)) * 25.0)
	var oo := o.duplicate()
	oo.pts = pts
	oo.h = float(o.h) + 2.5
	oo.tr = 2.4
	oo.th = 2.2
	oo.thick = 1.6
	oo.steps = 0
	oo.gate_w = 4.2
	oo.gates = [Fortress.gate_on(pts, d, 9.0)]
	Fortress.ring(k, oo)
	k.at = was


func _keep(k: StoneKit, p: Dictionary, c: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var was := k.at
	k.at = Transform3D(Basis(Vector3.UP, yaw), c)
	var wall := String(p.wall)
	var trim := String(p.trim) if String(p.trim) != "timber" else wall
	var roof := String(p.roof)
	var h := float(p.keep_h)
	var o := _shape(p)
	match String(p.keep):
		"square":
			var s := rng.randf_range(7.5, 9.0)
			k.box(wall, Vector3(0, -3, 0), Vector3(s * 2 + 1.4, 5.0, s * 2 + 1.4))
			k.box(wall, Vector3(0, 2, 0), Vector3(s * 2, h - 2, s * 2))
			k.box(trim, Vector3(0, h - 0.5, 0), Vector3(s * 2 + 0.7, 0.5, s * 2 + 0.7), 0.0, 0.95, true)
			var e := s + 0.35
			var cs := [Vector3(-e, 0, e), Vector3(e, 0, e), Vector3(e, 0, -e), Vector3(-e, 0, -e)]
			for j in 4:
				k.merlons(wall, cs[j], cs[(j + 1) % 4], h)
				if p.round:
					Fortress.tower(k, o, cs[j] * 0.97, 2.1, h + 3.0, true, p.keep_roof, 0.0)
				else:
					Fortress.tower(k, o, cs[j] * 0.95, 1.9, h + 2.6, false, p.keep_roof, 0.0)
			if p.keep_roof:
				k.at = k.at * Transform3D(Basis(), Vector3(0, h, 0))
				k.hall(wall, roof, s * 1.5, s * 1.4, 1.4, s * 0.75, 0.3)
				k.at = Transform3D(Basis(Vector3.UP, yaw), c)
			_rows(k, s, s, h, trim)
			_entry(k, s, trim)
		"round":
			var r := rng.randf_range(8.0, 9.8)
			Fortress.tower(k, o, Vector3.ZERO, r, h + 2.0, true, p.keep_roof, 0.0)
			for y: float in [6.5, 11.5, 16.5]:
				for a: float in [-0.5, 0.5, 1.6, -1.6, 2.6, -2.6]:
					if y < h - 2.5:
						k.window(Vector3(sin(a), 0, cos(a)) * r * 0.985 + Vector3.UP * y, Vector3(sin(a), 0, cos(a)), 0.8, 1.7, trim)
			# A stair turret at its side.
			Fortress.tower(k, o, Vector3(-r * 0.86, 0, -r * 0.5), 2.3, h + 5.5, true, p.keep_roof or p.spires > 0.0, 0.0)
			_entry(k, r * 0.97, trim)
		"hall":
			# A great hall with a tower at its end.
			var w := 20.0
			var d := 11.0
			var hh := 9.0
			k.box(wall, Vector3(0, -3, 0), Vector3(w + 0.8, 4.2, d + 0.8))
			k.hall(wall, roof, w, d, hh, 5.0 if p.land not in ["desert", "ancient"] else 1.2)
			for s: float in [-1.0, 1.0]:
				for i in 4:
					var x := -w * 0.5 + w * (i + 0.5) / 4.0
					if s > 0.0 and i == 1:
						continue
					k.window(Vector3(x, 3.6, s * d * 0.5), Vector3(0, 0, s), 1.1, 3.4, trim)
				for i in 5:
					# (buttresses between them)
					var x := -w * 0.5 + w * i / 4.0
					k.box(trim, Vector3(x, 0, s * (d * 0.5 + 0.35)), Vector3(0.8, hh * 0.72, 0.9), 0.0, 1.0)
			Fortress.tower(k, o, Vector3((w * 0.5 + 1.5) * (-1.0 if p.mirror else 1.0), 0, -d * 0.2), 4.6, h, bool(p.round), p.keep_roof or p.spires > 0.0, 0.0)
			_chimney(k, Vector3(-w * 0.3, 0, -d * 0.5), hh + 6.0, trim)
			_entry(k, d * 0.5, trim, -w * 0.5 + w * 1.5 / 4.0, 1.4)
		"twin":
			# Two towers and the house between them.
			var hh := h * 0.62
			k.box(wall, Vector3(0, -3, 0), Vector3(15.5, 4.2, 12.6))
			k.hall(wall, roof, 15.0, 12.0, hh, 4.6 if p.land not in ["desert", "ancient"] else 1.0)
			for s: float in [-1.0, 1.0]:
				Fortress.tower(k, o, Vector3(s * 8.2, 0, 3.2), 3.9, h + (2.0 if s > 0.0 else -1.0), bool(p.round), p.keep_roof or p.spires > 0.0, 0.0)
				for y: float in [5.2, 9.6]:
					if y < hh - 2.0:
						k.window(Vector3(s * 2.1, y, 6.0), Vector3(0, 0, 1), 1.0, 2.0, trim)
						for i in 3:
							k.window(Vector3((i - 1) * 4.0, y, -6.0), Vector3(0, 0, -1), 1.0, 2.0, trim)
			_entry(k, 6.0, trim)
	k.at = was


## Rows of windows on a keep's four sides (half breadths sx, sz).
func _rows(k: StoneKit, sx: float, sz: float, h: float, trim: String) -> void:
	for y: float in [7.0, 11.8, 16.6, 21.4]:
		if y > h - 3.0:
			break
		for a: float in [0.0, PI * 0.5, -PI * 0.5, PI]:
			var out := Vector3(sin(a), 0, cos(a))
			var side := Vector3(out.z, 0, -out.x)
			for x: float in [-0.45, 0.0, 0.45] if y > 8.0 else [-0.5, 0.5]:
				k.window(out * (sz if absf(out.z) > 0.5 else sx) + side * x * sx + Vector3.UP * y, out, 0.75, 1.7, trim)


## The keep's door up a few steps, `z` m before its middle.
func _entry(k: StoneKit, z: float, trim: String, x := 0.0, up := 1.8) -> void:
	var wall := String(plan_.wall)
	k.box(wall, Vector3(x, -1, z + 1.4), Vector3(4.2, 1.0 + up, 3.0), 0.0, 1.0)
	k.stairs(wall, Vector3(x, 0, z + 2.85 + ceili(up / 0.27) * 0.42), Vector3(0, 0, -1), 4.2, up)
	k.door(Vector3(x, up, z + 0.06), Vector3(0, 0, 1), 2.2, 3.1, trim)


func _chimney(k: StoneKit, p: Vector3, h: float, trim: String) -> void:
	k.box(trim, p, Vector3(1.5, h, 1.1))
	k.box(trim, p + Vector3.UP * h, Vector3(1.8, 0.3, 1.4), 0.0, 1.05, true)
	k.box("dark", p + Vector3.UP * (h + 0.3), Vector3(0.9, 0.05, 0.6))


const LOTS := {"stables": Vector2(15.0, 6.0), "chapel": Vector2(13.5, 7.4), "barracks": Vector2(16.0, 6.6), "smithy": Vector2(7.6, 5.6), "garden": Vector2(13.0, 8.0)}

## A building of the bailey: along the inner side of a wall where it fits.
func _lot(k: StoneKit, p: Dictionary, what: String, rng: RandomNumberGenerator, terrain: Terrain, grime: float) -> void:
	var size: Vector2 = LOTS[what]
	var pts: PackedVector2Array = p.pts
	var best := []
	var score := -INF
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var l := a.distance_to(b)
		var dir := (b - a) / l
		var out := Vector2(-dir.y, dir.x)
		if l < size.x + 7.0:
			continue
		for q in 9:
			var t := lerpf(size.x * 0.5 + 4.0, l - size.x * 0.5 - 4.0, q / 8.0)
			var c := a + dir * t - out * (2.2 + 1.9 + size.y * 0.5)
			var s := rng.randf() * 4.0
			var r := size.x * 0.5 + 0.5
			for e: float in [-0.5, 0.0, 0.5]:
				var m := c + dir * e * size.x * 0.75
				if not Geometry2D.is_point_in_polygon(m - out * size.y * 0.5, pts):
					s -= 100.0
				for u: Array in taken:
					s -= maxf(0.0, size.y * 0.62 + float(u[1]) + 0.8 - Vector2(u[0].x - m.x, u[0].z - m.y).length()) * 10.0
			if s > score:
				score = s
				best = [c, out, r, dir]
	if score < 0.0:
		return
	var at: Vector2 = best[0]
	var yaw := atan2(-(best[1] as Vector2).x, -(best[1] as Vector2).y)          # its front to the bailey
	for e: float in [-0.5, 0.0, 0.5]:
		var m: Vector2 = at + (best[3] as Vector2) * e * size.x * 0.75
		taken.append([Vector3(m.x, 0, m.y), size.y * 0.62 + 0.5])
	var pos := Vector3(at.x, 0, at.y)
	if not things.has(what):
		things[what] = {"pos": pos, "yaw": yaw}
	var was := k.at
	k.at = Transform3D(Basis(Vector3.UP, yaw), pos)
	match what:
		"smithy":
			var ws := Workshop.build_smithy(self, terrain, pos, yaw, {"grassland": "grassland"}.get(p.land, p.land), grime)
			ws.position.y -= _ground_y
		"stables":
			_stables(k, p, size)
		"garden":
			_garden(k, p, size, rng)
		"chapel":
			_chapel(k, p, size)
		"barracks":
			_barracks(k, p, size)
	k.at = was


## What stands about in a castle that is lived in: barrels, crates, hay, sacks, racks of spears and a
## cart or two, in heaps along the walls.
func _clutter(k: StoneKit, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var pts: PackedVector2Array = p.pts
	var kinds := ["barrels", "crates", "hay", "rack", "cart", "barrels", "crates", "sacks"]
	var was := k.at
	var n := 0
	for tries in 90:
		if n >= 12:
			break
		var i := rng.randi() % pts.size()
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var dir := (b - a).normalized()
		var out := Vector2(-dir.y, dir.x)
		var at := a.lerp(b, rng.randf_range(0.12, 0.88)) - out * (4.6 if rng.randf() < 0.75 else rng.randf_range(8.0, 15.0))
		if not Geometry2D.is_point_in_polygon(at, _shrunk(pts, 3.6)) or not taken.all(func(t): return Vector2(t[0].x - at.x, t[0].z - at.y).length() > float(t[1]) + 1.9):
			continue
		var pos := Vector3(at.x, 0, at.y)
		taken.append([pos, 1.7])
		k.at = Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.y) + rng.randf_range(-0.25, 0.25)), pos)
		match String(kinds[n % kinds.size()]):
			"barrels":
				for q: Vector3 in [Vector3(-0.5, 0, 0), Vector3(0.35, 0, 0.1), Vector3(-0.1, 0, 0.8), Vector3(-0.08, 0.95, 0.15)].slice(0, rng.randi_range(2, 4)):
					_barrel(k, q)
			"crates":
				for q: Array in [[Vector3(-0.5, 0, 0), 0.9], [Vector3(0.55, 0, 0.1), 0.75], [Vector3(-0.4, 0.9, 0.05), 0.65], [Vector3(0.1, 0, 0.95), 0.6]].slice(0, rng.randi_range(2, 4)):
					k.box("board", q[0], Vector3.ONE * float(q[1]), rng.randf_range(-0.3, 0.3), rng.randf_range(0.75, 1.0))
			"hay":
				for q in 5:
					k.box("straw", Vector3((q % 3) * 1.15 - 1.1 + (0.55 if q > 2 else 0.0), 0.6 if q > 2 else 0.0, 0), Vector3(1.1, 0.6, 0.75), rng.randf_range(-0.08, 0.08), rng.randf_range(0.9, 1.05))
			"sacks":
				for q in 5:
					k.tube("straw", Vector3((q % 3) * 0.55 - 0.5, 0, 0.45 * (q / 3)), 0.3, 0.2, 0.0, 0.62, 9, false, 0.75)
					k.disc("straw", Vector3((q % 3) * 0.55 - 0.5, 0.62, 0.45 * (q / 3)), 0.2, 9, 0.7)
			"rack":
				for x: float in [-1.0, 1.0]:
					k.box("timber", Vector3(x, 0, 0), Vector3(0.12, 1.5, 0.12), 0.0, 0.8)
				for y: float in [0.45, 1.35]:
					k.box("timber", Vector3(0, y, 0), Vector3(2.2, 0.09, 0.09), 0.0, 0.85, true)
				var hard := k.hard
				k.hard = false
				for q in 6:
					var x := -0.8 + 0.32 * q
					k.box("timber", Vector3(x, 0, 0.1), Vector3(0.045, 2.1, 0.045), 0.0, 1.0)
					k.spire("ashlar", Vector3(x, 2.1, 0.1), 0.06, 0.34, 4)
				k.hard = hard
			"cart":
				k.box("board", Vector3(0, 0.62, 0), Vector3(1.3, 0.1, 2.2), 0.0, 0.9, true)
				for x: float in [-0.62, 0.62]:
					k.box("board", Vector3(x, 0.72, 0), Vector3(0.07, 0.42, 2.2), 0.0, 0.8)
					for q in 10:
						var w := TAU * q / 10.0
						var w1 := TAU * (q + 1) / 10.0
						var x1 := x * 1.28
						for face: float in [-0.05, 0.05]:
							var c := Vector3(x1 + face, 0.55, 0.1)
							var v0 := c + Vector3(0, sin(w), cos(w)) * 0.55
							var v1 := c + Vector3(0, sin(w1), cos(w1)) * 0.55
							if face < 0.0:
								k.tri("timber", c, v0, v1, 0.75)
							else:
								k.tri("timber", c, v1, v0, 0.75)
					k.box("timber", Vector3(x * 0.8, 0.6, 1.8), Vector3(0.07, 0.07, 1.6), 0.0, 0.8, true)
				_barrel(k, Vector3(0, 0.72, -0.5))
				k.box("straw", Vector3(0, 0.72, 0.35), Vector3(1.0, 0.45, 0.8), 0.1, 1.0)
		n += 1
	k.at = was


## The middle of a villain's yard (a friendly castle has its plaza there): a well, a row of practice
## dummies, the soldiers' tents.
func _drill(k: StoneKit, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var was := k.at
	var inside := _shrunk(p.pts, 8.0)
	for what: String in ["well", "dummies", "tent", "tent", "dummies", "tent"]:
		var r := 4.2 if what == "dummies" else 3.2
		for tries in 40:
			var at := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(10.0, 40.0)
			if not Geometry2D.is_point_in_polygon(at, inside) or not taken.all(func(t): return Vector2(t[0].x - at.x, t[0].z - at.y).length() > float(t[1]) + r):
				continue
			var pos := Vector3(at.x, 0, at.y)
			taken.append([pos, r])
			k.at = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), pos)
			match what:
				"well":
					k.tube(p.trim, Vector3.ZERO, 1.25, 1.2, 0.0, 0.95, 14)
					k.tube(p.trim, Vector3.ZERO, 0.9, 0.9, 0.3, 0.95, 14, true, 0.5)
					k.disc("slate", Vector3(0, 0.35, 0), 0.9, 14, 0.25)
					for i in 14:
						var a := TAU * i / 14.0
						var b := TAU * (i + 1) / 14.0
						k.quad(p.trim, Vector3(sin(a), 0, cos(a)) * 1.2 + Vector3.UP * 0.95, Vector3(sin(b), 0, cos(b)) * 1.2 + Vector3.UP * 0.95,
							Vector3(sin(b), 0, cos(b)) * 0.9 + Vector3.UP * 0.95, Vector3(sin(a), 0, cos(a)) * 0.9 + Vector3.UP * 0.95)
					for x: float in [-1.05, 1.05]:
						k.box("timber", Vector3(x, 0.9, 0), Vector3(0.16, 1.7, 0.16))
					k.box("timber", Vector3(0, 2.5, 0), Vector3(2.5, 0.16, 0.16), 0.0, 0.9, true)
					k.box("timber", Vector3(0, 1.1, 0), Vector3(0.05, 1.4, 0.05), 0.0, 1.0)
				"dummies":
					for q in 4:
						var c := Vector3((q - 1.5) * 1.9, 0, 0)
						k.box("timber", c, Vector3(0.13, 1.75, 0.13), 0.0, 0.85)
						k.box("timber", c + Vector3(0, 1.28, 0), Vector3(1.15, 0.1, 0.1), rng.randf_range(-0.3, 0.3), 0.85, true)
						k.tube("straw", c, 0.2, 0.28, 0.75, 1.4, 9, false, 0.95)
						k.tube("straw", c, 0.16, 0.12, 1.5, 1.82, 9, false, 0.9)
						k.disc("straw", c + Vector3(0, 1.4, 0), 0.28, 9, 0.9)
						k.disc("straw", c + Vector3(0, 1.82, 0), 0.12, 9, 0.9)
				"tent":
					# A ridge tent, its front open a little.
					var w := 1.7
					var d := 2.2
					var h := 2.3
					for z: float in [-d, d]:
						k.box("timber", Vector3(0, 0, z), Vector3(0.1, h + 0.25, 0.1), 0.0, 0.8)
					var top := [Vector3(0, h, -d), Vector3(0, h, d)]
					k.quad("canvas", Vector3(-w, 0, -d), Vector3(-w, 0, d), top[1], top[0], 0.62)
					k.quad("canvas", Vector3(w, 0, d), Vector3(w, 0, -d), top[0], top[1], 0.58)
					k.tri("canvas", Vector3(w, 0, -d), Vector3(-w, 0, -d), top[0], 0.5)
					k.tri("canvas", Vector3(-w, 0, d), Vector3(-w * 0.35, 0, d + 0.12), top[1], 0.66)
					k.tri("canvas", Vector3(w * 0.35, 0, d + 0.12), Vector3(w, 0, d), top[1], 0.66)
					k.box("straw", Vector3(0.6, 0, -0.4), Vector3(0.8, 0.14, 1.9), 0.0, 0.8)
			break
	k.at = was


func _barrel(k: StoneKit, at: Vector3) -> void:
	k.tube("timber", Vector3(at.x, 0, at.z), 0.3, 0.37, at.y, at.y + 0.45, 12, false, 0.95)
	k.tube("timber", Vector3(at.x, 0, at.z), 0.37, 0.3, at.y + 0.45, at.y + 0.92, 12, false, 0.95)
	k.disc("board", Vector3(at.x, at.y + 0.9, at.z), 0.3, 12, 0.7)


func _stables(k: StoneKit, p: Dictionary, s: Vector2) -> void:
	var h := 2.9
	k.box(p.wall, Vector3(0, -1, -s.y * 0.5 + 0.2), Vector3(s.x, h + 1.9, 0.4))
	for x in 2:
		k.box(p.wall, Vector3((x - 0.5) * (s.x - 0.4), -1, 0), Vector3(0.4, h + 1.3, s.y))
	var z := s.y * 0.5 + 0.5
	# A lean-to roof on posts, stalls under it with straw.
	for e: float in [0.0, 1.0]:
		var y := 0.0 if e == 0.0 else -0.16
		var a := Vector3(-s.x * 0.5 - 0.4, h - 0.1 + y, z)
		var b := Vector3(s.x * 0.5 + 0.4, h - 0.1 + y, z)
		var c := Vector3(s.x * 0.5 + 0.4, h + 1.7 + y, -s.y * 0.5 - 0.2)
		var d := Vector3(-s.x * 0.5 - 0.4, h + 1.7 + y, -s.y * 0.5 - 0.2)
		if e == 0.0:
			for q in 7:
				k.quad(p.roof, a.lerp(d, q / 7.0), b.lerp(c, q / 7.0), b.lerp(c, (q + 1) / 7.0), a.lerp(d, (q + 1) / 7.0), 0.85 + 0.2 * k.rng.randf())
		else:
			k.quad("timber", b, a, d, c, 0.55)
	var n := 5
	for i in n + 1:
		var x := -s.x * 0.5 + 0.3 + (s.x - 0.6) * i / n
		k.box("timber", Vector3(x, 0, s.y * 0.5), Vector3(0.22, h, 0.22), 0.0, 0.8)
		if i > 0 and i < n:
			k.box("board", Vector3(x, 0, -0.3), Vector3(0.12, 1.5, s.y - 1.0), 0.0, 0.8)
		if i < n:
			var was := k.hard
			k.hard = false
			k.box("straw", Vector3(x + s.x * 0.5 / n, 0, -1.0), Vector3(s.x / n - 0.5, 0.12, s.y * 0.6), 0.0, 0.9)
			k.box("timber", Vector3(x + s.x * 0.5 / n, 0.5, -s.y * 0.5 + 0.8), Vector3(s.x / n - 0.6, 0.45, 0.6), 0.0, 0.75)
			k.box("timber", Vector3(x + s.x * 0.5 / n, 1.0, s.y * 0.5), Vector3(s.x / n - 0.2, 0.1, 0.1), 0.0, 0.9, true)
			k.hard = was
	k.box("timber", Vector3(0, h - 0.15, s.y * 0.5), Vector3(s.x, 0.22, 0.24), 0.0, 0.75, true)
	for q in 3:
		k.box("straw", Vector3(s.x * 0.5 + 1.0, 0.0 if q < 2 else 0.6, (q % 2) * 1.0), Vector3(1.1, 0.6, 0.8), 0.1 * q, 1.0)


func _chapel(k: StoneKit, p: Dictionary, s: Vector2) -> void:
	var trim := String(p.trim) if String(p.trim) != "timber" else String(p.wall)
	k.box(p.wall, Vector3(0, -1.5, 0), Vector3(s.x + 0.4, 1.8, s.y + 0.4))
	k.hall(p.wall, p.roof, s.x, s.y, 5.0, 5.2 if p.land not in ["desert", "ancient"] else 1.4, 0.4)
	for i in 4:
		var x := -s.x * 0.5 + s.x * (i + 0.5) / 4.0
		if i != 0:
			k.window(Vector3(x, 1.7, s.y * 0.5), Vector3(0, 0, 1), 0.7, 2.5, trim)
		k.box(trim, Vector3(x + s.x * 0.125, 0, s.y * 0.5 + 0.3), Vector3(0.55, 3.6, 0.7), 0.0, 1.0)
	k.door(Vector3(-s.x * 0.375, 0.3, s.y * 0.5 + 0.04), Vector3(0, 0, 1), 1.5, 2.5, trim)
	k.window(Vector3(s.x * 0.5, 2.0, 0), Vector3(1, 0, 0), 1.3, 3.0, trim)
	# The bell's turret on the ridge.
	var y := 9.0 if p.land not in ["desert", "ancient"] else 5.6
	var bx := -s.x * 0.5 + 1.1
	k.box(p.wall, Vector3(bx, y, 0), Vector3(1.9, 1.6, 1.9))
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			k.box(trim, Vector3(bx + cx * 0.75, y + 1.6, cz * 0.75), Vector3(0.35, 1.5, 0.35))
	k.tube("bronze", Vector3(bx, 0, 0), 0.5, 0.26, y + 1.9, y + 2.7, 10)
	k.spire(p.roof, Vector3(bx, y + 3.1, 0), 1.25, 3.2, 4)


func _barracks(k: StoneKit, p: Dictionary, s: Vector2) -> void:
	var trim := String(p.trim) if String(p.trim) != "timber" else String(p.wall)
	k.box(p.wall, Vector3(0, -1.5, 0), Vector3(s.x + 0.3, 1.8, s.y + 0.3))
	k.hall(p.wall, p.roof, s.x, s.y, 3.6, 3.4 if p.land not in ["desert", "ancient"] else 0.9, 0.5)
	for i in 5:
		var x := -s.x * 0.5 + s.x * (i + 0.5) / 5.0
		if i == 2:
			k.door(Vector3(x, 0.3, s.y * 0.5 + 0.04), Vector3(0, 0, 1), 1.3, 2.2, trim)
		else:
			k.window(Vector3(x, 1.4, s.y * 0.5), Vector3(0, 0, 1), 0.85, 1.2, trim)
	_chimney(k, Vector3(s.x * 0.28, 0, -s.y * 0.2), 8.0, trim)
	# A rack of spears by the door, barrels.
	var was := k.hard
	k.hard = false
	var z := s.y * 0.5 + 0.5
	k.box("timber", Vector3(2.2, 1.0, z), Vector3(2.2, 0.08, 0.1), 0.0, 0.8, true)
	for q in 5:
		k.box("timber", Vector3(1.35 + q * 0.42, 0, z + 0.06), Vector3(0.05, 2.2, 0.05), 0.0, 0.9)
		k.spire("iron", Vector3(1.35 + q * 0.42, 2.2, z + 0.06), 0.06, 0.28, 4)
	k.hard = was
	for q in 3:
		k.tube("board", Vector3(-3.2 - q * 0.85, 0, z + 0.2), 0.36, 0.36, 0.0, 0.95, 10, false, 0.85)
		k.disc("board", Vector3(-3.2 - q * 0.85, 0.93, z + 0.2), 0.36, 10, 0.7)


func _garden(k: StoneKit, p: Dictionary, s: Vector2, rng: RandomNumberGenerator) -> void:
	var was := k.hard
	for i in 3:
		for j in 2:
			var c := Vector3((i - 1) * s.x / 3.0, 0, (j - 0.5) * s.y * 0.5)
			k.hard = true
			k.box("board", c, Vector3(s.x / 3.0 - 1.0, 0.4, s.y * 0.5 - 1.1), 0.0, 0.75)
			k.hard = false
			for q in 16:
				var g := c + Vector3(rng.randf_range(-0.5, 0.5) * (s.x / 3.0 - 1.4), 0.38, rng.randf_range(-0.5, 0.5) * (s.y * 0.5 - 1.5))
				var h := rng.randf_range(0.2, 0.55)
				k.spire("leaf", g, rng.randf_range(0.14, 0.26), h, 5, rng.randf() * TAU)
				if (i + j) % 2 == 0 and q % 2 == 0:
					k.box("flower", g + Vector3.UP * (h - 0.06), Vector3(0.11, 0.1, 0.11), rng.randf() * TAU, 0.9 + rng.randf() * 0.3)
	# A bench against the wall.
	k.hard = true
	k.box(String(p.trim) if p.trim != "timber" else p.wall, Vector3(0, 0, -s.y * 0.5 - 0.1), Vector3(2.4, 0.5, 0.55), 0.0, 1.05)
	k.hard = was


## The bailey's cobbles, out through the gate.
func _paving(k: StoneKit, p: Dictionary) -> void:
	var was := k.hard
	k.hard = false
	var poly := _shrunk(p.pts, 1.6)
	var s := 6.0
	for i in range(-11, 11):
		for j in range(-11, 11):
			var cell := PackedVector2Array([Vector2(i, j) * s, Vector2(i + 1, j) * s, Vector2(i + 1, j + 1) * s, Vector2(i, j + 1) * s])
			for part in Geometry2D.intersect_polygons(cell, poly):
				floor_(k, part, 0.035)
	for g: Dictionary in gates:
		var c := Vector2((g.at as Vector3).x, (g.at as Vector3).z)
		var out := Vector2((g.out as Vector3).x, (g.out as Vector3).z)
		var side := out.orthogonal() * (float(g.half) + 0.05)
		floor_(k, PackedVector2Array([c - out * 8.0 - side, c + out * 5.0 - side, c + out * 5.0 + side, c - out * 8.0 + side]), 0.045)
	# The way carts and lords go, from the gate to the keep's door: flagstones, the walls' own stone.
	var from: Vector3 = (gates[0] as Dictionary).at
	var d := Vector3((p.dir as Vector2).x, 0, (p.dir as Vector2).y)
	var turn := from + d * (lord_at - from).dot(d)
	var flags := String(p.wall) if StoneKit.MASONRY.has(p.wall) else "ashlar"
	for leg: Array in [[from, turn], [turn, lord_at]]:
		var a: Vector3 = leg[0]
		var b: Vector3 = leg[1]
		if a.distance_to(b) < 1.0:
			continue
		var along := (b - a).normalized()
		b += along * (PATH_W * 0.5 if leg[1] == turn else 0.0)
		a += along * (PATH_W * 0.5 if leg[0] == turn else 0.0)
		var right := along.cross(Vector3.UP) * PATH_W * 0.5
		var up := Vector3.UP * 0.055
		k.quad(flags, a + right + up, b + right + up, b - right + up, a - right + up, 0.78, 0)
	k.hard = was


const PATH_W := 3.2                ## m


## A level piece of floor in cobbles.
static func floor_(k: StoneKit, poly: PackedVector2Array, y: float, mat := "cobble") -> void:
	var ids := Geometry2D.triangulate_polygon(poly)
	for t in range(0, ids.size(), 3):
		var a := poly[ids[t]]
		var b := poly[ids[t + 1]]
		var c := poly[ids[t + 2]]
		if (b - a).cross(c - a) > 0.0:
			var x := b
			b = c
			c = x
		k.tri(mat, Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(c.x, y, c.y))


## Over the moat before the gate: a bridge of stone piers and planks, its last part the drawbridge on
## its chains.
func _bridge(_k: StoneKit, grime: float) -> void:
	var k := StoneKit.new(hash([int(plan_.seed), "bridge"]))
	var g: Dictionary = gates[0]
	var out: Vector3 = g.out
	k.at = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), g.at)
	var from := 1.2
	var to := Terrain.MOAT_IN + MOAT_W + 2.5
	var w := 5.0
	var trim := String(plan_.trim) if String(plan_.trim) != "timber" else String(plan_.wall)
	k.foot_dark = false
	k.quarry = String(plan_.wall)
	k.box("board", Vector3(0, -0.12, (from + to) * 0.5), Vector3(w, 0.24, to - from), 0.0, 0.85, true)
	var n := int((to - from) / 0.45)
	k.hard = false
	for i in n:
		k.box("board", Vector3(0, 0.1, from + (to - from) * (i + 0.5) / n), Vector3(w + 0.1, 0.05, 0.4), 0.0, k.rng.randf_range(0.7, 1.05))
	k.hard = true
	for s: float in [-1.0, 1.0]:
		k.box(trim, Vector3(s * (w * 0.5 + 0.2), -4.0, (from + 5.0 + to) * 0.5), Vector3(0.5, 4.9, to - from - 5.0))
		for z: float in [from + 5.2, to - 0.3]:
			k.box(trim, Vector3(s * (w * 0.5 + 0.2), -4.0, z), Vector3(0.9, 5.4, 0.9), 0.0, 1.05)
	var c: Vector3 = Vector3(0, -4.0, from + 5.5)
	k.box(trim, c, Vector3(w, 3.85, 1.6))
	k.hard = false
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * (w * 0.5 - 0.15), 0.1, from + 4.8)
		var b := Vector3(s * (w * 0.5 - 0.15), 5.0, 1.0)
		for e: float in [0.0, PI * 0.5]:
			var r := Vector3(cos(e), sin(e), 0) * 0.05
			k.quad("iron", a - r, a + r, b + r, b - r)
			k.quad("iron", a + r, a - r, b - r, b + r)
	k.finish(self, TownHouse.LAND_OF[String(plan_.land)], grime, int(plan_.coat))


## The story is over: the castle is the town's. Its gate stands open, its own guards at it.
func freed(zone: Zone) -> void:
	shut(false)
	var g: Dictionary = gates[0]
	var out: Vector3 = g.out
	var side := Vector3(out.z, 0, -out.x)
	for s: float in [-1.0, 1.0]:
		var v := Villager.new()
		v.look = Settlement.GUARD_LOOKS.get(zone.type, Settlement.GUARD_LOOKS.grassland)
		v.face = atan2(-out.x, -out.z)
		v.guard = true
		v.setup("guard", (g.at as Vector3) + out * 2.4 + side * s * 2.1, get_meta("ground"), false, int(plan_.seed) + int(s))
		add_child(v)
		v.position.y -= _ground_y
		v.ground = func(x: float, z: float) -> float: return (get_meta("ground") as Terrain).height_at(x, z) - _ground_y
	# The town's banner from the keep.
	var pole := Node3D.new()
	add_child(pole)
	pole.position = lord_at - Vector3(sin(lord_yaw), 0, cos(lord_yaw)) * 0.0 + Vector3(2.6, 0, 0)
	SideQuests.part(pole, SideQuests.cyl(0.07, 0.09, 8.0), SideQuests.mat(Color(0.3, 0.21, 0.13)), Vector3(0, 4.0, 0))
	var flag := QuadMesh.new()
	flag.size = Vector2(2.4, 1.5)
	var cloth := SideQuests.mat(Color(0.16, 0.34, 0.6), 1.0)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	SideQuests.part(pole, flag, cloth, Vector3(1.25, 7.1, 0))


## It burns, and goes on burning: flames out of the keep and along the wall.
func burn() -> void:
	var fwd := Vector3(sin(lord_yaw), 0, cos(lord_yaw))
	var right := Vector3(fwd.z, 0, -fwd.x)
	var top := 11.0 if String(plan_.keep) == "hall" else float(plan_.keep_h) + 1.0
	# [where, how big, smoke]: out of the keep's top and its front, on the corners and along the walls.
	var at := [[keep_at + Vector3.UP * top, 15.0, true], [keep_at + right * 5.0 + Vector3.UP * (top - 1.0), 10.0, false],
		[keep_at - right * 5.0 + Vector3.UP * (top - 1.0), 10.0, false],
		[lord_at - fwd * 2.5 + right * 4.5 + Vector3.UP * 5.0, 6.0, false], [lord_at - fwd * 2.5 - right * 4.5 + Vector3.UP * 7.0, 6.0, false]]
	var pts: PackedVector2Array = plan_.pts
	for i in pts.size():
		var q := pts[i]
		var m := q.lerp(pts[(i + 1) % pts.size()], 0.3)
		at.append([Vector3(q.x, float(plan_.h) + 3.0, q.y), 9.0, i % 2 == 0])
		at.append([Vector3(m.x, float(plan_.h) + 1.0, m.y), 7.0, false])
	for i in at.size():
		for smoke in ([false, true] if at[i][2] else [false]):
			var f := _blaze(float(at[i][1]), smoke)
			f.position = (at[i][0] as Vector3) + (Vector3.UP * float(at[i][1]) * 0.4 if smoke else Vector3.ZERO)
			add_child(f)
		if at[i][2]:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.45, 0.15)
			l.light_energy = 5.0
			l.omni_range = 30.0
			l.position = (at[i][0] as Vector3) + Vector3(0, 3, 0)
			add_child(l)


static var _blaze_mat: StandardMaterial3D


## A burning building's fire, or the smoke over it. Not added to the picture's light as a camp
## fire's flames: those go pale against a bright sky.
static func _blaze(size: float, smoke: bool) -> CPUParticles3D:
	var f := DungeonEntrance.flames(size, [Color(0.1, 0.09, 0.085), Color(0.2, 0.19, 0.18)] if smoke else [Color(1.0, 0.5, 0.08), Color(0.6, 0.07, 0.01)])
	if _blaze_mat == null:
		_blaze_mat = (f.mesh as QuadMesh).material.duplicate()
		_blaze_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	(f.mesh as QuadMesh).material = _blaze_mat
	f.amount = int(20 + 3 * size)
	f.emission_sphere_radius = 0.22 * size
	f.visibility_range_end = 900.0
	if smoke:
		f.lifetime = 7.0
		f.preprocess = 7.0
		f.scale_amount_curve = null
		f.scale_amount_min = 1.2
		f.scale_amount_max = 2.4
		f.color_ramp.set_color(0, Color(0.1, 0.09, 0.085, 0.5))
	else:
		f.lifetime = 1.5
		f.preprocess = 1.5
	return f


## The portcullis down (a hostile castle's, until the story opens it) or up.
func shut(down: bool) -> void:
	if down and _shut == null:
		var g: Dictionary = gates[0]
		var k := StoneKit.new(1)
		var w := float(g.half) * 2.0
		var h := float(g.high)
		for i in int(w / 0.5):
			k.hard = false
			k.box("iron", Vector3(-w * 0.5 + 0.25 + i * 0.5, 0.05, 0), Vector3(0.11, h, 0.11))
		for i in int(h / 0.75):
			k.box("iron", Vector3(0, 0.5 + i * 0.75, 0), Vector3(w, 0.1, 0.13), 0.0, 1.0, true)
		_shut = Node3D.new()
		_shut.name = "Portcullis"
		add_child(_shut)
		_shut.position = (g.at as Vector3) - (g.out as Vector3) * 0.4
		_shut.rotation.y = float(g.yaw)
		k.finish(_shut, TownHouse.LAND_OF[String(plan_.land)], 0.0)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(w, h, 0.5)
		cs.shape = b
		cs.position.y = h * 0.5
		body.add_child(cs)
		_shut.add_child(body)
	elif not down and _shut:
		var s := _shut
		_shut = null
		for b in s.find_children("*", "StaticBody3D", true, false):
			b.queue_free()
		if is_inside_tree():
			Audio.sfx("door", -1.0, 0.5)
			var tw := create_tween()
			tw.tween_property(s, "position:y", float(gates[0].high) - 0.7, 2.6).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(s.queue_free)
		else:
			s.queue_free()
