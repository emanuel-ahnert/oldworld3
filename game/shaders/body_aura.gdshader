// The paladin's aura round his body (BodyAura): a quad facing the camera at his depth, so he stands
// in the middle of it. BodyAura gives his bones as thick lines on the quad (`seg`, m); the light
// lies round them by distance, its edge torn by noise that drifts upward, and streams off behind
// him as he runs (`lean`). Seen in front of a bright land too: it covers a little (`body`) besides adding.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

const int N = 13;
uniform vec4 seg[13];                 // from, to
uniform float thick[13];              // m
uniform vec2 lean;                    // where it streams to, m
uniform float floor_y = -1.0;         // his feet's height on the quad
uniform vec3 inner : source_color = vec3(1.0, 0.8, 0.3);
uniform vec3 outer : source_color = vec3(1.0, 0.35, 0.05);
uniform float width = 0.25;           // m, how far it reaches
uniform float fire = 1.0;             // how torn into tongues, and how far they lick up
uniform float speed = 1.0;            // of its drift
uniform float wobble = 0.05;          // m
uniform float body = 0.4;             // how much it covers
uniform float feet = 0.0;             // 1: it gathers round his feet
uniform float strength = 0.0;

varying vec2 at;

void vertex() {
	at = VERTEX.xy;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float figure(vec2 p) {
	float s = 0.0;
	for (int i = 0; i < N; i++) {
		vec2 ab = seg[i].zw - seg[i].xy;
		vec2 ap = p - seg[i].xy;
		float d = length(ap - ab * clamp(dot(ap, ab) / max(dot(ab, ab), 1e-5), 0.0, 1.0)) - thick[i];
		s += exp(-d * 22.0);          // (a soft union: no creases where limbs meet)
	}
	return -log(max(s, 1e-9)) / 22.0;
}

void fragment() {
	float t = mod(TIME, 1000.0) * speed;
	vec2 p = at;
	float slow = noise(p * 3.2 + vec2(3.0, -t * 1.1));
	float fast = noise(p * vec2(9.0, 4.5) + vec2(slow * 1.5, -t * 2.6));
	float n = slow * 0.6 + fast * 0.4;
	p += (vec2(slow, noise(p * 3.2 + vec2(17.0, -t * 0.9))) - 0.5) * 2.0 * wobble;
	float near = figure(p);
	// Tongues: the figure again, licking up and off behind him, further where the noise is high.
	float lick = smoothstep(0.35, 0.85, n);
	float far = figure(p - vec2(0.0, 0.2 * fire * lick) - lean * (0.35 + lick));
	float w = width * (0.55 + 0.9 * mix(0.5, n, 0.4 + 0.6 * fire));
	// (What has left him is thinner, and torn: running, it's a ghostly trail, not a slab.)
	float trail = clamp(1.0 - far / w, 0.0, 1.0) * mix(0.35, 0.8, smoothstep(0.3, 0.75, n)) * smoothstep(0.75, 0.0, near);
	float k = max(clamp(1.0 - near / w, 0.0, 1.0), trail);
	// Thicker here, thinner there, and always moving: no even outline.
	float veil = noise(p * vec2(4.0, 2.4) + vec2(-slow * 2.0, -t * 1.7));
	float v = pow(k, 1.7) * mix(0.75, smoothstep(0.15, 0.8, veil) * 1.35, 0.35 + 0.5 * fire);
	v *= mix(0.22, 1.0, smoothstep(-0.09, 0.02, near));      // thin over himself
	float high = at.y - floor_y;
	v *= smoothstep(-0.2, 0.0, high);                         // (out before the ground cuts it off)
	float low = smoothstep(0.75, 0.05, high + (slow - 0.5) * 0.5);
	v *= mix(1.0, 0.1 + 1.15 * low, feet);
	v *= smoothstep(1.35, 1.15, abs(at.x)) * smoothstep(1.55, 1.35, abs(at.y));
	v *= strength;
	vec3 c = mix(outer, inner, smoothstep(0.35, 1.0, k));
	ALBEDO = c * v;
	ALPHA = clamp(v * body, 0.0, 1.0);
}
