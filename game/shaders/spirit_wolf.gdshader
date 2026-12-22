shader_type spatial;
// The shaman's Spirit Wolf (SpiritWolf): the wolf as a ghost of pale blue light. See-through,
// brighter at its outline, its markings and fur still to be made out, mist running back along
// it, the paws fading away. Drawn over a pass that only lays down its depth (spirit_wolf_depth),
// so just its nearest side shows, not the far legs and the inside through it.
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled, shadows_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec3 glow : source_color = vec3(0.30, 0.58, 1.0);
uniform vec3 rim : source_color = vec3(0.72, 0.90, 1.0);
uniform float bottom = 0.0;          // the mesh's lowest point (local y)
uniform float height = 1.0;          // and its height

varying vec3 lp;
varying vec3 ln;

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
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	// The wolf's markings, its face above all: the painted colour's light and dark, spread out.
	vec3 paint = texture(albedo_tex, UV).rgb;
	float mark = smoothstep(0.16, 0.60, sqrt(dot(paint, vec3(0.3, 0.55, 0.15))));
	// Fur: strands flowing back and down (as in shaders/fur).
	vec3 n = normalize(ln);
	vec3 flow = normalize(vec3(0.0, -0.55, -1.0));
	vec3 u = flow - n * dot(flow, n);
	u = length(u) < 0.05 ? vec3(0.0, -1.0, 0.0) - n * n.y : u;
	u = normalize(u);
	vec3 v = cross(n, u);
	vec3 o = lp / height;
	vec2 hq = vec2(dot(o, v) * 260.0, dot(o, u) * 18.0);
	hq.y += vnoise(hq * vec2(0.05, 1.0)) * 2.0;
	float strands = vnoise(hq) * 0.6 + vnoise(hq * vec2(2.1, 1.7) + 7.3) * 0.4;
	strands = mix(0.5, strands, clamp(1.0 - length(fwidth(hq)) * 0.25, 0.0, 1.0));
	float tuft = vnoise(vec2(dot(o, v) * 34.0, dot(o, u) * 7.0));
	float fur = clamp(mark * (0.55 + 0.95 * strands) * (0.70 + 0.55 * tuft), 0.0, 1.0);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5) * (0.55 + 0.6 * strands);
	float k = (lp.y - bottom) / height;
	// Mist streaming from the head back to the tail (the models face +Z).
	vec2 q = vec2(o.z * 3.0 + TIME * 2.2, k * 5.0 + o.x * 2.0);
	float mist = vnoise(q) * 0.65 + vnoise(q * 2.3 + 4.0) * 0.35;
	vec3 c = mix(glow * vec3(0.10, 0.16, 0.36), glow * 1.35 + 0.22, fur) + rim * fres * 0.45;
	// The eyes (the only warm colour on it) burn white.
	float eye = smoothstep(0.10, 0.22, paint.r - paint.b) * step(0.6, k);
	c = mix(c, vec3(1.6, 1.9, 2.2), eye);
	ALBEDO = vec3(0.0);
	EMISSION = c * (0.85 + 0.30 * mist);
	ALPHA = clamp(mix(0.66, 0.52, mark) + 0.18 * (mist - 0.5) + 0.30 * fres, 0.0, 0.92) * smoothstep(-0.02, 0.22, k + 0.12 * (mist - 0.5));
}
