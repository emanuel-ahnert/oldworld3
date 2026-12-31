class_name ZoneBorder
extends RefCounted
## What lies between two neighbouring land zones (design/world.md, section 2.2): a mountain range,
## a river too wide and too fast to just wade, or a forest too dense to walk through, and what the
## road goes through there. Everything comes from the world's seed and the border itself, so both
## zones work out the same, each building its own half up to the line between them.
##
## Along the border runs `s` (-HALF..HALF, the zones' shared coordinate: z on a border between
## east and west, x between north and south); across it `t`, m from the line (negative in the zone
## with the lower cell, `lo`). At its ends lie the corners where four zones meet: a massif, a lake,
## woods or the sea, the same for all four, so what the borders do there fits together.

enum Kind { MOUNTAIN, RIVER, FOREST }

const LAKE_LEVEL := -4.5             ## every corner lake's water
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


## The corner between the cells c, c + (1, 0), c + (0, 1) and c + (1, 1).
static func corner(c: Vector2i, seed: int) -> String:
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


## A corner lake's {radius, ph (its outline)}.
static func corner_lake(c: Vector2i, seed: int) -> Dictionary:
	var h := absi(hash([seed, c.x, c.y, "corner lake"]))
	return {"radius": 74.0 + float(h % 24), "ph": Vector2(float(h / 24 % 628), float(h / 15072 % 628)) * 0.01}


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
	ends = [corner(lo - (Vector2i(0, 1) if vertical else Vector2i(1, 0)), seed), corner(lo, seed)]
	rseed = hash([seed, lo.x, lo.y, hi.x, hi.y, "border"])
	var rng := RandomNumberGenerator.new()
	rng.seed = rseed
	# A river needs somewhere to come from and to run to: from a massif into a lake or the sea, or
	# out of a lake into the sea.
	var fall := {"mountain": 2, "lake": 1, "sea": 0, "wood": -1}
	var f0: int = fall[ends[0]]
	var f1: int = fall[ends[1]]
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
	var from_lake := ends[0 if down > 0.0 else 1] == "lake"
	var at_cross := -5.2 if from_lake else -2.0
	var drops := []                        # [m downstream of the crossing, m of fall]
	var up_len := half + cross * down      # (m of border above the crossing, and below it)
	var dn_len := half - cross * down
	if from_lake:
		drops.append([-lerpf(80.0, up_len - 190.0, rng.randf()), LAKE_LEVEL - at_cross])
	else:
		for k in 3:
			drops.append([-lerpf(75.0, up_len - 170.0, (k + rng.randf_range(0.15, 0.85)) / 3.0), rng.randf_range(1.0, 1.4)])
	for k in 2:
		drops.append([lerpf(75.0, dn_len - 215.0, (k + rng.randf_range(0.1, 0.9)) / 2.0), (at_cross - end_lev) * 0.5])
	var top := at_cross
	for d: Array in drops:
		if d[0] < 0.0:
			top += float(d[1])
		rapids.append(cross + float(d[0]) * down)
	# (it hides the seam between two different lands: there it hardly leaves the line)
	var sway := 26.0 if lands[0] == lands[1] else 9.0
	for i in n:
		var s := -half + i * Terrain.STEP
		var w := lerpf(own, c0, smoothstep(MASSIF.x, MASSIF.y, -s))
		w = lerpf(w, c1, smoothstep(MASSIF.x, MASSIF.y, s))
		mtn[i] = w
		if kind == Kind.FOREST:
			wood[i] = (44.0 + 16.0 * noise.get_noise_1d(s)) * (1.0 - smoothstep(0.25, 0.6, w))
		if kind != Kind.RIVER:
			continue
		var from := s * down + half                        # m from the corner it comes from
		var left := half - s * down                        # m to the one it runs to
		var inner := smoothstep(0.0, 170.0, half - absf(s))
		cen[i] = clampf(noise.get_noise_1d(s) * 2.2, -1.0, 1.0) * sway * inner * smoothstep(35.0, 140.0, absf(s - cross))
		var ww := 13.5 + 4.0 * fine.get_noise_1d(s) * smoothstep(20.0, 60.0, absf(s - cross))
		if not from_lake:
			ww = lerpf(2.0, ww, smoothstep(95.0, 290.0, from))
		wid[i] = ww if from_lake or from > 95.0 else 0.0
		run[i] = smoothstep(0.0, 60.0, left) * (smoothstep(0.0, 60.0, from) if from_lake else smoothstep(85.0, 130.0, from))
		var l := top
		var steep := 0.0
		for d: Array in drops:
			var u := (s - cross) * down - float(d[0])
			l -= float(d[1]) * smoothstep(-6.0, 6.0, u)
			steep = maxf(steep, exp(-pow((u - 2.0) / 9.0, 2.0)) * minf(1.0, float(d[1])) * 2.0)
		lev[i] = l
		white[i] = steep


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
