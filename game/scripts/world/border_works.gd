class_name BorderWorks
extends RefCounted
## What stands where a road crosses from one zone into the next (ZoneBorder.style): a bridge over
## the border's river, a ruined gate or a rock arch in its mountains, waystones at a pass and in a
## forest. Each zone builds its own half, from the line inwards (both come out of the border's own
## numbers and meet on it): d is m inwards from the line, x m along it from the road's middle.

const DECK_W := 2.7                  ## a bridge's half width
const WALL_REACH := 38.0             ## m a ruined gate's wall runs up the slopes each side
const TOWER_X := 6.0                 ## the gate's towers: their middle from the road's
const TOWER_R := 2.7
const GREY := Color(0.62, 0.61, 0.58)
const SAND := Color(0.95, 0.88, 0.76)
const DARK := Color(0.42, 0.42, 0.44)


static func build(terrain: Terrain) -> void:
	for side in 4:
		var bd := terrain.borders[side]
		if bd == null:
			continue
		var f := Frame.new(terrain, side)
		match bd.style:
			"timber", "stone":
				_bridge(f, bd.style == "stone")
			"gate":
				_gate(f)
			"arch":
				_arch(f)
			"pass", "wood":
				_waystones(f)


## Whether something built here stands at a zone-local point (no trees through it).
static func stands_at(terrain: Terrain, x: float, z: float) -> bool:
	if maxf(absf(x), absf(z)) < Terrain.HALF - 6.0:
		return false
	for side in 4:
		var bd := terrain.borders[side]
		if bd and bd.style == "gate":
			var st := terrain._border_st(side, x, z)
			if absf(st.y) < 5.0 and absf(st.x - bd.cross) < WALL_REACH + 3.0:
				return true
	return false


## A side's crossing with its axes: `n` inwards, `u` along the border.
class Frame:
	var t: Terrain
	var b: ZoneBorder
	var o := Vector3.ZERO
	var n := Vector3.ZERO
	var u := Vector3.ZERO
	var world := Vector3.ZERO        ## the zone's place (noise in world coordinates: both halves alike)

	func _init(terrain: Terrain, side: int) -> void:
		t = terrain
		b = terrain.borders[side]
		var c := terrain._crossing(side)
		o = Vector3(c.x, 0.0, c.y)
		n = Vector3(-Terrain.SIDES[side].x, 0.0, -Terrain.SIDES[side].y)
		u = Vector3(absf(n.z), 0.0, absf(n.x))
		if terrain.zone:
			world = terrain.zone.position

	func at(x: float, d: float, y := 0.0) -> Vector3:
		return o + u * x + n * d + Vector3(0, y, 0)

	func ground(x: float, d: float) -> float:
		var p := at(x, d)
		return t.height_at(p.x, p.z)

	func stone() -> Color:
		for l in b.lands:
			if l in Waterfront.STONE_LANDS:
				return SAND
		for l in b.lands:
			if l in ["unholy", "undead"]:
				return DARK
		return GREY


