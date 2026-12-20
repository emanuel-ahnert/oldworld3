// The camera under water (Underwater): the view through murky water, drawn over everything on a
// quad covering the screen. Each pixel fades toward the water's colour with its distance from the
// camera (from the depth buffer), what is near tinted and dimmed, the image wavering a little.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 water_color : source_color = vec3(0.04, 0.22, 0.26);
uniform vec3 tint : source_color = vec3(0.45, 0.78, 0.8);
uniform float density = 0.12;        // per m: at 1/density m two thirds the water's colour
uniform float depth = 0.0;           // m the camera is under the surface (darker deeper)

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);          // (the quad is 2×2: the whole screen)
}

void fragment() {
	vec2 uv = SCREEN_UV + vec2(sin(SCREEN_UV.y * 40.0 + TIME * 2.1), cos(SCREEN_UV.x * 33.0 + TIME * 1.7)) * 0.0018;
	float d = texture(depth_tex, uv).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, d, 1.0);
	float dist = length(view.xyz / view.w);
	vec3 scene = texture(screen_tex, uv).rgb * tint;
	float f = 1.0 - exp(-dist * density);
	vec3 deep = water_color * mix(1.0, 0.45, clamp(depth / 12.0, 0.0, 1.0));
	ALBEDO = mix(scene, deep, f);
}
