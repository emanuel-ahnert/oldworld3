// Suffering (SpellFx.Suffering): purple darkness round a body. `shell` 0: laid over the body itself,
// blackening it; 1: on a capsule round it, billows of dark smoke turning and rising, thick where one
// looks through the middle and gone at its outline (no hard edge). `amount` 0..1: eaten away from
// thin to thick as it goes.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, shadows_disabled, cull_back;

uniform float amount = 0.0;
uniform float shell = 0.0;
uniform float grow = 0.008;
uniform float turn = 0.0;
uniform float half_high = 1.0;     // the capsule's half height: it thins out toward its ends
varying vec3 at;
varying float tall;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	VERTEX += NORMAL * grow;
	tall = abs(VERTEX.y) / half_high;
	at = mat3(MODEL_MATRIX) * VERTEX;
}

void fragment() {
	// (wound: the higher, the further turned)
	float a = turn + at.y * 1.1;
	vec3 p = vec3(cos(a) * at.x - sin(a) * at.z, at.y * 0.75 - turn * 0.45, sin(a) * at.x + cos(a) * at.z);
	float n = noise(p * 2.6) * 0.6 + noise(p * 5.7 + 7.0) * 0.28 + noise(p * 12.0 + 3.0) * 0.12;
	float vein = smoothstep(0.03, 0.0, abs(n - 0.5));
	vec3 dark = mix(vec3(0.012, 0.0, 0.03), vec3(0.026, 0.003, 0.062), smoothstep(0.4, 0.75, n));
	ALBEDO = dark + vec3(0.3, 0.05, 0.62) * vein * mix(0.6, 0.12, shell);
	float body = smoothstep(1.0 - amount - 0.12, 1.0 - amount + 0.12, n * 0.7 + 0.3) * 0.94;
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float cloud = smoothstep(0.26, 0.6, n) * smoothstep(0.18, 0.85, facing) * smoothstep(1.0, 0.55, tall) * 0.95 * amount;
	ALPHA = clamp(mix(body, cloud, shell), 0.0, 1.0) * step(0.001, amount);
}
