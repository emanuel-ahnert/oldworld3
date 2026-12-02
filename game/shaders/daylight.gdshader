shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;   // (from behind, the camera at the start, it filled the screen)
// The way out of a dungeon (Dungeon): the tunnel's mouth seen from inside, an arch full of
// daylight: pale sky at the top, the sunlit land lower down, brighter than white (it blooms),
// its rim soft where the rock takes over. Through the glow, faintly, the zone outside: a blurred
// picture of the view from the entrance (assets/dungeon/outside_<zone>.png), so the green of a
// meadow or the gold of the dunes shows without anything clear in it.

uniform sampler2D outside_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float has_outside = 0.0;
uniform float outside_mix = 0.8;     // how much of the picture comes through the glow

void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);      // y up
	vec2 a = vec2(q.x * 1.1, max(q.y + 0.1, 0.0) * 1.05);   // straight sides, a round top
	float r = length(a);
	float inside = 1.0 - smoothstep(0.8, 1.0, r);
	float h = clamp(q.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 sky = vec3(0.72, 0.86, 1.0);
	vec3 land = vec3(0.95, 0.97, 0.82);
	vec3 c = mix(land, sky, smoothstep(0.25, 0.75, h));
	float mid = 1.0 - smoothstep(0.0, 0.7, r);
	if (has_outside > 0.5) {
		// The middle of the picture (it is wider than the arch), the horizon a little below
		// the arch's middle; lifted toward the light, less of it where the middle blows out.
		vec2 uv = vec2(0.5 + (UV.x - 0.5) * 0.55, 0.5 + (UV.y - 0.5) * 0.75);
		vec3 o = textureLod(outside_tex, uv, 1.5).rgb;
		o = mix(o, vec3(dot(o, vec3(0.3, 0.55, 0.15))), 0.1) * 1.1;
		c = mix(c, o, outside_mix * (1.0 - 0.4 * mid));
		c *= 0.95 + 0.5 * mid;
	} else {
		c *= 1.5 + 0.9 * mid;                                // a brighter middle (more blew out to plain white)
	}
	ALBEDO = c;
	ALPHA = inside;
}
