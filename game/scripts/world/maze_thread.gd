class_name MazeThread
extends Node3D
## The Labyrinth's red thread (design/dungeons.md): tied at the doorpost, it unwinds behind the
## hero along the floor wherever he goes. Walking back along it winds it up again, so it always
## runs the one way back out (a loop walked closes on itself the same way). Drawn in chunks of
## CHUNK points (only the last one is rebuilt as it grows); shown on the map too (Minimap).

const STEP := 0.45             ## m between points
const WIND := 1.0              ## m: back this near an earlier point winds the thread up to it
const SKIP := 8                ## (the last points never count as "earlier": they trail him)
const CHUNK := 48
const WIDTH := 0.03

var dg: Dungeon
var points := PackedVector3Array()     ## local to the dungeon
var _chunks: Array[MeshInstance3D] = []
var _winding := false          ## being wound up (walking back along it)
var _mat: StandardMaterial3D


func setup(p_dg: Dungeon) -> void:
	dg = p_dg
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.72, 0.05, 0.04)
	_mat.emission_enabled = true
	_mat.emission = Color(0.3, 0.02, 0.01)
	_mat.roughness = 0.9
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	points.append(Vector3(1.5, 0.9, Dungeon.DOOR_Z - 0.03))   # tied at the doorpost (on the doorway's wall)
	points.append(_on_floor(Vector2(1.2, 0.6)))
	_redraw(0)


func _on_floor(q: Vector2) -> Vector3:
	return Vector3(q.x, dg._floor_y(q, dg.sdf(q)) + 0.04, q.y)


func _physics_process(_dt: float) -> void:
	var p := World.player
	if p == null or dg == null or World.dungeon != dg or p.stats.dead:
		return
	var l := dg.to_local(p.global_position)
	var q := Vector2(l.x, l.z)
	var last := points[points.size() - 1]
	if Vector2(last.x - q.x, last.z - q.y).length() < STEP:
		return
	var n := points.size()
	if _winding:
		# Winding up: on along it while he keeps to it (the furthest back of its last points
		# within reach), until he leaves it.
		for i in range(maxi(2, n - 14), n):
			var o := points[i]
			if Vector2(o.x - q.x, o.z - q.y).length() < WIND:
				if i < n - 1:
					_cut(i)
				return
		_winding = false
	# Back near an earlier stretch: wound up to there.
	for i in range(n - SKIP - 1, 1, -1):
		var o := points[i]
		if Vector2(o.x - q.x, o.z - q.y).length() < WIND:
			_cut(i)
			_winding = true
			return
	# A little slack: off to the side by a hand's width, now and then.
	var jit := Vector2(randf_range(-0.07, 0.07), randf_range(-0.07, 0.07))
	points.append(_on_floor(q + jit))
	_redraw((points.size() - 2) / CHUNK)


## Wound up to point i (the points after it gone).
func _cut(i: int) -> void:
	points.resize(i + 1)
	var keep := ceili(float(i + 1) / CHUNK)
	while _chunks.size() > keep:
		_chunks.pop_back().queue_free()
	_redraw(maxi(0, i - 1) / CHUNK)


## Rebuilds chunk k (points k*CHUNK .. its end, joined to the next chunk's first point).
func _redraw(k: int) -> void:
	while _chunks.size() <= k:
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.mesh = ImmediateMesh.new()
		add_child(mi)
		_chunks.append(mi)
	var im: ImmediateMesh = _chunks[k].mesh
	im.clear_surfaces()
	var a := k * CHUNK
	var b := mini(points.size() - 1, a + CHUNK)
	if b <= a:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _mat)
	for i in range(a, b + 1):
		var prev := points[maxi(i - 1, 0)]
		var next := points[mini(i + 1, points.size() - 1)]
		var along := next - prev
		var side := Vector3(-along.z, 0, along.x).normalized() * WIDTH
		if side == Vector3.ZERO:
			side = Vector3(WIDTH, 0, 0)
		im.surface_set_normal(Vector3.UP)
		im.surface_add_vertex(points[i] - side)
		im.surface_set_normal(Vector3.UP)
		im.surface_add_vertex(points[i] + side)
	im.surface_end()
