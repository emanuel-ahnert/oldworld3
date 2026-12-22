shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx, shadows_disabled;
// A ball of water in the air (Water Shield on the High quality): its surface rolls and wobbles,
// what is behind shows through bent and upside down as through a real drop, the water darkens
// toward its thick middle, light nets drift inside and the rim mirrors the sky.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec3 deep : source_color = vec3(0.03, 0.22, 0.42);
uniform vec3 clear : source_color = vec3(0.55, 0.85, 0.95);
uniform float radius = 0.13;
uniform float phase = 0.0;

varying vec3 dir;

float swell(vec3 d, float t) {
	return sin(dot(d, vec3(3.1, 1.7, -2.3)) + t * 3.1) * 0.5
		+ sin(dot(d, vec3(-2.2, 4.3, 1.9)) - t * 3.9) * 0.3
		+ sin(dot(d, vec3(5.3, -2.9, 4.7)) + t * 5.3) * 0.2;
}

float ripple(vec3 d, float t) {
	return sin(dot(d, vec3(9.0, 5.0, -7.0)) + t * 4.0) + sin(dot(d, vec3(-8.0, 10.0, 6.0)) - t * 5.0)
		+ 0.6 * sin(dot(d, vec3(13.0, -11.0, 12.0)) + t * 6.5);
}

void vertex() {
	float t = TIME + phase;
	dir = normalize(VERTEX);
	vec3 a = normalize(cross(dir, abs(dir.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 b = cross(dir, a);
	float e = 0.08;
	vec3 da = normalize(dir + a * e);
	vec3 db = normalize(dir + b * e);
	vec3 p = dir * (1.0 + 0.11 * swell(dir, t));
	vec3 pa = da * (1.0 + 0.11 * swell(da, t));
	vec3 pb = db * (1.0 + 0.11 * swell(db, t));
	vec3 n = normalize(cross(pa - p, pb - p));
	NORMAL = dot(n, dir) < 0.0 ? -n : n;
	VERTEX = p * radius;
}

// Thin bright lines that wander and meet, as sunlight makes on the bed of a pool.
float nets(vec3 p, float t) {
	float v = 0.0;
	for (int i = 0; i < 3; i++) {
		p += 0.45 * sin(p.yzx * 1.7 + vec3(t, -t * 0.8, t * 1.2) + float(i));
		v += abs(sin(p.x + p.y * 0.6) * cos(p.z - p.y * 0.4));
	}
	return pow(1.0 - clamp(v / 2.2, 0.0, 1.0), 4.0);
}

void fragment() {
	float t = TIME + phase;
	vec3 d = normalize(dir);
	float e = 0.03;
	float r0 = ripple(d, t);
	vec3 g = vec3(ripple(d + vec3(e, 0.0, 0.0), t), ripple(d + vec3(0.0, e, 0.0), t), ripple(d + vec3(0.0, 0.0, e), t)) - r0;
	g = (VIEW_MATRIX * MODEL_MATRIX * vec4(g / e, 0.0)).xyz / max(length(MODEL_MATRIX[0].xyz), 0.001);
	vec3 n = normalize(NORMAL - g * 0.012);
	NORMAL = n;
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	// The ball as a lens: the picture behind shifted against the surface's slope, more at the rim.
	float size = radius * PROJECTION_MATRIX[1][1] / max(-VERTEX.z, 0.05) * 0.5;
	vec2 aspect = vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0);
	vec2 bend = vec2(-n.x, n.y) * size * aspect * 1.9;
	vec3 behind;
	behind.r = textureLod(screen, SCREEN_UV + bend * 0.96, 1.0).r;
	behind.g = textureLod(screen, SCREEN_UV + bend, 1.0).g;
	behind.b = textureLod(screen, SCREEN_UV + bend * 1.04, 1.0).b;
	float thick = facing;
	vec3 water = behind * mix(clear, deep * 2.2, thick * 0.6);
	float light = clamp(dot(behind, vec3(0.3, 0.6, 0.1)), 0.02, 1.0);
	water += deep * light * 0.7 * thick;
	water += vec3(0.6, 0.9, 1.0) * nets(d * 3.2, t * 0.9) * (0.15 + light * 0.6) * thick;
	float rim = pow(1.0 - facing, 3.5);
	water += vec3(0.55, 0.8, 1.0) * rim * (0.12 + light * 0.7);
	ALBEDO = vec3(0.0);
	EMISSION = water;
	ROUGHNESS = 0.04;
	SPECULAR = 0.8;
	METALLIC = 0.0;
	ALPHA = 1.0;
}
