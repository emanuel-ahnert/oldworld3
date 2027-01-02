class_name Ruins
## Abandoned houses in the wild (zone info "ruins": models, "ruin_count"): a land's derelict
## buildings, which looked deserted standing in a town (the Undead lands' bone hut and ruined
## cottage), out on their own between the trees, away from the town, the roads and everything
## else placed in the zone. Built by the settlement (Settlement.build), like the graveyards.

const SIZE := Vector2(8.0, 10.5)     ## m, footprint range
const CLEARING := 9.0                ## m round one kept free of trees (Scatter)


## Where they stand, zone-local: [{pos, yaw, model, size}].
static func spots(terrain: Terrain, info: Dictionary, seed: int, avoid: Array[Vector3]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var models: Array = info.get("ruins", [])
	if models.is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 470
	var shrines := Settlement.shrine_spots(terrain)
	for tries in 1500:
		if out.size() >= int(info.get("ruin_count", 4)):
			break
		var a := rng.randf() * TAU
		var d := rng.randf_range(Palisade.RADIUS + 60.0, Terrain.HALF - 60.0)
		var p := Vector3(sin(a) * d, 0, cos(a) * d)
		var road := terrain.road_distance(p.x, p.z)
		if terrain.town_d(p.x, p.z) < Palisade.RADIUS + 60.0 or road < 14.0 or road > 120.0 or terrain.lake_distance(p.x, p.z) < 18.0:
			continue                     # (by a road, not on it: an old house where people once lived)
		var flat := true
		for k in 9:
			var q := p + (Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0)) * 6.0 if k < 8 else Vector3.ZERO)
			if terrain.normal_at(q.x, q.z).y < 0.93:
				flat = false
				break
		if not flat:
			continue
		if avoid.any(func(o): return Vector2(o.x - p.x, o.z - p.z).length() < 55.0):
			continue
		if shrines.any(func(s): return Vector2(s.x - p.x, s.z - p.z).length() < 30.0):
			continue
		if out.any(func(o): return (o.pos as Vector3).distance_to(p) < 150.0):
			continue
		# Facing the nearest road, roughly (turned a little: no one has kept it straight).
		var to_road := Vector2.ZERO
		var best := INF
		for k in 16:
			var dir := Vector2.from_angle(TAU * k / 16.0)
			var rd := terrain.road_distance(p.x + dir.x * 10.0, p.z + dir.y * 10.0)
			if rd < best:
				best = rd
				to_road = dir
		var yaw := atan2(to_road.x, to_road.y) + rng.randf_range(-0.4, 0.4)
		out.append({"pos": p, "yaw": yaw, "model": String(models[rng.randi() % models.size()]), "size": rng.randf_range(SIZE.x, SIZE.y)})
	return out
