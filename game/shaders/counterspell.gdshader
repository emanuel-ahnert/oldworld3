// Counterspell's circle (SpellFx.Counterspell): a blue magic circle made of splinters. While `burst`
// is 0 they form the whole circle; then they fly apart, turning and falling, and go out.
// UV2: a splinter's middle; COLOR.rgb: its own three random numbers.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.2, 0.55, 1.0, 1.0);
uniform float strength = 1.0;
uniform float burst = 0.0;           // 0 whole .. 1 scattered

varying vec3 rnd;

float ring(float r, float at, float w) {
	return smoothstep(w, 0.0, abs(r - at));
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

void vertex() {
	rnd = COLOR.rgb;
	vec2 d = VERTEX.xy - UV2;
	float a = burst * (rnd.x - 0.5) * 7.0;
	d = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * d;
	d.x *= mix(1.0, cos(burst * rnd.y * 6.0), 0.8);        // (tumbling)
	VERTEX.xy = UV2 * (1.0 + burst * (0.7 + 1.3 * rnd.z)) + d * (1.0 - 0.35 * burst);
	VERTEX.y -= burst * burst * (0.3 + 0.5 * rnd.y);
	VERTEX.z += burst * (rnd.x - 0.3) * 0.8;
}

void fragment() {
	vec2 p = UV;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float v = ring(r, 0.95, 0.045) * 1.3 + ring(r, 0.76, 0.018) + ring(r, 0.4, 0.02);
	v += step(0.79, r) * step(r, 0.9) * step(0.5, fract(ang * 30.0 / 6.2832)) * step(0.3, fract(ang * 7.0 / 6.2832 + 0.13)) * 0.8;
	float st = 1e3;
	for (int i = 0; i < 6; i++) {                          // two triangles
		float a0 = float(i) * 1.0472 + 0.5236;
		float a1 = a0 + 2.0944;
		st = min(st, seg(p, vec2(cos(a0), sin(a0)) * 0.76, vec2(cos(a1), sin(a1)) * 0.76));
	}
	v += smoothstep(0.028, 0.0, st);
	v += 0.16 + 0.3 * smoothstep(0.0, 0.15, burst) * (0.4 + 0.6 * rnd.z);      // the glass between the lines
	// (mixed, not added: by day added light went white)
	ALBEDO = mix(tint.rgb, vec3(0.45, 0.8, 1.0), clamp(v - 0.9, 0.0, 0.8)) * 1.25;
	ALPHA = clamp(v, 0.0, 1.0) * strength;
}