## Half a bridge over the border's river, level over the water, down to the road on the bank.
static func _bridge(f: Frame, stone: bool) -> void:
	var W := Waterfront
	var a := ZoneBorder.at(f.b.cross)
	var level := f.b.lev[a]
	var top := maxf(f.b.cross_h + 0.7, level + 2.7)
	# On to where the ground comes up to the road's height.
	var reach := f.b.wid[a] + 4.0
	while reach < 34.0 and f.ground(0.0, reach) < f.b.cross_h - 0.35:
		reach += 1.0
	reach += 3.0
	var foot := f.ground(0.0, reach) - 0.12
	var ramp := clampf((top - foot) * 5.0, 4.0, reach * 0.5)
	var deck := func(d: float) -> float:
		return lerpf(top, foot, smoothstep(reach - ramp, reach, d))
	var span := 9.0 if stone else 5.0
	var col := f.stone() if stone else W.WOOD
	var hw := DECK_W
	var under := func(d: float) -> float:
		var y: float = deck.call(d)
		if not stone:
			return y - 0.35
		var g := f.ground(0.0, d)
		if d > f.b.wid[a] + 3.0:
			return minf(y - 0.6, g - 1.0)
		var x := absf(fposmod(d + span * 0.5, span) / span - 0.5) * 2.0       # 0 mid-arch .. 1 at a pier (one arch over the line)
		return lerpf(level - 0.2, y - 0.55, pow(maxf(1.0 - x * x, 0.0), 0.5))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := ceili(reach / 0.6)
	for k in steps:
		var da := reach * k / steps
		var db := reach * (k + 1) / steps
		var ya: float = deck.call(da)
		var yb: float = deck.call(db)
		var ua: float = under.call(da)
		var ub: float = under.call(db)
		W._grain = Vector3.ZERO if stone else f.u
		W._quad(st, f.at(-hw, da, ya), f.at(-hw, db, yb), f.at(hw, db, yb), f.at(hw, da, ya), col.lightened(0.06 * (k % 3)) if not stone else col, Vector3.UP)
		W._quad(st, f.at(-hw, da, ua), f.at(-hw, db, ub), f.at(hw, db, ub), f.at(hw, da, ua), col.darkened(0.3), Vector3.DOWN)
		for sg: float in [-1.0, 1.0]:
			W._grain = Vector3.ZERO if stone else f.n
			W._quad(st, f.at(hw * sg, da, ya), f.at(hw * sg, db, yb), f.at(hw * sg, db, ub), f.at(hw * sg, da, ua), col.darkened(0.06), f.u * sg)
			var mid := f.at((hw - 0.2) * sg, (da + db) * 0.5, (ya + yb) * 0.5)
			var run := f.n * (db - da) * 0.5 + Vector3(0, (yb - ya) * 0.5, 0)
			if stone:
				W._box(st, mid + Vector3(0, 0.42, 0), run, f.u * 0.2, Vector3(0, 0.42, 0), col.darkened(0.1))
				W._box(st, mid + Vector3(0, 0.9, 0), run, f.u * 0.28, Vector3(0, 0.07, 0), col.lightened(0.05))
			else:
				W._box(st, mid + Vector3(0, 1.0, 0), run, f.u * 0.07, Vector3(0, 0.07, 0), W.WOOD_DARK)
				W._box(st, mid + Vector3(0, 0.5, 0), run, f.u * 0.05, Vector3(0, 0.05, 0), W.WOOD_DARK)
	var logs := SurfaceTool.new()
	logs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d := span * 0.5
	while d < reach - 1.0:
		var y: float = deck.call(d)
		var bottom := minf(f.ground(0.0, d), level) - 1.0
		for sg: float in [-1.0, 1.0]:
			if stone:
				# A pier with its cutwater, and a pillar over it on the parapet.
				if d < f.b.wid[a] + 3.0:
					W._box(st, f.at(hw * sg, d, (level + 1.0 + bottom) * 0.5), (f.n + f.u).normalized() * 0.75, (f.n - f.u).normalized() * 0.75, Vector3(0, (level + 1.0 - bottom) * 0.5, 0), col.darkened(0.12))
				W._box(st, f.at((hw - 0.2) * sg, d, y + 0.65), f.n * 0.34, f.u * 0.34, Vector3(0, 0.65, 0), col)
				W._box(st, f.at((hw - 0.2) * sg, d, y + 1.38), f.n * 0.42, f.u * 0.42, Vector3(0, 0.09, 0), col.lightened(0.05))
			else:
				W._log(logs, f.at((hw - 0.3) * sg, d, bottom), f.at((hw - 0.3) * sg, d, y + 1.25), 0.2, W.BARK)
				W._grain = Vector3.UP
				W._box(st, f.at((hw - 0.2) * sg, d + span * 0.5, y + 0.55), f.n * 0.08, f.u * 0.08, Vector3(0, 0.55, 0), W.WOOD_DARK)
		if stone:
			if d < f.b.wid[a] + 3.0:
				W._box(st, f.at(0.0, d, (level + bottom) * 0.5), f.n * 0.65, f.u * hw, Vector3(0, (level - bottom) * 0.5, 0), col.darkened(0.12))
		else:
			W._grain = f.u
			W._box(st, f.at(0.0, d, y - 0.5), f.n * 0.16, f.u * (hw + 0.2), Vector3(0, 0.15, 0), W.WOOD_DARK)
		d += span
	W._grain = Vector3.ZERO
	if not stone:
		W._add(f.t, logs, "bark", true, "BorderBridgePiles")
	W._add(f.t, st, "stone" if stone else "planks_uv", true, "BorderBridge")


