class_name SoundPixels
extends CompositorEffect
## Mends broken pixels in the finished 3D picture before the glow spreads them (shaders/sound_pixels):
## now and then a pixel at a far edge comes out of a shader as no number at all, and where the glow is
## on (DayNight: the deserts by day) each was a white ball that jumped about with the camera.
## Only on while there is a glow.

var _rd: RenderingDevice
var _shader: RID
var _pipeline: RID


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	enabled = false
	RenderingServer.call_on_render_thread(_prepare)


func _prepare() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return                       # (headless, or the compatibility renderer)
	var file: RDShaderFile = load("res://shaders/sound_pixels.glsl")
	_shader = _rd.shader_create_from_spirv(file.get_spirv())
	if _shader.is_valid():
		_pipeline = _rd.compute_pipeline_create(_shader)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd and _shader.is_valid():
		_rd.free_rid(_shader)        # (its pipeline with it)


func _render_callback(_type: int, data: RenderData) -> void:
	if _rd == null or not _pipeline.is_valid():
		return
	var buffers := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	var size := buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	for view in buffers.get_view_count():
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u.binding = 0
		u.add_id(buffers.get_color_layer(view))
		var uniforms := UniformSetCacheRD.get_cache(_shader, 0, [u])
		var list := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(list, _pipeline)
		_rd.compute_list_bind_uniform_set(list, uniforms, 0)
		_rd.compute_list_dispatch(list, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
		_rd.compute_list_end()
