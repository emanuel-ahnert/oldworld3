class_name TerrainAt
extends Terrain
## A zone's ground as seen from one of its settlements: the same terrain with that settlement's
## middle at the origin. A Settlement lays itself out round its own origin (the plaza's stalls, the
## houses, the wall, its people walking about), wherever in the zone it stands. Asked for heights
## and distances only; it has no data and no nodes of its own.

var base: Terrain
var off := Vector2.ZERO


static func of(t: Terrain, at: Vector2) -> TerrainAt:
	var o := TerrainAt.new()
	o.name = "Ground"
	o.base = t
	o.off = at
	o.zone = t.zone
	o.frozen = t.frozen
	for pts in t.roads:
		var moved := PackedVector2Array()
		for p in pts:
			moved.append(p - at)
		o.roads.append(moved)
	return o


func height_at(x: float, z: float) -> float:
	return base.height_at(x + off.x, z + off.y)


func normal_at(x: float, z: float) -> Vector3:
	return base.normal_at(x + off.x, z + off.y)


func road_distance(x: float, z: float) -> float:
	return base.road_distance(x + off.x, z + off.y)


func lake_distance(x: float, z: float) -> float:
	return base.lake_distance(x + off.x, z + off.y)


func river_distance(x: float, z: float) -> float:
	return base.river_distance(x + off.x, z + off.y)


func is_water(x: float, z: float) -> bool:
	return base.is_water(x + off.x, z + off.y)


func water_level(x: float, z: float) -> float:
	return base.water_level(x + off.x, z + off.y)


func sea_distance(x: float, z: float) -> float:
	return base.sea_distance(x + off.x, z + off.y)


func in_sea(x: float, z: float) -> bool:
	return base.in_sea(x + off.x, z + off.y)


func open_ground(x: float, z: float, radius: float) -> bool:
	return base.open_ground(x + off.x, z + off.y, radius)