## Half a ruined gate, laid stone by stone (Masonry): two round towers, one of them broken down
## further than the other, between them the gatehouse wall over a ring of arch stones, and from them
## a wall up the slopes on both sides, breached here and there; what fell lies at its foot.
static func _gate(f: Frame) -> void:
	var M := Masonry.new()
	M.rng.seed = f.b.rseed + 3
	M.tint = f.stone()
	var dry := f.b.lands.any(func(l): return l in ["desert", "ancient"])
	M.moss = 0.0 if dry else 0.75
	if f.b.lands.any(func(l): return l in ["unholy", "undead"]):
		M.moss_col = Color(0.25, 0.27, 0.15)
	var base := f.b.cross_h
	M.lay_courses(base - 9.0, base + 27.0)
	var rng := RandomNumberGenerator.new()          # (the ruin's shape, apart from its stones)
	rng.seed = f.b.rseed + 4
	var ruin := FastNoiseLite.new()
	ruin.seed = f.b.rseed
	ruin.frequency = 0.22
	ruin.fractal_octaves = 3
	var none := func(_a: float, _b: float) -> Array: return []
	var flush := func(_a: float, _b: float) -> float: return 0.0
	var body := SurfaceTool.new()                   # (what one bumps into)
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face_n := signf(f.n.x + f.n.z)
	var tall := 1.0 if rng.randf() < 0.5 else -1.0
	for sg: float in [-1.0, 1.0]:
		# --- the tower: half a round, its foot spread, hollow inside
		var hgt := rng.randf_range(10.5, 12.5) if sg == tall else rng.randf_range(6.8, 8.8)
		var bite := rng.randf_range(1.5, 3.0) if sg == tall else rng.randf_range(3.0, 4.5)
		var bite_at := rng.randf() * TAU
		var cx := TOWER_X * sg
		var place := func(s: float, y: float, inner: bool) -> Vector3:
			var a := PI * (1.0 - s / (PI * TOWER_R))
			var r := TOWER_R + 0.45 * (1.0 - smoothstep(-0.5, 2.6, y - base))
			if inner:
				r = TOWER_R - 0.75
			return f.at(cx + cos(a) * r, sin(a) * r, y)
		var out := func(s: float) -> Vector3:
			var a := PI * (1.0 - s / (PI * TOWER_R))
			return f.u * cos(a) + f.n * sin(a)
		var top := func(s: float) -> float:
			var a := PI * (1.0 - s / (PI * TOWER_R))
			var d := Vector2(cos(a), sin(a) * face_n)          # (round the whole tower, the same for both halves)
			var gone := bite * pow(maxf(0.0, d.dot(Vector2.from_angle(bite_at)) * 0.75 + 0.25), 1.5)
			var y := base + hgt - gone + ruin.get_noise_2d(d.x * 5.0 + sg * 40.0, d.y * 5.0) * 1.7
			if gone < 0.35 and fposmod(s, 1.62) < 0.95:
				y = maxf(y, base + hgt + 0.1) + 0.9             # (a merlon still up there)
			return y
		var low := INF
		for k in 13:
			low = minf(low, top.call(PI * TOWER_R * k / 12.0))
		var fill := low - 0.7
		var slits := [base + 3.4]
		if hgt > 9.5:
			slits.append(base + 7.3)
		var mid := PI * TOWER_R * 0.5
		var openings := func(y0: float, y1: float) -> Array:
			for sy: float in slits:
				if y0 > sy - 0.2 and y1 < sy + 1.35:
					return [[mid - 0.11, mid + 0.11]]
			return []
		var ledge := func(y0: float, y1: float) -> float:
			return 0.13 if y0 <= base + 5.9 and y1 > base + 5.9 or y0 <= base + hgt - 0.6 and y1 > base + hgt - 0.6 else 0.0
		M.wall(0.0, PI * TOWER_R, base + hgt + 2.0, Vector2(0.42, 0.95), place, out,
			func(s: float, y: float) -> bool: return y < top.call(s), openings,
			func(s: float) -> float:
				var p: Vector3 = place.call(s, base, false)
				return f.t.height_at(p.x, p.z),
			ledge, fill)
		for sy: float in slits:
			var dark := Color(0.03, 0.03, 0.035)
			var p := func(x: float, y: float) -> Vector3: return f.at(cx + x, TOWER_R - 0.62, y)
			M.face([p.call(-0.3, sy - 0.4), p.call(0.3, sy - 0.4), p.call(0.3, sy + 1.5), p.call(-0.3, sy + 1.5)], [f.n, f.n, f.n, f.n], [dark, dark, dark, dark], Vector2.ZERO)
		# (its inside: filled with rubble up to under the break)
		for k in 8:
			var a0 := PI * k / 8.0
			var a1 := PI * (k + 1) / 8.0
			var c := M.tint.darkened(0.5)
			var hub := f.at(cx, 0.0, fill + 0.35)
			M.face([hub, f.at(cx + cos(a0) * TOWER_R * 0.9, sin(a0) * TOWER_R * 0.9, fill), f.at(cx + cos(a1) * TOWER_R * 0.9, sin(a1) * TOWER_R * 0.9, fill), hub],
				[Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], [c, c, c, c], Vector2.ZERO)
			var g0 := f.at(cx + cos(a0) * (TOWER_R + 0.15), sin(a0) * (TOWER_R + 0.15))
			var g1 := f.at(cx + cos(a1) * (TOWER_R + 0.15), sin(a1) * (TOWER_R + 0.15))
			Waterfront._quad(body, g0 + Vector3(0, base - 4.0, 0), g1 + Vector3(0, base - 4.0, 0), g1 + Vector3(0, low, 0), g0 + Vector3(0, low, 0), Color.WHITE, (g0 + g1) * 0.5 - f.at(cx, 0.0))
			Waterfront._quad(body, f.at(cx, 0.0, low), g0 + Vector3(0, low, 0), g1 + Vector3(0, low, 0), f.at(cx, 0.0, low), Color.WHITE, Vector3.UP)
		Zone.breathe()
		# --- the wall up the slope
		var from := TOWER_X + TOWER_R - 0.25
		var to := WALL_REACH
		var line := PackedFloat32Array()                      # (the ground along it, on the border itself)
		for k in ceili(WALL_REACH) + 3:
			line.append(f.ground(k * sg, 0.0))
			if k > from and line[k] > base + 20.0:
				to = minf(to, k)                               # (the cliffs take over)
		var ground := func(s: float) -> float:
			var k := clampi(int(s), 0, line.size() - 2)
			return lerpf(line[k], line[k + 1], clampf(s - k, 0.0, 1.0))
		var crest := func(s: float) -> float:
			var far := (s - from) / (WALL_REACH - from)
			var up := lerpf(5.0, 2.6, far) * (0.95 + 0.45 * ruin.get_noise_1d(s * 0.55 + sg * 100.0))
			var breach := smoothstep(0.16, 0.42, ruin.get_noise_1d(s * 0.5 + sg * 300.0 + 50.0)) * smoothstep(0.5, 4.0, s - from)
			up *= 1.0 - 0.9 * breach
			up += ruin.get_noise_1d(s * 4.0 + sg * 700.0) * 0.8
			if breach < 0.05 and up > 4.2 and fposmod(s, 1.9) < 1.1:
				up += 0.85
			return ground.call(s) + maxf(up, 0.25)
		if to > from + 1.0:
			M.wall(from, to, base + 26.0, Vector2(0.45, 1.15),
				func(s: float, y: float, inner: bool) -> Vector3: return f.at(s * sg, 0.0 if inner else 0.85 + 0.2 * (1.0 - smoothstep(0.0, 1.5, y - ground.call(s))), y),
				func(_s: float) -> Vector3: return f.n,
				func(s: float, y: float) -> bool: return y < crest.call(s), none,
				func(s: float) -> float: return minf(ground.call(s), f.ground(s * sg, 1.0)), flush)
			var s := from
			while s < to:
				var e := minf(s + 1.0, to)
				var hi: float = minf(crest.call(s), crest.call(e))
				var lo: float = minf(ground.call(s), ground.call(e)) - 1.0
				Waterfront._quad(body, f.at(s * sg, 0.95, lo), f.at(e * sg, 0.95, lo), f.at(e * sg, 0.95, hi), f.at(s * sg, 0.95, hi), Color.WHITE, f.n)
				Waterfront._quad(body, f.at(s * sg, 0.0, hi), f.at(e * sg, 0.0, hi), f.at(e * sg, 0.95, hi), f.at(s * sg, 0.95, hi), Color.WHITE, Vector3.UP)
				s = e
		Zone.breathe()
	# --- the gatehouse wall over the arch
	const DEEP := 1.45
	var r0 := TOWER_X - TOWER_R                      # the arch's inner radius, the way through
	var ring := 0.72
	var spring := base + 3.1
	var end := r0 + 0.75
	var notch := rng.randf_range(-1.6, 1.6)
	var over := func(x: float) -> float:
		var y := spring + r0 + ring + 1.5 + ruin.get_noise_1d(x * 2.2 + 900.0) * 1.1
		y -= 1.5 * smoothstep(1.5, 0.2, absf(x - notch))
		return maxf(y, spring + r0 + ring * 0.8)
	var rm := r0 + ring * 0.75
	M.wall(-end, end, base + 12.0, Vector2(0.42, 0.95),
		func(s: float, y: float, inner: bool) -> Vector3: return f.at(s, 0.0 if inner else DEEP, y),
		func(_s: float) -> Vector3: return f.n,
		func(s: float, y: float) -> bool: return y < over.call(s),
		func(y0: float, _y1: float) -> Array:
			if y0 < spring:
				return [[-r0, r0]]
			var up := y0 - spring
			return [[-sqrt(rm * rm - up * up), sqrt(rm * rm - up * up)]] if up < rm else [],
		func(s: float) -> float: return f.ground(s, 0.0), flush)
	# (dark mortar behind the stones that end on the ring)
	for k in 24:
		var x0 := lerpf(-end, end, k / 24.0)
		var x1 := lerpf(-end, end, (k + 1) / 24.0)
		var arc := func(x: float) -> float: return spring + sqrt(maxf(0.0, pow(r0 + ring * 0.5, 2.0) - x * x))
		var hi: float = minf(over.call(x0), over.call(x1)) - 0.5
		var c := M.tint.darkened(0.6)
		if hi > maxf(arc.call(x0), arc.call(x1)):
			M.face([f.at(x0, DEEP - 0.1, arc.call(x0)), f.at(x1, DEEP - 0.1, arc.call(x1)), f.at(x1, DEEP - 0.1, hi), f.at(x0, DEEP - 0.1, hi)], [f.n, f.n, f.n, f.n], [c, c, c, c], Vector2.ZERO)
	# The ring: wedges, the keystone a little lower and prouder; one has slipped.
	const WEDGES := 17
	var slipped := rng.randi_range(4, WEDGES - 5)
	for k in WEDGES:
		var a1 := PI * k / WEDGES + 0.006
		var a0 := PI * (k + 1) / WEDGES - 0.006
		var key := k == WEDGES / 2
		var ri := r0 - (0.07 if key else 0.0) - (0.09 if k == slipped else 0.0)
		var ro := r0 + ring * (1.18 if key else (1.0 if k % 2 == 0 else 0.86))
		var f4 := []
		var b4 := []
		for q: Vector2 in [Vector2(a0, ri), Vector2(a1, ri), Vector2(a1, ro), Vector2(a0, ro)]:
			f4.append(f.at(cos(q.x) * q.y, DEEP, spring + sin(q.x) * q.y))
			b4.append(f.at(cos(q.x) * q.y, 0.0, spring + sin(q.x) * q.y))
		M.stone(f4, b4, f.n, [true, true, true, true, false], M.shade(), 0.16 if key else 0.08)
	for k in 10:
		var a0 := PI * k / 10.0
		var a1 := PI * (k + 1) / 10.0
		var p0 := Vector2(cos(a0), sin(a0)) * r0
		var p1 := Vector2(cos(a1), sin(a1)) * r0
		var hi := spring + r0 + ring
		Waterfront._quad(body, f.at(p0.x, 0.0, spring + p0.y), f.at(p1.x, 0.0, spring + p1.y), f.at(p1.x, DEEP, spring + p1.y), f.at(p0.x, DEEP, spring + p0.y), Color.WHITE, Vector3.DOWN)
		Waterfront._quad(body, f.at(p0.x, DEEP, spring + p0.y), f.at(p1.x, DEEP, spring + p1.y), f.at(p1.x, DEEP, hi), f.at(p0.x, DEEP, hi), Color.WHITE, f.n)
		Waterfront._quad(body, f.at(p0.x, 0.0, hi), f.at(p1.x, 0.0, hi), f.at(p1.x, DEEP, hi), f.at(p0.x, DEEP, hi), Color.WHITE, Vector3.UP)
	for sg: float in [-1.0, 1.0]:
		Waterfront._quad(body, f.at(r0 * sg, 0.0, base - 1.0), f.at(r0 * sg, DEEP, base - 1.0), f.at(r0 * sg, DEEP, spring), f.at(r0 * sg, 0.0, spring), Color.WHITE, -f.u * sg)
		Waterfront._quad(body, f.at(r0 * sg, DEEP, base - 1.0), f.at(end * sg, DEEP, base - 1.0), f.at(end * sg, DEEP, spring), f.at(r0 * sg, DEEP, spring), Color.WHITE, f.n)
	Zone.breathe()
	# --- what fell: heaps against the lower tower and the wall, single stones further out, the road free
	for k in 46:
		var heap := k < 30
		var sg := -tall if k % 5 < 3 else tall
		var x := (TOWER_X + rng.randfn(0.6, 1.5) if heap else rng.randf_range(4.2, 17.0)) * sg
		var d := TOWER_R + absf(rng.randfn(0.0, 1.0)) if heap else rng.randf_range(2.0, 8.0)
		if absf(x) < 3.5 or absf(absf(x) - TOWER_X) > TOWER_R and d < 1.2:
			continue
		var half := Vector3(rng.randf_range(0.22, 0.45), rng.randf_range(0.14, 0.24), rng.randf_range(0.18, 0.36))
		var b := Basis.from_euler(Vector3(rng.randfn(0.0, 0.28), rng.randf() * TAU, rng.randfn(0.0, 0.28)))
		var lift := 0.45 * maxf(0.0, 1.0 - (d - TOWER_R) / 1.1) * rng.randf() if heap else 0.0
		var p := f.at(x, d, f.ground(x, d) + half.y * rng.randf_range(0.2, 0.75) + lift)
		M.fallen(p, b, half, M.shade(rng.randf() * 0.7))
		if half.x > 0.3:
			Waterfront._box(body, p, b.x * half.x, b.z * half.z, b.y * half.y, Color.WHITE)
	var mi := MeshInstance3D.new()
	mi.mesh = M.mesh()
	mi.name = "BorderGate"
	mi.material_override = Masonry.material()
	f.t.add_child(mi)
	var hull := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = body.commit().create_trimesh_shape()
	(cs.shape as ConcavePolygonShape3D).backface_collision = true
	hull.add_child(cs)
	mi.add_child(hull)
	if OS.get_cmdline_user_args().has("--feature-log"):
		print("GATE %d triangles" % (M.idx.size() / 3))      # test


