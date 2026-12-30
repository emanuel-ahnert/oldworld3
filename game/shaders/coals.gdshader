// The coals in the blacksmith's forge (Workshop, assets/buildings/smithy/, its material "coals"): black
// lumps glowing orange to yellow between and under them, hottest in the middle of the heap, the
// glow breathing slowly and creeping over them (as under a bellows).
shader_type spatial;
render_mode cull_back, shadows_disabled;

uniform vec3 heart = vec3(0.0);    // the heap's middle (local), hottest there
uniform float reach = 0.6;         // m from it to where they are dull
uniform float energy = 3.0;

varying vec3 lpos;
varying vec3 lnorm;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
}

void fragment() {
	float t = TIME;
	vec3 p = lpos * 14.0;
	float n = noise(p + vec3(0.0, t * 0.35, 0.0)) * 0.6 + noise(p * 2.3 - vec3(t * 0.5, 0.0, t * 0.2)) * 0.4;
	float core = 1.0 - smoothstep(0.0, reach, length((lpos - heart).xz));
	// Glowing where the noise runs high, more towards the heart and on the sides and undersides of
	// the lumps (their tops ash-grey and dark).
	float side = 1.0 - clamp(lnorm.y, 0.0, 1.0) * 0.6;
	float breathe = 0.8 + 0.2 * sin(t * 1.3 + noise(lpos * 3.0) * 6.0);
	float hot = smoothstep(0.45 - core * 0.3, 0.8 - core * 0.2, n) * (0.35 + 0.65 * core) * side * breathe;
	vec3 glow = mix(vec3(0.9, 0.18, 0.02), vec3(1.0, 0.62, 0.15), smoothstep(0.4, 1.0, hot));
	ALBEDO = mix(vec3(0.045, 0.04, 0.038), vec3(0.16, 0.15, 0.14), smoothstep(0.55, 0.9, noise(p * 3.1)) * (1.0 - core));
	ROUGHNESS = 0.95;
	EMISSION = glow * hot * energy;
}
