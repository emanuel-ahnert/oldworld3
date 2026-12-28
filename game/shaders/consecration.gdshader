// Consecration (Consecration.gd): holy ground. Its mesh is the ground itself (a hair higher, slopes and
// all). What glows on it, cracks full of light, the rings and the sun in the middle, also stands up from
// it: the eye's ray is followed through `layers` heights over the ground and the light of each is added,
// thinner the higher. All its movement goes up from the ground (nothing runs outward or turns): the light
// streams upward, and with every tick a sheet of it lifts off the whole figure at once.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D cracks : repeat_enable, filter_linear_mipmap;      // 0 at the cells' borders
uniform sampler2D smoke : repeat_enable, filter_linear_mipmap;       // soft noise
uniform vec4 tint : source_color = vec4(1.0, 0.7, 0.26, 1.0);
uniform float radius = 10.0;
uniform float grow = 1.0;            // 0..1: it comes up out of the ground, everywhere at once
uniform float strength = 1.0;        // 0..1 fade
uniform float since = 9.0;           // s since the last tick: a sheet of light rises
uniform float pull = 0.08;
uniform int layers = 9;              // (fewer on Low quality)
const float HIGH = 1.0;              // m the light stands over the ground

varying vec3 at;                     // from the middle, m
varying vec3 up;

void vertex() {
	at = VERTEX;
	up = NORMAL;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - min(pull / max(length(v.xyz), 0.01), 0.5);
	POSITION = PROJECTION_MATRIX * v;
}

float line(float d, float w) {
	return smoothstep(w, w * 0.25, abs(d));
}

// The figure: a double ring at the rim with dashes between, the sun: a ring and its rays.
float figure(vec2 q, float r, float w) {
	float a = atan(q.y, q.x);
	float v = line(r - radius * 0.97, 0.09 * w) + line(r - radius * 0.86, 0.05 * w) * 0.8;
	float k = 6.2832 / 24.0;
	float s = (abs(mod(a, k) - k * 0.5)) * r;
	v += line(s, 0.07 * w) * step(radius * 0.885, r) * step(r, radius * 0.945) * 0.9;
	v += line(r - radius * 0.3, 0.06 * w);
	float k2 = 6.2832 / 12.0;
	float b = a;
	float n = floor(b / k2);
	float s2 = abs(b - (n + 0.5) * k2) * r;
	float tip = radius * mix(0.62, 0.48, mod(n + 1200.0, 2.0));
	float along = clamp((r - radius * 0.32) / (tip - radius * 0.32), 0.0, 1.0);
	float edge = 0.55 * (1.0 - along);
	v += line(s2 - edge, 0.05 * w) * step(radius * 0.32, r) * step(r, tip) * 0.9;
	return v;
}

float glow(vec2 q, float w) {
	float r = length(q);
	if (r > radius + 0.15) return 0.0;
	float c = texture(cracks, q * 0.085).r;
	float live = texture(smoke, q * 0.05).r;
	live += 0.1 * sin(TIME * 0.9 + live * 25.0);            // (each part brightens and dims in its place)
	float seam = smoothstep(0.13 * w, 0.0, c) * smoothstep(0.3, 0.65, live) * 0.85;
	seam *= smoothstep(radius * 0.99, radius * 0.93, r);
	return seam + figure(q, r, w) * 0.75;
}

void fragment() {
	vec3 eye = normalize(at + NODE_POSITION_WORLD - CAMERA_POSITION_WORLD);
	vec3 nrm = normalize(up);
	float fall = max(-dot(eye, nrm), 0.16);
	float v = glow(at.xz, 1.0) * grow * (1.0 + 0.7 * exp(-since * 6.0));
	float r0 = length(at.xz);
	float jitter = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
	float stand = 0.0;
	for (int i = 0; i < layers; i++) {
		float h = (float(i) + jitter) / float(layers);
		vec2 q = (at - eye * (h * HIGH / fall)).xz;
		// Each place burns up to a height of its own, brighter puffs of it climbing one after another.
		float reach = texture(smoke, q * 0.32).r;
		float climb = 0.5 + 0.5 * cos(6.2832 * (h * 1.1 - TIME * 0.95 + reach * 4.0));
		float low = smoothstep(h, h + 0.25, reach * 0.95) * (1.0 - h) * (1.0 - h) * (0.35 + 1.5 * climb * climb);
		// The tick's sheet of light, on its way up.
		float sheet = exp(-pow((h - since * 1.5) * 5.0, 2.0)) * smoothstep(0.75, 0.15, since) * 1.5;
		stand += glow(q, 1.25) * (low + sheet) * smoothstep(0.0, 0.3, grow * 1.3 - h);
	}
	v += stand * 1.7 / float(layers);
	// The ground between lies in a faint uneven light, stronger at the rim.
	float haze = texture(smoke, at.xz * 0.09 + vec2(-TIME * 0.03, TIME * 0.02)).r;
	v += haze * 0.13 * (0.5 + smoothstep(radius * 0.5, radius, r0)) * smoothstep(radius, radius - 0.8, r0) * grow;
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.93, 0.72), clamp(v - 0.7, 0.0, 0.8)) * 1.25;
	ALPHA = clamp(v, 0.0, 1.0) * strength;
}
