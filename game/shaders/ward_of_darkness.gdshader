// Ward of Darkness (SpellFx.DarkWard): Suffering's darkness round the priest, but one that stays and
// can be seen through: smoke winding round him, thin where one looks through the middle and thick at
// its outline, with veins of violet light in it (Shadow Form's own smoke is black: they set it apart).
// `amount` 0..1: how much of it there is; `dense` 0..1: closed all over, as Suffering is (when it goes
// up); `strength`: what is left of the shield (its light); `flash`: a hit soaked.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, shadows_disabled, cull_back;

uniform float amount = 0.0;
uniform float dense = 0.0;
uniform float strength = 1.0;
uniform float flash = 0.0;
uniform float turn = 0.0;
uniform float half_high = 1.0;
varying vec3 at;
varying float up;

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
	up = VERTEX.y / half_high;
	at = mat3(MODEL_MATRIX) * VERTEX;
}

void fragment() {
	// (wound: the higher, the further turned)
	float a = turn + at.y * 1.3;
	vec3 p = vec3(cos(a) * at.x - sin(a) * at.z, at.y * 0.8 - turn * 0.4, sin(a) * at.x + cos(a) * at.z);
	float n = noise(p * 2.2) * 0.62 + noise(p * 5.1 + 7.0) * 0.27 + noise(p * 11.0 + 3.0) * 0.11;
	float vein = smoothstep(0.028, 0.0, abs(n - 0.5));
	float wide = smoothstep(0.16, 0.0, abs(n - 0.5));
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = smoothstep(0.02, 0.36, facing) * smoothstep(0.95, 0.4, facing);     // (gone at the very outline: no hard edge)
	float ends = smoothstep(1.0, 0.8, abs(up));
	float light = (0.35 + 0.65 * strength) * (1.0 + 2.2 * flash);
	vec3 dark = mix(vec3(0.012, 0.0, 0.03), vec3(0.05, 0.006, 0.12), smoothstep(0.4, 0.75, n));
	ALBEDO = dark + (vec3(0.3, 0.05, 0.68) * vein * 0.8 + vec3(0.06, 0.008, 0.16) * wide) * light;
	float smoke = smoothstep(0.36, 0.56, n);
	float through = smoke * mix(0.12, 0.88, rim) + vein * mix(0.12, 0.6, rim) * light;
	float closed = smoothstep(0.26, 0.6, n) * smoothstep(0.1, 0.6, facing) * 0.95;
	ALPHA = clamp(mix(through, closed, dense) + flash * 0.2 * rim, 0.0, 0.95) * ends * amount;
}
