class_name ZoneBorder
extends RefCounted
## What lies between two neighbouring land zones (design/world.md, section 2.2): a mountain range,
## a river too wide and too fast to just wade, or a forest too dense to walk through, and what the
## road goes through there. Everything comes from the world's seed and the border itself, so both
## zones work out the same, each building its own half up to the line between them.
##
## Along the border runs `s` (-HALF..HALF, the zones' shared coordinate: z on a border between
## east and west, x between north and south); across it `t`, m from the line (negative in the zone
## with the lower cell, `lo`). At its ends lie the corners where four zones meet: a massif behind a
## cliff nobody climbs (four lands on one screen look like a patchwork), or the sea.

enum Kind { MOUNTAIN, RIVER, FOREST }

const LAKE_LEVEL := -4.5             ## every border lake's water
const LAKE_AT := 444.0               ## |s| of a lake's middle: before the massif, between two lands only
const RING := 150.0                  ## m round a corner, about: the massif's cliff
const CLIFF := 28.0                  ## m it rises
const FALL := Vector2(27.0, 34.0)    ## m a river falls from it into its pool
const LAKE_DEPTH := 3.2
const RIVER_DEPTH := 3.0
const BANK := 0.35                   ## the banks' rise per m, over BANK_W m
const BANK_W := 9.0
const RAGGED := 3.2                  ## m the banks wander in and out, about
const VALLEY := 125.0                ## m from the bank where the river's valley ends
const MASSIF := Vector2(345.0, 560.0)       ## |s| where a corner's own kind begins .. has taken over
const PASS_HEIGHT := Vector2(13.0, 18.0)
const FLOW := 4.6                    ## m/s mid-stream (the hero swims ~2)
const DESERTS := ["desert", "ancient"]

var kind := Kind.MOUNTAIN
var style := ""                      ## the road's way through: gorge, pass, gate, arch / timber, stone / wood
var lo := Vector2i.ZERO
var hi := Vector2i.ZERO
var lands: Array[String] = ["", ""]  ## the lands of lo and hi
var vertical := true                 ## the line runs north-south (lo west of hi)
var cross := 0.0                     ## the road's place on it (s)
var cross_h := 1.0                   ## the ground there
var ends: Array[String] = ["", ""]   ## the corners at s = -HALF and HALF
var down := 1.0                      ## a river's way: 1 towards +s, -1 towards -s
var rapids: Array[float] = []        ## s of each
var falls := false                   ## the river comes down a waterfall from the massif (at falls_s)
var falls_s := 0.0
var lip := 0.0                       ## the level it falls from
var lake_end := 0.0                  ## the end (s: -1, 1) where the river has a lake; 0: none
var rseed := 0
# Every STEP m along it (Terrain.N of them):
var mtn := PackedFloat32Array()      ## how much mountain range (0..~1.15)
var wood := PackedFloat32Array()     ## how deep the dense forest reaches (m from the line; 0: none)
var cen := PackedFloat32Array()      ## the river's middle (t)
var wid := PackedFloat32Array()      ## its half width; 0 where there is none
var lev := PackedFloat32Array()      ## its water's level
var run := PackedFloat32Array()      ## 0..1: how much of its valley there is
var white := PackedFloat32Array()    ## 0..2: rapids

static var force := ""               ## test (--border river|forest|gorge|pass|gate|arch): every border that can be


## The corner between the cells c, c + (1, 0), c + (0, 1) and c + (1, 1): a massif or the sea.
static func corner(c: Vector2i, seed: int) -> String:
	return "sea" if source(c, seed) == "sea" else "mountain"


## What a river would find there: a mountain to spring from, a lake (before the massif, on its own
## border), nothing ("wood") or the sea.
static func source(c: Vector2i, seed: int) -> String:
	var dry := 0
	for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		if ZoneTypes.is_ocean(c + d, seed):
			return "sea"
		if ZoneTypes.land_type_at(c + d, seed) in DESERTS:
			dry += 1
	var r := float(absi(hash([seed, c.x, c.y, "corner"])) % 1000) / 1000.0
	if r < 0.48:
		return "mountain"
	return "lake" if r < 0.84 or dry > 0 else "wood"


## The river's lake: {radius, ph (its outline)}; its middle lies on the line at s = lake_end * LAKE_AT.
func lake() -> Dictionary:
	var h := absi(hash([rseed, "lake"]))
	return {"radius": 50.0 + float(h % 10), "ph": Vector2(float(h / 24 % 628), float(h / 15072 % 628)) * 0.01}


static func lake_shape(l: Dictionary, v: Vector2) -> float:
	var a := v.angle()
	return 1.0 + 0.13 * sin(3.0 * a + l.ph.x) + 0.07 * sin(5.0 * a + l.ph.y)


