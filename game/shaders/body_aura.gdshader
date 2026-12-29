// The paladin's aura round his body (BodyAura): a quad facing the camera at his depth, so he stands
// in the middle of it. BodyAura gives his bones as thick lines on the quad (`seg`, m); they melt
// into one soft cover (no seams where limbs meet), and flames burn off its edge, all in one
// stream: upward, and off behind him as he runs (`lean`). Seen in front of a bright land too: it
// covers a little (`body`) besides adding.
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
uniform float fire = 1.0;             // how torn into flames, and how far they lick up
uniform float speed = 1.0;            // of its stream
uniform float wobble = 0.05;          // m
uniform float body = 0.4;             // how much it covers
uniform float feet = 0.0;             // 1: it gathers round his feet
uniform float strength = 0.0;

varying vec2 at;

void vertex() {
	at = VERTEX.xy;
}

// (Whole numbers: the same after an hour of play. A fract() hash lost its digits as TIME grew,
// and the flames turned into blocks with straight edges.)
vec2 slope(ivec2 c) {
	uvec2 u = uvec2(c + ivec2(32768)) * uvec2(1597334673u, 3812015801u);
	uint h = (u.x ^ u.y) * 1597334673u;
	h ^= h >> 15u;
	h *= 2246822519u;
	h ^= h >> 13u;
	float a = float(h & 65535u) * (6.2831853 / 65536.0);
	return vec2(cos(a), sin(a));
}

// Gradient noise, about -0.7..0.7.
float noise(vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	vec2 k = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(dot(slope(i), f), dot(slope(i + ivec2(1, 0)), f - vec2(1.0, 0.0)), k.x),
		mix(dot(slope(i + ivec2(0, 1)), f - vec2(0.0, 1.0)), dot(slope(i + ivec2(1, 1)), f - vec2(1.0, 1.0)), k.x), k.y);
}

// How far from him, m: x melted into one shape, y his real outline.
vec2 figure(vec2 p) {
	float s = 0.0;
	float m = 9.0;
	for (int i = 0; i < N; i++) {
		vec2 ab = seg[i].zw - seg[i].xy;
		vec2 ap = p - seg[i].xy;
		float d = length(ap - ab * clamp(dot(ap, ab) / max(dot(ab, ab), 1e-5), 0.0, 1.0)) - thick[i];
		s += exp(-d * 11.0);
		m = min(m, d);
	}
	return vec2(-log(max(s, 1e-9)) / 11.0 + 0.06, m);
}

// Light by distance: full at him, gone at `width`, without an edge anywhere.
float glow(float d) {
	return 1.0 / (1.0 + exp((d - width * 0.42) / (width * 0.17)));
}

void fragment() {
	float t = TIME * speed;
	// The stream, and the picture along it (q.y downstream).
	vec2 flow = vec2(0.0, 0.1 + 0.2 * fire) + lean;
	vec2 u = normalize(flow);
	vec2 q = vec2(at.x * u.y - at.y * u.x, dot(at, u));
	vec2 sway = vec2(noise(q * 2.3 + vec2(3.7, -t * 1.0)), noise(q * 2.3 + vec2(19.2, -t * 0.8)));
	vec2 p = at + sway * wobble * 2.0;
	vec2 fig = figure(p);
	float e0 = glow(fig.x);
	float e1 = glow(figure(p - flow * 0.5).x);
	float e2 = glow(figure(p - flow).x);
	float cover = 1.0 - (1.0 - e0) * (1.0 - 0.7 * e1) * (1.0 - 0.45 * e2);
	// Flames: long along the stream, running down it; where the cover thins they tear it.
	vec2 f = q * vec2(5.5, 2.2) + sway * 1.6 + vec2(0.0, -t * 2.2);
	float n = 0.5 + 0.75 * noise(f) + 0.4 * noise(f * 2.1 + vec2(5.3, -t * 1.3));
	float cut = fire * 0.62 * n;
	float v = smoothstep(cut, cut + 0.75, cover);
	// Broad wisps in it, brighter and thinner by turns, drawn along with the flames (no fine lines:
	// they read as seams).
	float wisp = smoothstep(-0.4, 0.45, noise(q * vec2(6.0, 2.0) + sway * 2.0 * fire + vec2(11.0, -t * 2.4)));
	v *= mix(mix(0.8, 0.35, fire), 1.1, wisp);
	v *= mix(0.2, 1.0, smoothstep(-0.1, 0.03, figure(at).y));   // thin over himself
	float high = at.y - floor_y;
	v *= smoothstep(-0.2, 0.0, high);                         // (out before the ground cuts it off)
	float low = smoothstep(0.8, 0.0, high + sway.y * 0.5);
	v *= mix(1.0, 0.1 + 1.15 * low, feet);
	v *= smoothstep(1.35, 1.1, abs(at.x)) * smoothstep(1.55, 1.3, abs(at.y));
	v *= strength;
	vec3 c = mix(outer, inner, smoothstep(0.25, 0.95, cover * (0.6 + 0.5 * wisp)));
	ALBEDO = c * v;
	ALPHA = clamp(v * body, 0.0, 1.0);
}
