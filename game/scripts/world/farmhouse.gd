class_name Farmhouse
extends Node3D
## A farm's house (tools/pipeline/farmhouse.py; one for every land with farms: KINDS), in real size:
## a doorway up a few steps with a door on its hinge, a furnished room with a floor of boards behind
## it. The farmers run in there from raiders and shut the door (Farm._raid); to the hero the whole
## house is solid, the open doorway too. The origin is the floor's top in the middle of the house,
## the front toward +Z.

const DIR := "res://assets/buildings/farmhouse/"
## As built (farmhouse.py).
const W := 9.0
const D := 6.2
const WALL := 0.34
const EAVE := 2.85
const DOOR_X := 0.4
const DOOR_W := 1.3
const STEP_W := 2.1
const STEP_TOP := 0.6
const STEP_RUN := 0.32
const STEP_RISE := 0.18
const STEPS := 7
const OPEN := 1.75                ## rad: the door standing open (into the room)

const WOOD := "res://assets/wood/"
const STONE := "res://assets/buildings/smithy_open_stonewall.png"
## Zone type -> its house's looks: each material's texture and tint (the model carries only their
## names); "ridge" as built; "light" the room's.
const KINDS := {
	"grassland": {"ridge": 5.6, "over": 0.55, "wall": ["plaster", Color(1.0, 0.95, 0.84)], "roof": ["thatch", Color(0.86, 0.78, 0.62)],
		"timber": Color(0.5, 0.36, 0.25), "paint": Color(0.36, 0.5, 0.34), "stone": Color(1, 0.97, 0.9), "flower": Color(0.85, 0.2, 0.25)},
	"north": {"ridge": 5.9, "over": 0.7, "wall": ["plaster", Color(0.8, 0.78, 0.74)], "roof": ["turf", Color(0.9, 0.93, 1.0)],
		"timber": Color(0.55, 0.4, 0.28), "paint": Color(0.55, 0.2, 0.15), "stone": Color(0.85, 0.9, 1.0), "flower": Color(1, 1, 1)},
	"mediterranean": {"ridge": 4.35, "over": 0.35, "wall": ["plaster", Color(1.12, 1.1, 1.06)], "roof": ["terracotta", Color(1, 0.94, 0.88)],
		"timber": Color(0.62, 0.48, 0.34), "paint": Color(0.25, 0.48, 0.68), "stone": Color(1.25, 1.15, 1.0), "flower": Color(0.85, 0.2, 0.55)},
	"unholy": {"ridge": 6.7, "over": 0.4, "wall": ["darkplaster", Color(0.72, 0.66, 0.68)], "roof": ["slate", Color(0.62, 0.58, 0.68)],
		"timber": Color(0.24, 0.17, 0.15), "paint": Color(0.36, 0.1, 0.1), "stone": Color(0.6, 0.58, 0.64), "flower": Color(0.5, 0.0, 0.05)},
	"undead": {"ridge": 5.5, "over": 0.4, "wall": ["darkplaster", Color(0.92, 0.95, 0.86)], "roof": ["slate", Color(0.8, 0.86, 0.78)],
		"timber": Color(0.42, 0.38, 0.33), "paint": Color(0.4, 0.4, 0.34), "stone": Color(0.78, 0.82, 0.74), "flower": Color(0.4, 0.4, 0.2)},
}

var open := false                 ## the door asked open (it swings there)
var _door: Node3D
var _swing := 0.0                 ## 0 shut .. 1 open
var _terrain: Terrain
var _light: OmniLight3D


## The house at `at` (zone-local, its middle), its front turned by `yaw`; its floor on the highest
## ground under it (the foundation and the steps reach down over a slope).
static func build(parent: Node3D, terrain: Terrain, at: Vector3, yaw: float, kind: String, grime: float) -> Farmhouse:
	var h := Farmhouse.new()
	h.name = "Farmhouse"
	h._terrain = terrain
	parent.add_child(h)
	var b := Basis(Vector3.UP, yaw)
	var g := -INF
	for x: float in [-W / 2.0, -W / 4.0, 0.0, W / 4.0, W / 2.0]:
		for z: float in [-D / 2.0, 0.0, D / 2.0, D / 2.0 + STEP_TOP]:
			var q := at + b * Vector3(x, 0, z)
			g = maxf(g, terrain.height_at(q.x, q.z))
	h.position = Vector3(at.x, g + 0.12, at.z)
	h.rotation.y = yaw
	h._make(kind if KINDS.has(kind) else "grassland", grime)
	return h


static var _mats := {}            ## kind -> {material name: Material}


