// The wings of light of Holy Wrath (LightWings): every ray a narrow strip, its shape worked out here
// from the arm of the wing it springs from, turned to face the camera round its own length.
// UV: x across the ray (-1..1), y along it (0 root .. 1 tip). UV2: x its place on the arm
// (0 shoulder .. 1 tip of the arm), y the side (1 right, -1 left). COLOR: r a random number,
// g its length (of MAX_LEN), b its width (of MAX_WIDTH), a 0: the arm itself, 1: a ray.
// Mixed, not added: added light is lost before a bright sky.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float open = 0.0;             // 0 shut against the back .. 1 spread
uniform float grow = 0.0;             // the rays shoot out from the arm
uniform float fade = 1.0;
uniform float sweep = 0.4;            // how far the wings lie back (radians)
uniform float beat = 0.0;             // the beat's angle now, and a moment ago (the tips follow late)
uniform float beat_late = 0.0;
uniform vec3 core : source_color = vec3(1.0, 0.97, 0.84);
uniform vec3 edge : source_color = vec3(1.0, 0.66, 0.16);

const float MAX_LEN = 1.6;
const float MAX_WIDTH = 0.2;

varying float rnd;
varying float is_ray;
varying vec2 across;                  // the place across times the width, and the width: divided per
                                      // pixel (UV.x alone zigzags along a tapering strip)

vec2 arm(float u) {
	return vec2(0.6 * u * mix(0.35, 1.0, open), 0.52 * sin(u * 1.75) * mix(0.75, 1.0, open));
}

vec3 at(float u, float t, float side, float len, float ray) {
	vec2 p;
	if (ray < 0.5) {
		p = arm(t);
	} else {
		float a = mix(-1.5, mix(-1.3, 1.02, pow(u, 1.25)), open);
		vec2 d = vec2(cos(a), sin(a));
		float l = len * t * grow;
		p = arm(u) + d * l + vec2(d.y, -d.x) * 0.035 * len * t * t;
	}
	float out_ = clamp(p.x / 1.6, 0.0, 1.0);
	float yaw = sweep + mix(beat, beat_late, out_) * (0.4 + 0.6 * out_);
	return vec3(side * (0.06 + p.x * cos(yaw)), p.y, max(p.x, 0.0) * sin(yaw));
}

void vertex() {
	rnd = COLOR.r;
	is_ray = COLOR.a;
	float len = COLOR.g * MAX_LEN;
	vec3 p = at(UV2.x, UV.y, UV2.y, len, COLOR.a);
	vec3 along = at(UV2.x, UV.y + 0.02, UV2.y, len, COLOR.a) - at(UV2.x, UV.y - 0.02, UV2.y, len, COLOR.a);
	vec3 vp = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec3 va = (MODELVIEW_MATRIX * vec4(along, 0.0)).xyz;
	vec3 s = cross(va, vp);
	s = length(s) > 1e-6 ? normalize(s) : vec3(1.0, 0.0, 0.0);
	// A blade of light: narrow at the arm, widest a third along, down to a point.
	float w = COLOR.a > 0.5 ? smoothstep(-0.25, 0.3, UV.y) * pow(1.0 - UV.y, 0.6) : (1.0 - 0.6 * UV.y) * smoothstep(0.0, 0.1, UV.y);
	w = max(w, 0.004);
	across = vec2(UV.x * w, w);
	VERTEX = vp + s * UV.x * w * COLOR.b * MAX_WIDTH;
	NORMAL = vec3(0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float x = clamp(abs(across.x / across.y), 0.0, 1.0);
	float heart = exp(-x * x * 18.0);
	float halo = pow(1.0 - x, 1.6);
	// Light running out along the ray, each at its own time.
	float run = 0.5 + 0.5 * sin(UV.y * 9.0 - TIME * (3.0 + rnd * 2.0) + rnd * 40.0);
	float tip = is_ray > 0.5 ? pow(1.0 - UV.y, 0.75) : 1.0 - 0.5 * UV.y;
	float a = (heart * 0.75 + halo * 0.5) * tip * (0.72 + 0.28 * run);
	ALBEDO = mix(edge, core, clamp(heart * (1.15 - 0.6 * UV.y), 0.0, 1.0)) * (1.15 + 0.35 * run * heart);
	ALPHA = clamp(a, 0.0, 1.0) * fade;
}
