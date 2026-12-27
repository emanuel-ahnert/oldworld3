class_name AuraRing
extends MeshInstance3D
## The paladin's active aura shown on the ground round his feet (shaders/aura_ring.gdshader), a
## look for each aura; the old one fades out before the new one comes.
## It lies on the ground without cutting into it: outdoors its mesh is a few of the terrain's own
## triangles (the same corners and diagonals, LIFT higher), taken anew only when he steps into
## another square, and the ring is drawn on them round where he is. On anything built (a bridge, a
## house's floor, a rock) it lies on the plane he stands on, wading on the water's surface.

const LOOK := {"devotion": [0, Color(1.0, 0.82, 0.42)], "retribution_aura": [1, Color(1.0, 0.36, 0.14)],
	"vigor_aura": [2, Color(0.35, 1.0, 0.72)]}
const RADIUS := 1.25
const SHOW := 0.55                 ## its strength
const LIFT := 0.03
const BUILT := 0.25                ## m his feet are over the ground to count as standing on something built
const CAVE_CELL := 0.7             ## m, the squares on a dungeon's bumpy floor

var _m := ShaderMaterial.new()
var _id := ""                      ## the aura shown
var _on := 0.0
var _key := []                     ## what the mesh was made for
var _plane := false
var _wet := false                  ## part of it lies on water
var _floor := Vector3.ZERO         ## the built floor he last stood on, and its slope
var _up := Vector3.UP


static func keep(p: Player) -> void:
	if not p.has_node("AuraRing"):
		var r := AuraRing.new()
		r.name = "AuraRing"
		p.add_child(r)


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_m.shader = load("res://shaders/aura_ring.gdshader")
	_m.set_shader_parameter("radius", RADIUS)
	_m.render_priority = 1             # (after the water it may lie on)
	material_override = _m


func _process(dt: float) -> void:
	var p := get_parent() as Player
	var id := p.aura if not p.stats.dead and p.stats.has_buff(p.aura) else ""
	if id != _id and _on <= 0.0:
		_id = id
		if LOOK.has(id):
			_m.set_shader_parameter("kind", LOOK[id][0])
			_m.set_shader_parameter("tint", LOOK[id][1])
	_on = move_toward(_on, 1.0 if id == _id and LOOK.has(id) else 0.0, dt * 4.0)
	visible = _on > 0.0
	if not visible:
		return
	var at := p.global_position
	var ground := World.height_at(at.x, at.z)
	if p.is_on_floor():
		_plane = at.y - ground > BUILT
		_floor = at
		_up = p.get_floor_normal()
		if _up.y < 0.6:
			_up = Vector3.UP
	elif at.y - ground < BUILT:
		_plane = false
	# High over the ground (a jump, a fall) it pales.
	var off := maxf(0.0, at.y - (_plane_y(at.x, at.z) if _plane else ground))
	_m.set_shader_parameter("strength", SHOW * _on * clampf(1.4 - off * 0.35, 0.0, 1.0))
	_lay(at)
	_m.set_shader_parameter("centre", Vector2(at.x - global_position.x, at.z - global_position.z))


func _plane_y(x: float, z: float) -> float:
	return _floor.y - ((x - _floor.x) * _up.x + (z - _floor.z) * _up.z) / _up.y


## The ground, or the water over it: the water hides whatever lies under it.
func _surface(x: float, z: float) -> float:
	var h := World.height_at(x, z)
	var w := World.zones.water_level(x, z) if World.zones else NAN
	if not is_nan(w) and w + 0.04 > h:
		_wet = true
		return w + 0.04
	return h


func _lay(at: Vector3) -> void:
	var cell := CAVE_CELL if World.dungeon and not _plane else Terrain.STEP
	var i0 := floori((at.x - RADIUS) / cell)
	var j0 := floori((at.z - RADIUS) / cell)
	var key := [i0, j0, cell, _plane]
	if _plane:
		key.append_array([snappedf(_plane_y(0.0, 0.0), 0.005), _up.snapped(Vector3.ONE * 0.002)])
	if key == _key:
		return
	_key = key
	var n := ceili(2.0 * RADIUS / cell) + 1             # squares a side: the ring fits wherever he is in his
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var y0 := at.y
	_wet = false
	for j in n + 1:
		for i in n + 1:
			var x := (i0 + i) * cell
			var z := (j0 + j) * cell
			verts.append(Vector3(i * cell, (_plane_y(x, z) if _plane else _surface(x, z)) + LIFT - y0, j * cell))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i                    # (the terrain's own diagonal, Terrain's chunks)
			idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh = am
	global_position = Vector3(i0 * cell, y0, j0 * cell)      # (the corners near its own origin: exact far out too)
	_m.set_shader_parameter("pull", 0.2 if World.dungeon or _wet else 0.08)
