// The serpents' skin (Serpent: the cobra, the sand snake): scales and their pattern worked out
// per pixel from where on the body a point lies, so the tube can be rebuilt every frame.
//   UV.x   sin of the angle round the body (1 on the back, -1 on the belly)
//   UV2.x  cos of it (the sides)
//   UV.y   scale rows from the head (each row as long as the body there is thick)
//   UV2.y  m along the body from the head (the pattern)
//   COLOR  the head's own paint (its stripes, lips, nostrils): a = 1 there, 0 on the body
// Keeled, overlapping scales on the back and flanks, broad plates under the belly; each scale a
// shade of its own, darker in the seams between them, its relief bent into the light
// (screen-space bump: the tube has no tangents).
shader_type spatial;
render_mode cull_disabled;

uniform vec4 band_c : source_color = vec4(0.5, 0.38, 0.22, 1.0);
uniform vec4 dark_c : source_color = vec4(0.2, 0.14, 0.08, 1.0);
uniform vec4 belly_c : source_color = vec4(0.74, 0.65, 0.46, 1.0);
uniform int pattern = 0;            // 0: dark bands round it (the cobra); 1: saddles and side spots (the sand viper)
uniform float rows = 20.0;          // scales round the body
uniform float relief = 0.0022;      // m the scales stand up

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 band = band_c.rgb;
	vec3 dark = dark_c.rgb;
	vec3 belly = belly_c.rgb;
	float s = clamp(UV.x, -1.0, 1.0);
	float ang = atan(UV2.x, UV.x);                 // 0 on the back, +-PI under the belly
	float m = UV2.y;
	// The scales: rows offset half a scale from the next, diamonds with a keel down the middle.
	vec2 g = vec2(ang / TAU * rows, UV.y);
	float row = floor(g.y);
	g.x += 0.5 * mod(row, 2.0);
	vec2 id = vec2(floor(g.x), row);
	vec2 f = fract(g) - 0.5;
	float d = abs(f.x) * 1.15 + abs(f.y) * 0.85;
	float dome = 1.0 - smoothstep(0.22, 0.5, d);
	dome *= 0.55 + 0.45 * (f.y + 0.5);              // (rising toward the tail end: overlapping)
	dome += 0.35 * (1.0 - smoothstep(0.0, 0.07, abs(f.x))) * dome;
	float tint = hash(id);
	// Under the belly: broad plates across it.
	float ventral = smoothstep(-0.62, -0.78, s) * (1.0 - COLOR.a);
	float pf = fract(UV.y * 0.5);
	float plate = smoothstep(0.0, 0.12, pf) * (1.0 - smoothstep(0.82, 1.0, pf));
	float h = mix(dome, plate, ventral);

	// The pattern.
	vec3 col = band;
	if (pattern == 1) {
		float ph = m / 0.2;
		float c1 = fract(ph) - 0.5;
		float d1 = length(vec2(ang / 0.8, c1 / 0.3));
		float saddle = 1.0 - smoothstep(0.82, 0.98, d1);
		float rim = smoothstep(0.86, 1.0, d1) * (1.0 - smoothstep(1.02, 1.35, d1));
		float c2 = fract(ph + 0.5) - 0.5;
		float d2 = length(vec2((abs(ang) - 1.45) / 0.3, c2 / 0.18));
		float spot = 1.0 - smoothstep(0.75, 1.0, d2);
		col = mix(col, band * 1.18 + 0.03, rim * 0.7);
		col = mix(col, dark, saddle * 0.92);
		col = mix(col, mix(band, dark, 0.65), spot);
		// (a fine speckle of darker scales over all of it, as in the sand)
		col *= 1.0 - 0.15 * step(0.86, hash(id + 7.3));
	} else {
		float b = fract(m / 0.19);
		float bandd = 1.0 - smoothstep(0.3, 0.38, b) * (1.0 - smoothstep(0.92, 1.0, b));
		col = mix(dark, band, 1.0 - bandd);
	}
	col = mix(col, belly, smoothstep(-0.25, -0.6, s));
	col = mix(col, COLOR.rgb, COLOR.a);
	// Each scale its own shade; the seams between them darker.
	col *= 0.9 + 0.17 * tint;
	float fade = 1.0 - smoothstep(6.0, 28.0, -VERTEX.z);
	col *= mix(1.0, mix(0.8, 1.0, smoothstep(0.0, 0.35, h)), fade);

	// The relief, bent into the light (from the screen-space change of the height).
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float hx = dFdx(h * relief);
	float hy = dFdy(h * relief);
	vec3 n = NORMAL;
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (hx * r1 + hy * r2);
	NORMAL = normalize(mix(n, abs(det) * n - grad, fade * step(1e-12, abs(det))));

	ALBEDO = col;
	// (glossier and the scales took on the sky's blue)
	ROUGHNESS = mix(0.9, 0.7, h * fade);
	SPECULAR = 0.25;
}
