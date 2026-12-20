class_name Underwater
extends MeshInstance3D
## The camera under water (the hero swimming, the camera dipping under the surface): the view
## through murky blue-green water (shaders/underwater.gdshader), shown while the camera is below
## the water's level where it is (ZoneManager.water_level: the sea, lakes, rivers). A child of the
## camera; Player.camera.

const SHADER := preload("res://shaders/underwater.gdshader")
const MARGIN := 0.03                 ## m under the surface before it shows (the near plane at it)


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	mesh = q
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = 100
	material_override = m
	extra_cull_margin = 16384.0      # (moved to the screen in the shader: never culled)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func _process(_dt: float) -> void:
	var cam := get_parent() as Node3D
	var at := cam.global_position if cam else global_position
	var level: float = World.zones.water_level(at.x, at.z) if World.zones else NAN
	var under := not is_nan(level) and at.y < level - MARGIN
	visible = under
	if under:
		(material_override as ShaderMaterial).set_shader_parameter("depth", level - at.y)
