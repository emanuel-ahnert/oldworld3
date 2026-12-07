// The sea (Terrain._build_sea): clear turquoise over the sand in the shallows, deeper blue
// further out (from how much water lies over the ground behind it, read from the depth buffer),
// rolling waves from two scrolling noise normal maps at two sizes, a band of foam where the
// water meets the shore, glossy with a fresnel sheen.
shader_type spatial;
render_mode cull_disabled, depth_draw_always;

uniform sampler2D wave_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform vec4 shallow : source_color = vec4(0.2, 0.68, 0.66, 1.0);
uniform vec4 mid : source_color = vec4(0.06, 0.42, 0.55, 1.0);
uniform vec4 deep : source_color = vec4(0.03, 0.17, 0.33, 1.0);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz / 14.0;
	vec3 n1 = texture(wave_normal, uv + TIME * vec2(0.016, 0.009)).rgb;
	vec3 n2 = texture(wave_normal, uv * 2.3 - TIME * vec2(0.011, 0.017)).rgb;
	vec3 n3 = texture(wave_normal, wpos.xz / 70.0 + TIME * vec2(0.004, -0.003)).rgb;
	NORMAL_MAP = normalize(n1 + n2 + n3 * 0.8 - 1.4) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.7;
	// The water between the surface and the ground behind it, along the view ray (m).
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	v.xyz /= v.w;
	float thick = max(0.0, -v.z + VERTEX.z);
	float t1 = smoothstep(0.0, 3.5, thick);
	float t2 = smoothstep(3.0, 18.0, thick);
	vec3 col = mix(shallow.rgb, mid.rgb, t1);
	col = mix(col, deep.rgb, t2);
	// Foam where it laps on the shore: a band that comes and goes, broken up by the waves.
	float lap = 0.5 + 0.5 * sin(TIME * 1.3 + (wpos.x + wpos.z) * 0.05);
	float foam = (1.0 - smoothstep(0.0, 0.25 + 0.35 * lap, thick)) * smoothstep(0.35, 0.75, n1.r * 0.6 + n2.g * 0.6);
	col = mix(col, vec3(0.92, 0.95, 0.95), clamp(foam, 0.0, 1.0) * 0.85);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = col;
	ROUGHNESS = mix(0.05, 0.25, foam);
	METALLIC = 0.0;
	SPECULAR = 0.65;
	ALPHA = clamp(mix(0.55, 0.97, t1) + fres * 0.2 + foam, 0.0, 1.0);
}
