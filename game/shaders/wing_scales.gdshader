// Demon wings (DemonWings): gritty, scaly leather. Overlapping rounded scales in offset rows
// (along the wing's own UVs, so they stay put as it folds), dark grooves between them, each
// scale a little lighter or darker, fine grit over all; and a purple shimmer on the scales that
// catches the light at grazing angles (and a faint one of its own), strongest at their edges.
shader_type spatial;
render_mode cull_disabled;

uniform vec2 scale_density = vec2(26.0, 18.0);
uniform vec3 shimmer : source_color = vec3(0.72, 0.14, 0.78);      // purple, not blue
uniform float shimmer_strength = 0.3;

varying vec3 vcol;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vcol = pow(COLOR.rgb, vec3(2.2));               // (sRGB colours: read as linear they came out bright purple)
}

void fragment() {
	vec2 g = UV * scale_density;
	float row = floor(g.y);
	g.x += 0.5 * mod(row, 2.0);                       // brick rows: each scale over the gap below
	vec2 id = vec2(floor(g.x), row);
	vec2 f = fract(g) - vec2(0.5, 0.35);
	float d = length(f * vec2(1.0, 1.35));             // a rounded scale, its tip toward the edge
	float groove = smoothstep(0.36, 0.5, d);
	float r = hash(id);
	float grit = vnoise(UV * 220.0) * 0.5 + vnoise(UV * 90.0 + 3.1) * 0.5;
	vec3 base = vcol * (0.75 + 0.45 * r) * (1.0 - 0.65 * groove) * (0.85 + 0.3 * grit);
	ALBEDO = base;
	ROUGHNESS = mix(0.5, 0.9, groove);
	SPECULAR = 0.18 * (1.0 - groove);
	METALLIC = 0.0;
	// The shimmer: on the raised scales, at grazing angles, a little different per scale.
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	float sheen = (fres * 0.9 + 0.03) * (1.0 - groove) * (0.5 + 0.9 * r) * smoothstep(0.05, 0.3, d);
	EMISSION = shimmer * sheen * shimmer_strength;
}
