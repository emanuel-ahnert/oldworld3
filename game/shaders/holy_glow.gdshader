// Holy Wrath's glow on the paladin himself (LightWings): golden light added over his body, gear and
// weapon, strongest along the edges, breathing slowly. Drawn as bloodlust.gdshader is: a little
// larger, no depth test but kept to what is seen within REACH of it (clothes are moved by their own
// shaders), and by the stencil once a pixel.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, cull_back;
stencil_mode read, write, compare_not_equal, 78;

uniform float amount = 0.0;
uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.16);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

const float GROW = 0.015;
const float REACH = 0.1;

void vertex() {
	VERTEX += NORMAL * GROW;
}

void fragment() {
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	if (abs(seen.z / seen.w - VERTEX.z) > REACH) {
		discard;
	}
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = gold * (0.02 + 1.1 * rim) * amount * (0.88 + 0.12 * sin(TIME * 2.6));
}