static func _materials(kind: String, grime: float) -> Dictionary:
	if _mats.has(kind):
		return _mats[kind]
	var k: Dictionary = KINDS[kind]
	var weather := ShaderMaterial.new()
	weather.shader = load("res://shaders/grime.gdshader")
	weather.set_shader_parameter("strength", grime)
	var out := {}
	var make := func(key: String, tex: String, tint: Color, dirty := false) -> void:
		var m := StandardMaterial3D.new()
		if tex != "":
			m.albedo_texture = load(tex)
		m.albedo_color = tint
		m.roughness = 0.95
		m.metallic_specular = 0.3
		if dirty and grime > 0.0:
			m.next_pass = weather
		out[key] = m
	make.call("wall", DIR + String(k.wall[0]) + ".png", k.wall[1], true)
	make.call("roof", DIR + String(k.roof[0]) + ".png", k.roof[1])
	make.call("stone", STONE, k.stone, true)
	make.call("soot", STONE, Color(0.22, 0.2, 0.19))
	make.call("timber", WOOD + "oak.png", k.timber)
	make.call("log", WOOD + "pine.png", Color(0.62, 0.47, 0.34), true)
	make.call("floor", WOOD + "oak.png", Color(0.78, 0.58, 0.4))
	make.call("paint", WOOD + "hewn.png", k.paint)
	make.call("cloth", "", Color(0.5, 0.2, 0.17) if kind != "undead" else Color(0.4, 0.4, 0.34))
	make.call("leaf", "", Color(0.2, 0.36, 0.12))
	make.call("flower", "", k.flower)
	make.call("clay", "", Color(0.55, 0.32, 0.2))
	make.call("iron", "", Color(0.09, 0.09, 0.095))
	(out.iron as StandardMaterial3D).roughness = 0.6
	make.call("glass", "", Color(0.1, 0.12, 0.13))
	var glass: StandardMaterial3D = out.glass
	glass.roughness = 0.25
	glass.emission_enabled = true                   # (someone's home: a little firelight in the panes)
	glass.emission = Color(1.0, 0.55, 0.2)
	glass.emission_energy_multiplier = 0.02
	var coals := ShaderMaterial.new()
	coals.shader = load("res://shaders/coals.gdshader")
	coals.set_shader_parameter("heart", Vector3(-2.6, 0.2, -2.35))
	out["coals"] = coals
	_mats[kind] = out
	return out


func _make(kind: String, grime: float) -> void:
	var n: Node3D = load(DIR + kind + ".glb").instantiate()
	add_child(n)
	var mats := _materials(kind, grime)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			var key := m.resource_name if m else ""
			if mats.has(key):
				mi.set_surface_override_material(i, mats[key])
	_door = n.find_child("door", true, false) as Node3D
	# Solid as a whole: nobody but the farmers goes in.
	_solid(PackedVector3Array(), Vector3(0, EAVE / 2.0 - 0.8, 0), Vector3(W, EAVE + 1.6, D))
	var ridge := float(KINDS[kind].ridge) + 0.15
	var ye := D / 2.0 + float(KINDS[kind].over)
	var ze := ridge - ye * (ridge - EAVE) / (D / 2.0)
	var roof := PackedVector3Array()
	for x: float in [-W / 2.0 - 0.4, W / 2.0 + 0.4]:
		roof.append_array([Vector3(x, ridge, 0), Vector3(x, ze, ye), Vector3(x, ze, -ye)])
	_solid(roof)
	# The steps, walked up as a ramp.
	var steps := PackedVector3Array()
	var foot := STEP_TOP + STEPS * STEP_RUN
	for x: float in [DOOR_X - STEP_W / 2.0, DOOR_X + STEP_W / 2.0]:
		steps.append_array([Vector3(x, -0.05, D / 2.0), Vector3(x, -0.05, D / 2.0 + STEP_TOP),
			Vector3(x, -0.05 - STEPS * STEP_RISE, D / 2.0 + foot), Vector3(x, -1.7, D / 2.0 + foot), Vector3(x, -1.7, D / 2.0)])
	_solid(steps)
	_light = OmniLight3D.new()                      # the hearth's
	_light.light_color = Color(1.0, 0.62, 0.32)
	_light.light_energy = 0.9
	_light.omni_range = 6.0
	_light.position = Vector3(-1.4, 1.5, -0.6)
	_light.visible = false                          # (only while the door is open: it would shine through the walls)
	add_child(_light)


func _solid(pts: PackedVector3Array, at := Vector3.ZERO, size := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	if pts.is_empty():
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
	else:
		var sh := ConvexPolygonShape3D.new()
		sh.points = pts
		cs.shape = sh
	body.add_child(cs)
	body.position = at
	add_child(body)


## The ground for someone walking at x, z (zone-local): the floor inside and in the doorway, the
## steps, else the terrain (Villager.ground).
func ground(x: float, z: float) -> float:
	var t := _terrain.height_at(x, z)
	var l := transform.affine_inverse() * Vector3(x, position.y, z)
	if absf(l.x) < W / 2.0 and absf(l.z) < D / 2.0:
		return position.y
	var out := l.z - D / 2.0
	if out >= 0.0 and out < STEP_TOP + STEPS * STEP_RUN and absf(l.x - DOOR_X) < STEP_W / 2.0 + 0.2:
		return maxf(t, position.y - 0.05 - maxf(0.0, (out - STEP_TOP) / STEP_RUN) * STEP_RISE)
	return t


## A point by its place in the house's frame, zone-local.
func at(x: float, z: float) -> Vector3:
	return transform * Vector3(x, 0, z)


## The way in from the yard (zone-local): the foot of the steps, the doorway, the room.
func way_in() -> Array[Vector3]:
	return [at(DOOR_X, D / 2.0 + STEP_TOP + 1.9), at(DOOR_X, D / 2.0 + 0.3), at(DOOR_X, D / 2.0 - 1.1)]


## Whether a zone-local point is in the room, or on the way through the door.
func indoors(p: Vector3) -> bool:
	var l := transform.affine_inverse() * p
	return absf(l.x) < W / 2.0 and absf(l.z) < D / 2.0


func door_dist(p: Vector3) -> float:
	var d := at(DOOR_X, D / 2.0) - p
	return Vector2(d.x, d.z).length()


func shut() -> bool:
	return _swing <= 0.0


func _process(dt: float) -> void:
	var to := 1.0 if open else 0.0
	if _swing == to:
		return
	if _swing == 0.0 or (to == 0.0 and _swing == 1.0):
		if World.player and World.player.global_position.distance_to(global_position) < 60.0:
			Audio.sfx("door", -8.0)
	_swing = move_toward(_swing, to, dt / 0.35)
	if _door:
		_door.rotation.y = OPEN * smoothstep(0.0, 1.0, _swing)
	_light.visible = _swing > 0.0
