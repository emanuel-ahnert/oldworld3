// Demon wings (DemonWings): leather covered in small overlapping scales, laid like roof tiles
// along the wing's own UVs (so they stay put as it folds): rows of rounded scales narrowing to a
// tip toward the wing's free edge (+V), each row lying over the base of the next, every scale a
// little different in size, place and shade. A scale is darker at its covered base and lighter
// toward its tip, and casts a thin shadow on the one under its tip; fine grit over all. A purple
// shimmer on the scales catches the light at grazing angles (and a faint one of its own),
// strongest toward their tips. Far off (scales smaller than a few pixels) it evens out.
shader_type spatial;
render_mode cull_disabled;

uniform vec2 scale_density = vec2(42.0, 30.0);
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

// The scale of row `row`, column `col` at grid point g: its outline value (< 1 inside) and the
// point in its own frame (x across, y from its base 0 to its tip 1).
vec3 scale_at(vec2 g, float row, float col) {
	vec2 id = vec2(col, row);
	float r = hash(id + 7.3);
	vec2 c = vec2(col + 0.5 * mod(row, 2.0) + 0.5 + (hash(id + 1.7) - 0.5) * 0.18, row + 0.45 + (hash(id + 4.1) - 0.5) * 0.12);
	float s = 0.92 + 0.2 * r;                        // a little bigger or smaller
	vec2 p = (g - c) / s;
	float t = clamp(p.y * 0.62 + 0.45, 0.0, 1.0);   // 0 at its base .. 1 at its tip
	float w = mix(0.72, 0.38, t * t);               // narrowing toward the tip
	float d = length(vec2(p.x / w, (p.y - 0.12) / 0.78));
	return vec3(d, p.x, t);
}

void fragment() {
	vec2 g = UV * scale_density;
	float row0 = floor(g.y);
	float col0 = floor(g.x - 0.5 * mod(row0, 2.0));
	// On top: the scale of the lowest row whose outline holds the point (each row lies over the
	// base of the one after it).
	float best_row = 1e9;
	vec3 top = vec3(2.0, 0.0, 0.0);
	vec2 top_id = vec2(0.0);
	float shadow = 0.0;
	for (int dr = -2; dr <= 1; dr++) {
		float row = row0 + float(dr);
		float cb = floor(g.x - 0.5 * mod(row, 2.0));
		for (int dc = -1; dc <= 1; dc++) {
			vec3 sc = scale_at(g, row, cb + float(dc));
			if (sc.x < 1.0 && row < best_row) {
				best_row = row;
				top = sc;
				top_id = vec2(cb + float(dc), row);
			}
		}
	}
	// The shadow of the row above's tips falling on this scale.
	for (int dc = -1; dc <= 1; dc++) {
		float row = best_row - 1.0;
		float cb = floor(g.x - 0.5 * mod(row, 2.0));
		vec3 sc = scale_at(g - vec2(0.0, 0.14), row, cb + float(dc));
		shadow = max(shadow, 1.0 - smoothstep(0.85, 1.05, sc.x));
	}
	float r = hash(top_id);
	float t = top.z;
	float rim = smoothstep(0.72, 1.0, top.x);         // its edge
	float shade = mix(0.74, 1.08, smoothstep(0.0, 0.85, t)) * (1.0 - 0.22 * rim) * (1.0 - 0.3 * shadow);
	shade *= 1.0 - 0.18 * abs(top.y);                  // rounded across
	float grit = vnoise(UV * 260.0) * 0.5 + vnoise(UV * 110.0 + 3.1) * 0.5;
	vec3 detail = vcol * (0.78 + 0.4 * r) * shade * (0.88 + 0.24 * grit);
	// Far off the scales are sub-pixel: the even average instead (no flicker).
	vec2 fw = fwidth(g);
	float far = smoothstep(0.25, 0.6, max(fw.x, fw.y));
	ALBEDO = mix(detail, vcol * 0.82, far);
	float ridge = (1.0 - rim) * smoothstep(0.2, 0.9, t);
	ROUGHNESS = mix(mix(0.82, 0.5, ridge), 0.75, far);
	SPECULAR = mix(0.1 + 0.15 * ridge, 0.15, far);
	METALLIC = 0.0;
	// The shimmer: on the raised scales toward their tips, at grazing angles, a little different per scale.
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	float sheen = (fres * 0.9 + 0.03) * mix(ridge * (0.5 + 0.9 * r), 0.4, far);
	EMISSION = shimmer * sheen * shimmer_strength;
}
