shader_type spatial;
// Lays down the Spirit Wolf's depth and nothing to be seen (spirit_wolf is its next pass).
render_mode blend_mix, depth_draw_always, cull_back, unshaded, shadows_disabled;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
