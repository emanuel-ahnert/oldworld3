// The warlock's Eye of Kilrog (player/kilrog_eye.gd): a green eye, stealthed: half seen through,
// its edge shimmering. A glowing iris looks forward (-Z) with a dark slit of a pupil in it; the
// rest a veined, dim green ball.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, shadows_disabled;

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	vec3 d = normalize(lpos);
	// The iris round the forward point, the slit upright in it.
	vec2 f = d.xy;
	float iris = smoothstep(0.62, 0.5, length(f)) * step(0.0, -d.z);
	float slit = smoothstep(0.09, 0.05, abs(f.x) / (1.0 - smoothstep(0.0, 0.5, abs(f.y)) * 0.85 + 0.05)) * smoothstep(0.5, 0.4, abs(f.y)) * iris;
	float rings = 0.75 + 0.25 * sin(length(f) * 60.0 - TIME * 3.0);
	vec3 ball = vec3(0.06, 0.16, 0.05) + vec3(0.1, 0.25, 0.05) * pow(sin(atan(d.y, d.x) * 9.0 + d.z * 7.0) * 0.5 + 0.5, 6.0);
	vec3 col = mix(ball, vec3(0.45, 1.0, 0.25) * rings, iris);
	col = mix(col, vec3(0.01, 0.02, 0.0), slit);
	ALBEDO = col * 0.4;
	EMISSION = col * (0.6 + 1.6 * iris * (1.0 - slit));
	// Stealthed: half seen, more at the rim, the rim's shimmer running round it.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float shimmer = 0.5 + 0.5 * sin(TIME * 5.0 + d.y * 14.0 + d.x * 9.0);
	EMISSION += vec3(0.3, 0.9, 0.3) * rim * shimmer * 0.8;
	ALPHA = clamp(0.45 + iris * 0.35 + rim * 0.3, 0.0, 0.9);
}