static func between(a: Vector2i, b: Vector2i, seed: int) -> ZoneBorder:
	var z := ZoneBorder.new()
	z.lo = a if (a.x < b.x or (a.x == b.x and a.y < b.y)) else b
	z.hi = b if z.lo == a else a
	z._plan(seed)
	return z


func _plan(seed: int) -> void:
	var half := Terrain.HALF
	vertical = lo.x != hi.x
	lands = [ZoneTypes.land_type_at(lo, seed), ZoneTypes.land_type_at(hi, seed)]
	cross = float(absi(hash([seed, lo.x, lo.y, hi.x, hi.y])) % int(half)) - half / 2.0
	var c0 := lo - (Vector2i(0, 1) if vertical else Vector2i(1, 0))
	ends = [corner(c0, seed), corner(lo, seed)]
	var from_to := [source(c0, seed), source(lo, seed)]
	rseed = hash([seed, lo.x, lo.y, hi.x, hi.y, "border"])
	var rng := RandomNumberGenerator.new()
	rng.seed = rseed
	# A river needs somewhere to come from and to run to: from a massif into a lake or the sea, or
	# out of a lake into the sea.
	var fall := {"mountain": 2, "lake": 1, "sea": 0, "wood": -1}
	var f0: int = fall[from_to[0]]
	var f1: int = fall[from_to[1]]
	var can_river := f0 >= 0 and f1 >= 0 and f0 != f1
	var can_wood := not (lands[0] in DESERTS or lands[1] in DESERTS)
	var r := rng.randf()
	var r2 := rng.randf()
	kind = Kind.MOUNTAIN
	if can_river and r < 0.8:
		kind = Kind.RIVER
	elif can_wood and r2 < (0.55 if lands[0] == lands[1] else 0.35):
		kind = Kind.FOREST
	style = ["gorge", "pass", "gate", "arch"][rng.randi() % 4]
	if force != "":
		if force == "river" and can_river:
			kind = Kind.RIVER
		elif force == "forest" and can_wood:
			kind = Kind.FOREST
		elif force in ["gorge", "pass", "gate", "arch"]:
			kind = Kind.MOUNTAIN
			style = force
	if kind == Kind.RIVER:
		var stone := lands[0] in Waterfront.STONE_LANDS or lands[1] in Waterfront.STONE_LANDS or rng.randf() < 0.4
		style = "stone" if stone else "timber"
		down = 1.0 if f0 > f1 else -1.0
		falls = maxi(f0, f1) == 2
		if f0 == 1:
			lake_end = -1.0
		elif f1 == 1:
			lake_end = 1.0
	elif kind == Kind.FOREST:
		style = "wood"
	elif style == "pass":
		cross_h = rng.randf_range(PASS_HEIGHT.x, PASS_HEIGHT.y)
	_lay_out(rng)


