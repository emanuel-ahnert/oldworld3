// The sandworm's hide (WormBody): a straight tube of ringed plates bent along the worm's spine here,
// so nothing is rebuilt while it moves. The spine: SAMPLES points a fixed way apart from the head to
// the tail, and the way its back faces at each.
//   UV2.x  m from the head (the tube's), UV.x the angle round it (0 on the back, +-PI under the belly)
//   COLOR.r  how deep in the joint between two plates the point lies
// bent false: the jaws' outside, the same hide on an ordinary mesh.
shader_type spatial;

const int SAMPLES = 48;
uniform bool bent = true;
uniform float spacing = 0.532;
uniform vec3 pts[48];
uniform vec3 backs[48];
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 plate_c : source_color = vec3(0.60, 0.43, 0.29);
uniform vec3 joint_c : source_color = vec3(0.23, 0.14, 0.09);
uniform vec3 belly_c : source_color = vec3(0.76, 0.62, 0.45);
uniform vec3 sand_c : source_color = vec3(0.80, 0.64, 0.42);
uniform float segment = 0.95;       // m a ring is long
uniform float hurt = 0.0;           // a blow just landed: paler for a moment

varying vec3 wn;
varying float along;

vec3 spline(vec3 a, vec3 b, vec3 c, vec3 d, float t) {
	return 0.5 * ((2.0 * b) + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t);
}

vec3 slope(vec3 a, vec3 b, vec3 c, vec3 d, float t) {
	return 0.5 * ((c - a) + 2.0 * (2.0 * a - 5.0 * b + 4.0 * c - d) * t + 3.0 * (3.0 * b - a - 3.0 * c + d) * t * t);
}

void vertex() {
	along = UV2.x;
	if (bent) {
		float k = clamp(UV2.x / spacing, 0.0, float(SAMPLES) - 1.001);
		int i = int(k);
		float t = k - float(i);
		vec3 a = pts[max(i - 1, 0)];
		vec3 b = pts[i];
		vec3 c = pts[i + 1];
		vec3 d = pts[min(i + 2, SAMPLES - 1)];
		vec3 at = spline(a, b, c, d, t);
		vec3 fwd = -normalize(slope(a, b, c, d, t) + vec3(0.0, 1e-5, 0.0));
		vec3 up = mix(backs[i], backs[i + 1], t);
		up = normalize(up - fwd * dot(up, fwd));
		vec3 side = cross(up, fwd);
		vec3 n = NORMAL;
		VERTEX = at + side * VERTEX.x + up * VERTEX.y;
		NORMAL = normalize(side * n.x + up * n.y + fwd * n.z);
	}
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float ang = UV.x;
	float ring = floor(along / segment);
	// Each ring of plates side by side, a joint between them, every ring set off from the next.
	float cells = 9.0;
	float g = ang / TAU * cells + 0.5 * mod(ring, 2.0);
	vec2 id = vec2(mod(floor(g), cells), ring);
	float f = abs(fract(g) - 0.5) * 2.0;
	float seam = smoothstep(0.86, 0.98, f);
	float joint = bent ? max(COLOR.r, seam * 0.7) : COLOR.r;
	vec2 at = vec2(ang * 1.35, along);
	vec3 rock = texture(rock_tex, at / 2.6 + id * 0.37).rgb;
	float fine = texture(rock_tex, at / 0.8).g;
	float l = dot(rock, vec3(0.33));
	float under = smoothstep(1.9, 2.6, abs(ang));
	vec3 col = mix(plate_c, belly_c, under);
	col *= 0.55 + 0.75 * l + 0.35 * (fine - 0.45);
	col *= 0.86 + 0.26 * hash(id);
	col = mix(col, joint_c, clamp(joint, 0.0, 1.0) * 0.85);
	// Sand lying in what faces up, and rubbed into it everywhere a little.
	float lies = smoothstep(0.45, 0.95, wn.y + (fine - 0.5) * 0.7) * (1.0 - joint * 0.4);
	col = mix(col, sand_c * (0.8 + 0.4 * fine), lies * 0.6 + 0.08);
	col = mix(col, vec3(1.0, 0.86, 0.75), hurt * 0.25);

	// The relief bent into the light (as in shaders/serpent).
	float fade = 1.0 - smoothstep(14.0, 45.0, -VERTEX.z);
	float h = (l * 0.05 + fine * 0.018 - seam * 0.05);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(mix(NORMAL, abs(det) * NORMAL - grad, fade * step(1e-12, abs(det))));
	ALBEDO = col;
	ROUGHNESS = 0.88;
	SPECULAR = 0.25;
}