## Half a natural arch of rock spanning the gorge.
static func _arch(f: Frame) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = f.b.rseed
	noise.frequency = 0.16
	noise.fractal_octaves = 3
	const ALONG := 40
	const ROUND := 14
	var wide := 9.0
	var rise := 9.5
	var pts := []
	for i in ALONG + 1:
		var a := lerpf(-0.12, 1.12, float(i) / ALONG) * PI
		var c := Vector2(cos(a) * wide, f.b.cross_h + sin(a) * rise)
		var out := Vector2(cos(a) / wide, sin(a) / rise).normalized()
		var thick := 1.9 + 2.0 * absf(cos(a))                       # (stouter towards its feet)
		var row := []
		for k in ROUND + 1:
			var b := lerpf(-PI * 0.5, PI * 0.5, float(k) / ROUND)      # (the half turned to this zone)
			var p := f.at(c.x, 0.0, c.y)
			var dir := (f.u * out.x + Vector3(0, out.y, 0)) * sin(b) + f.n * cos(b)
			var w := p + dir * thick + f.world
			# (its feel for depth mirrored on the line, where both halves meet)
			row.append(p + dir * thick * (1.0 + 0.55 * noise.get_noise_3d(w.x, w.y * 1.4, w.z)))
		pts.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ALONG + 1:
		for k in ROUND + 1:
			st.add_vertex(pts[i][k])
	for i in ALONG:
		for k in ROUND:
			var v := i * (ROUND + 1) + k
			for q: int in [v, v + 1, v + ROUND + 1, v + 1, v + ROUND + 2, v + ROUND + 1]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.name = "BorderArch"
	mi.material_override = _rock(f, 0.14)
	f.t.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	body.add_child(cs)
	mi.add_child(body)


