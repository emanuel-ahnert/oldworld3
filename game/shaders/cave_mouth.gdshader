shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A cave's opening between boulders (DungeonEntrance): black, rounded at the top, its rim
// ragged and soft where the stones in front of it take over; the bottom runs into the ground.

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);      // y up
	// An arch: straight sides below, a round top above.
	vec2 a = vec2(q.x * 1.15, max(q.y - 0.05, 0.0) * 1.05);
	float r = length(a);
	float ragged = (noise(UV * 7.0) - 0.5) * 0.22 + (noise(UV * 19.0) - 0.5) * 0.08;
	ALBEDO = vec3(0.0);
	ALPHA = 1.0 - smoothstep(0.78, 0.98, r + ragged);
}
