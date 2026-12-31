// A waterfall's sheets (world/waterfall.gd): UV.x across (-1..1), UV.y the seconds the water has been
// falling, UV2.x the sheet's own number, UV2.y how far down it is (0 at the lip .. 1 in the pool).
// The pattern rides with the water: a drop let go at one moment keeps its look all the way down, so
// the streaks speed up and draw out by themselves as they fall.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, shadows_disabled, specular_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
instance uniform float murk = 0.0;        // (the unholy and undead lands' dark water)

void vertex() {
	// (the thin sheet lit like spray in the air, not by its own steep face)
	NORMAL = normalize(vec3(0.0, 1.0, 0.0) + NORMAL * 0.6);
}

void fragment() {
	float x = UV.x;
	float let_go = UV.y - TIME;
	float n = UV2.x;
	float a = texture(noise_tex, vec2(x * 0.55 + n * 0.37, let_go * 0.21 + n * 0.71)).r;
	float b = texture(noise_tex, vec2(x * 1.9 + n * 0.13, let_go * 0.55 + n * 0.29)).r;
	float c = texture(noise_tex, vec2(x * 5.3 + n * 0.77, let_go * 0.9 - n * 0.17)).r;
	float v = a * 0.4 + b * 0.35 + c * 0.25;
	// Whole at the lip, torn into ropes and spray further down, ragged at its sides.
	float down = UV2.y;
	float side = 1.0 - smoothstep(0.55, 1.0, abs(x) + (b - 0.5) * 0.5);
	float body = smoothstep(mix(0.24, 0.44, down), mix(0.44, 0.62, down), v);
	float foam = smoothstep(0.4, 0.68, v + down * 0.05);
	vec3 clear = mix(vec3(0.16, 0.34, 0.39), vec3(0.1, 0.12, 0.1), murk);
	vec3 white = mix(vec3(0.74, 0.8, 0.84), vec3(0.4, 0.42, 0.37), murk);
	ALBEDO = mix(clear, white, clamp(foam + down * 0.1, 0.0, 1.0));
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.15);
	ALPHA = body * side * mix(0.9, 0.8, down) * smoothstep(0.0, 0.03, down) * (1.0 - smoothstep(0.97, 1.0, down));
}
