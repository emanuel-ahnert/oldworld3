// The paladin's aura on the ground round his feet (AuraRing). Its mesh is the ground itself (the
// terrain's own triangles, a hair higher), the ring drawn on it by distance from `centre`.
// kind 0: Devotion, two calm rings with a wreath of round shields between; 1: Retribution, a
// ring of flickering spikes; 2: Vigor, streaks of wind whirling round.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform int kind = 0;
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform vec2 centre;                 // in the mesh's own x, z
uniform float radius = 1.25;         // m
uniform float strength = 0.0;        // 0..1 fade
uniform float pull = 0.08;           // m drawn nearer to the camera, so no bump of the ground covers it

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
	// Straight towards the eye: the same place on the screen, only its depth is less.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - min(pull / max(length(v.xyz), 0.01), 0.5);
	POSITION = PROJECTION_MATRIX * v;
}

float ring(float r, float where, float w) {
	float d = abs(r - where);
	return smoothstep(w, w * 0.3, d) + 0.3 * smoothstep(w * 4.0, 0.0, d);
}

void fragment() {
	vec2 p = (at - centre) / radius;
	float r = length(p);
	if (r > 1.0) discard;
	float a = atan(p.y, p.x);
	float v = 0.0;
	if (kind == 0) {
		v = ring(r, 0.92, 0.03) + ring(r, 0.58, 0.018) * 0.8;
		float k = 6.2832 / 8.0;
		float s = mod(a + TIME * 0.25, k) - k * 0.5;
		vec2 q = r * vec2(cos(s), sin(s)) - vec2(0.75, 0.0);
		float d = length(q);
		v += ring(d, 0.11, 0.02) * 0.8 + smoothstep(0.04, 0.015, d) * 0.8;
		v *= 0.85 + 0.15 * sin(TIME * 1.6);
	} else if (kind == 1) {
		v = ring(r, 0.62, 0.025);
		float k = 6.2832 / 12.0;
		float t = a - TIME * 0.45;
		float n = floor(t / k);
		float s = abs(t - (n + 0.5) * k) * r;           // m-ish off the spike's middle
		float odd = mod(n + 1200.0, 2.0);
		float far = mix(0.97, 0.82, odd) - 0.05 * sin(TIME * 5.0 + n * 2.4);
		float along = clamp((r - 0.64) / (far - 0.64), 0.0, 1.0);
		float w = 0.1 * (1.0 - along);
		v += smoothstep(w, w * 0.4, s) * step(0.64, r) * step(r, far) * (0.95 - 0.35 * along);
		v += ring(r, 0.5, 0.014) * 0.6;
		v *= 0.85 + 0.15 * sin(TIME * 4.0);
	} else {
		v = ring(r, 0.93, 0.02) * 0.6;
		for (int i = 0; i < 3; i++) {
			// Each a tail of wind: bright at its head, thinning out behind, drifting inward.
			float f = float(i);
			float s = fract((a - TIME * (1.9 + 0.35 * f)) / 6.2832 * -1.0 * (f < 1.5 ? 2.0 : 3.0) + f * 0.31);
			float where = 0.84 - 0.17 * f - 0.1 * s;
			v += smoothstep(0.05 * (1.0 - s) + 0.004, 0.0, abs(r - where)) * pow(1.0 - s, 1.5) * smoothstep(0.0, 0.04, s) * 1.3;
		}
	}
	v += 0.1 * smoothstep(1.0, 0.3, r);
	v *= smoothstep(1.0, 0.96, r);
	ALBEDO = tint.rgb * 1.3;
	ALPHA = clamp(v, 0.0, 1.0) * strength;
}