func _lay_out(rng: RandomNumberGenerator) -> void:
	var half := Terrain.HALF
	var n := Terrain.N
	var noise := FastNoiseLite.new()
	noise.seed = rseed
	noise.frequency = 1.0 / 230.0
	noise.fractal_octaves = 2
	var fine := FastNoiseLite.new()
	fine.seed = rseed + 1
	fine.frequency = 1.0 / 60.0
	mtn.resize(n)
	wood.resize(n)
	cen.resize(n)
	wid.resize(n)
	lev.resize(n)
	run.resize(n)
	white.resize(n)
	var own := rng.randf_range(0.75, 1.15) if kind == Kind.MOUNTAIN else 0.0
	var c0 := 1.0 if ends[0] == "mountain" else 0.0
	var c1 := 1.0 if ends[1] == "mountain" else 0.0
	# The river's fall: rapids of a metre and more with calmer reaches between them. Under the
	# bridge always at one level (its deck lies at the road's height).
	var end_lev := Terrain.SEA_LEVEL if ends[1 if down > 0.0 else 0] == "sea" else LAKE_LEVEL
	var from_lake := lake_end == -down
	# u = s * down + start: m down from its lake's middle or its waterfall's foot; `mouth`: s * down there
	var start := LAKE_AT if from_lake else half - RING
	var mouth := LAKE_AT if lake_end == down else half
	falls_s = -down * start
	var at_cross := -5.2 if from_lake else -2.0
	var drops := []                        # [m downstream of the crossing, m of fall]
	var up_len := start + cross * down     # (m of river above the crossing, and below it)
	var dn_len := mouth - cross * down
	if from_lake:
		drops.append([-lerpf(40.0, maxf(40.0, up_len - 90.0), rng.randf()), LAKE_LEVEL - at_cross])
	else:
		for k in 3:
			drops.append([-lerpf(75.0, up_len - 62.0, (k + rng.randf_range(0.15, 0.85)) / 3.0), rng.randf_range(1.0, 1.4)])
	for k in 2:
		drops.append([lerpf(40.0, maxf(40.0, dn_len - (90.0 if lake_end == down else 215.0)), (k + rng.randf_range(0.1, 0.9)) / 2.0), (at_cross - end_lev) * 0.5])
	var top := at_cross
	for d: Array in drops:
		if d[0] < 0.0:
			top += float(d[1])
		rapids.append(cross + float(d[0]) * down)
	# (it hides the seam between two different lands: there it hardly leaves the line)
	var sway := 26.0 if lands[0] == lands[1] else 9.0
	for i in n:
		var s := -half + i * Terrain.STEP
		# (by a lake it begins further on)
		var m0 := Vector2(440.0, 600.0) if lake_end < 0.0 else MASSIF
		var m1 := Vector2(440.0, 600.0) if lake_end > 0.0 else MASSIF
		var w := lerpf(own, c0, smoothstep(m0.x, m0.y, -s))
		w = lerpf(w, c1, smoothstep(m1.x, m1.y, s))
		mtn[i] = w
		if kind == Kind.FOREST:
			wood[i] = (44.0 + 16.0 * noise.get_noise_1d(s)) * (1.0 - smoothstep(0.25, 0.6, w))
		if kind != Kind.RIVER:
			continue
		var u := s * down + start                          # m from where it begins
		var left := mouth - s * down                       # m to where it ends
		var inner := smoothstep(20.0, 170.0, u) * smoothstep(0.0, 170.0, left)
		cen[i] = clampf(noise.get_noise_1d(s) * 2.2, -1.0, 1.0) * sway * inner * smoothstep(35.0, 140.0, absf(s - cross))
		var ww := 13.5 + 4.0 * fine.get_noise_1d(s) * smoothstep(20.0, 60.0, absf(s - cross))
		var foam := 0.0
		if falls:
			# (the falls' pool, a narrower run out of it, then its full width)
			ww = lerpf(lerpf(9.0, 16.0, smoothstep(0.0, 14.0, u)), lerpf(8.0, ww, smoothstep(60.0, 190.0, u)), smoothstep(24.0, 56.0, u))
			foam = 1.75 * exp(-maxf(u - 3.0, 0.0) / 11.0)
		var there := left >= 0.0 and u >= (-3.0 if falls else 0.0)
		wid[i] = ww if there else 0.0
		run[i] = (1.0 if falls else smoothstep(0.0, 60.0, u)) * smoothstep(0.0, 60.0, left) if there else 0.0
		var l := top
		var steep := 0.0
		for d: Array in drops:
			var past := (s - cross) * down - float(d[0])
			l -= float(d[1]) * smoothstep(-6.0, 6.0, past)
			steep = maxf(steep, exp(-pow((past - 2.0) / 9.0, 2.0)) * minf(1.0, float(d[1])) * 2.0)
		lev[i] = l
		white[i] = maxf(steep, foam)
	lip = top + lerpf(FALL.x, FALL.y, rng.randf())


## The sample along it nearest `s`.
static func at(s: float) -> int:
	return clampi(roundi((s + Terrain.HALF) / Terrain.STEP), 0, Terrain.N - 1)


## The zone's half: which way (t's sign) the cell lies from the line.
func side_of(cell: Vector2i) -> float:
	return -1.0 if cell == lo else 1.0


## m from the river's bank at (s, t): negative in the water; INF where it doesn't run.
func bank(s: float, t: float) -> float:
	if kind != Kind.RIVER:
		return INF
	var i := at(s)
	return absf(t - cen[i]) - wid[i] if wid[i] > 0.0 else INF


## The banks' coves and spits: m to add to the distance from the bank at a world point (both zones
## alike), none by the bridge.
var _ragged: FastNoiseLite
func ragged(wx: float, wz: float, s: float) -> float:
	if _ragged == null:
		_ragged = FastNoiseLite.new()
		_ragged.seed = rseed + 2
		_ragged.frequency = 1.0 / 22.0
		_ragged.fractal_octaves = 2
	return _ragged.get_noise_2d(wx, wz) * RAGGED * 1.6 * smoothstep(14.0, 40.0, absf(s - cross))


## The river's drag on a swimmer at (s, t) who swims `speed` m/s, as (along s, along t): fast
## downstream, and out of its middle back to the nearer bank, so crossing it takes some fighting
## and he lands far down; past the middle it helps him over.
func current(s: float, t: float, speed: float) -> Vector2:
	var i := at(s)
	if kind != Kind.RIVER or wid[i] <= 0.0:
		return Vector2.ZERO
	var x := (t - cen[i]) / wid[i]
	if absf(x) >= 1.0:
		return Vector2.ZERO
	var mid := (1.0 - x * x) * smoothstep(3.0, 9.0, wid[i]) * run[i]
	return Vector2(down * (FLOW + white[i]) * mid, signf(x) * speed * 0.5 * mid * smoothstep(0.02, 0.2, absf(x)))
