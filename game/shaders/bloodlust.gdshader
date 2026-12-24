// Bloodlust's tint (SpellFx.Bloodlust), laid over the shaman's body, gear and weapons: what is
// seen of him multiplied with red. The loose clothes and the feathers are moved by their own
// shaders, a few centimetres off the mesh this is drawn on: so it is drawn a little larger, no
// depth test, and kept to where the scene is within REACH of it. The stencil lets each pixel be
// tinted once only (the skin under a shirt, the shirt, a belt: three times the red otherwise).
shader_type spatial;
render_mode blend_mul, unshaded, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, cull_disabled;
stencil_mode read, write, compare_not_equal, 77;

uniform float amount = 0.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

const float GROW = 0.02;
const float REACH = 0.1;

void vertex() {
	VERTEX += NORMAL * GROW;
}

void fragment() {
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	if (abs(seen.z / seen.w - VERTEX.z) > REACH) {
		discard;
	}
	ALBEDO = mix(vec3(1.0), vec3(1.0, 0.3, 0.24), amount * (0.92 + 0.08 * sin(TIME * 3.0)));
}
