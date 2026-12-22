// The djinn's wisp of smoke in place of legs (Enemy._djinn_body): a tapering tube, see-through
// blue, brightest at the waist and fading to nothing at the tip; streaks of smoke wind down it.
// UV.x round the tube, UV.y 0 at the waist .. 1 at the tip.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, shadows_disabled;

uniform vec3 color : source_color = vec3(0.16, 0.38, 0.95);
uniform vec3 core : source_color = vec3(0.45, 0.72, 1.0);
uniform float alpha = 0.7;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	float v = UV.y;
	// Streaks winding down and round (tiling round the tube: x in whole turns).
	vec2 q = vec2(UV.x * 6.0 + v * 3.0 - TIME * 0.35, v * 5.0 - TIME * 1.1);
	float n = noise(q) * 0.6 + noise(q * 2.3 + 7.0) * 0.4;
	// Edges of the tube (seen side-on) softer than its face: a smoke-like rim fade.
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float a = alpha * (1.0 - smoothstep(0.35, 1.0, v)) * (0.45 + 0.75 * n) * smoothstep(0.0, 0.45, facing);
	a = mix(a, 0.97, 1.0 - smoothstep(0.0, 0.22, v));      // (solid at the waist: nothing of the hips through it)
	ALBEDO = mix(color, core, n * n * (1.0 - v) * 0.8);
	ALPHA = clamp(a, 0.0, 1.0);
}
