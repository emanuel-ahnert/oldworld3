// A volcano's smoke plume (Terrain._build_volcano): a tall quad turned to the camera about the
// up axis; soft billowing smoke drifting up through it, narrow at the crater and spreading
// higher up, warm where the lava lights it from below, fading out at the top.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Gradient noise, each octave turned and shifted against the last, the coordinates warped by
// another noise: billows without a grid in them (plain value noise on a square lattice, a few
// octaves all on the same axes, showed its squares in the smoke from afar).
vec2 p_grad(vec2 i) {
	float h = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453) * 6.2831853;
	return vec2(cos(h), sin(h));
}

float p_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);          // quintic: no creases at the cells
	float a = dot(p_grad(i), f);
	float b = dot(p_grad(i + vec2(1, 0)), f - vec2(1, 0));
	float c = dot(p_grad(i + vec2(0, 1)), f - vec2(0, 1));
	float d = dot(p_grad(i + vec2(1, 1)), f - vec2(1, 1));
	return 0.5 + 0.75 * mix(mix(a, b, u.x), mix(c, d, u.x), u.y);   // about 0..1
}

const mat2 OCT = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));          // each octave turned 37 degrees

float fbm(vec2 p) {
	float v = 0.0;
	float w = 0.5;
	for (int k = 0; k < 5; k++) {
		v += p_noise(p) * w;
		p = OCT * p * 2.03 + vec2(1.7, 9.2);
		w *= 0.5;
	}
	return v / 0.97;
}

// Warped: the smoke's shapes curl round each other.
float billow(vec2 p) {
	vec2 w = vec2(fbm(p + vec2(0.0, 3.1)), fbm(p + vec2(5.2, 1.3)));
	return fbm(p + (w - 0.5) * 1.6);
}

void vertex() {
	// Turned to the camera about the world's up axis (the plume stays upright).
	vec3 to_cam = CAMERA_POSITION_WORLD - NODE_POSITION_WORLD;
	to_cam.y = 0.0;
	to_cam = normalize(to_cam + vec3(1e-4, 0.0, 0.0));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam));
	vec3 world = NODE_POSITION_WORLD + right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float up = 1.0 - UV.y;                                  // 0 at the crater .. 1 at the top
	float half_w = mix(0.12, 0.48, pow(up, 0.7));
	vec2 q = vec2((UV.x - 0.5) * 3.0, up * 4.0 - TIME * 0.06);
	float wob = (fbm(vec2(up * 3.0 - TIME * 0.05, 1.3)) - 0.5) * 0.25 * up;   // the column sways
	float x = abs(UV.x - 0.5 - wob) / half_w;
	float body = 1.0 - smoothstep(0.35, 1.0, x + (billow(q * 1.4) - 0.5) * 0.6);
	float puffs = smoothstep(0.3, 0.75, billow(q * 2.0 + vec2(0.0, -TIME * 0.04)));
	float a = body * mix(0.55, 1.0, puffs);
	a *= smoothstep(0.0, 0.06, up) * (1.0 - smoothstep(0.65, 1.0, up));
	vec3 c = mix(vec3(0.24, 0.22, 0.21), vec3(0.5, 0.5, 0.52), smoothstep(0.1, 0.8, up) * puffs);
	c = mix(c, vec3(0.75, 0.35, 0.12), (1.0 - smoothstep(0.0, 0.15, up)) * 0.6);   // lava glow at the bottom
	ALBEDO = c;
	ALPHA = a * 0.8;
}