## The land's own rock, `tiles` a metre.
static func _rock(f: Frame, tiles: float) -> StandardMaterial3D:
	var info: Dictionary = f.t.zone.info if f.t.zone else {}
	var m := StandardMaterial3D.new()
	var g: Dictionary = info.get("ground", {})
	m.albedo_texture = load(g.get("rock", "res://assets/terrain/cliff.png"))
	m.albedo_color = info.get("rock_tint", Color.WHITE)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * tiles
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## A pair of old standing stones by the road, one on each side, a few metres in from the line.
static func _waystones(f: Frame) -> void:
	var W := Waterfront
	var rng := RandomNumberGenerator.new()
	rng.seed = f.b.rseed + (5 if f.n.x + f.n.z > 0.0 else 6)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := f.stone()
	for sg: float in [-1.0, 1.0]:
		var p := f.at(3.7 * sg, 7.0)
		var g := f.t.height_at(p.x, p.z) - 0.4
		var tall := rng.randf_range(2.5, 3.3)
		var tip := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
		var turn := Basis(Vector3.UP, rng.randf_range(-0.3, 0.3))
		var last := []
		const LAYERS := 5
		for k in LAYERS + 1:
			var y := float(k) / LAYERS
			var wx := lerpf(0.62, 0.36, y) * rng.randf_range(0.9, 1.1)
			var wz := lerpf(0.42, 0.24, y) * rng.randf_range(0.9, 1.1)
			var c := Vector3(p.x, g + y * tall, p.z) + tip * y
			var ring := []
			for q: Vector2 in [Vector2(-1, -0.6), Vector2(-0.6, -1), Vector2(0.6, -1), Vector2(1, -0.6), Vector2(1, 0.6), Vector2(0.6, 1), Vector2(-0.6, 1), Vector2(-1, 0.6)]:
				ring.append(c + turn * (f.u * q.x * wx + f.n * q.y * wz))
			if k > 0:
				for q in 8:
					var a: Vector3 = last[q]
					W._quad(st, a, last[(q + 1) % 8], ring[(q + 1) % 8], ring[q], col.darkened(0.1 * (1.0 - y)), a - Vector3(p.x, a.y, p.z))
			last = ring
		for q in range(1, 7):
			W._quad(st, last[0], last[q], last[q + 1], last[0], col, Vector3.UP)
	W._add(f.t, st, "stone", true, "Waystones").material_override = _rock(f, 0.4)
