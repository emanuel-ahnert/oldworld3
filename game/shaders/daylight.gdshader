shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;   // (from behind, the camera at the start, it filled the screen)
// The way out of a dungeon (Dungeon): the tunnel's mouth seen from inside, an arch full of
// daylight: pale sky at the top, the sunlit land lower down, brighter than white (it blooms),
// its rim soft where the rock takes over.

void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);      // y up
	vec2 a = vec2(q.x * 1.1, max(q.y + 0.1, 0.0) * 1.05);   // straight sides, a round top
	float r = length(a);
	float inside = 1.0 - smoothstep(0.8, 1.0, r);
	float h = clamp(q.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 sky = vec3(0.72, 0.86, 1.0);
	vec3 land = vec3(0.95, 0.97, 0.82);
	vec3 c = mix(land, sky, smoothstep(0.25, 0.75, h));
	c *= 1.5 + 0.9 * (1.0 - smoothstep(0.0, 0.7, r));       // a brighter middle (more blew out to plain white)
	ALBEDO = c;
	ALPHA = inside;
}
