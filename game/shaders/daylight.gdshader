shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
// The way out of a dungeon (Dungeon._build_light): daylight filling the tunnel's end, seen from
// inside. An opaque pane much bigger than the opening: the rock round it (a cave) or the wall
// with the doorway (a built dungeon) hides the rest, so the opening's outline is the rock's or
// the doorway's own (a soft sprite floated in front of the tunnel's rounded end). Pale sky at the
// top, the sunlit land lower down, brighter than white (it blooms); through the glow, faintly,
// the zone outside: a blurred picture of the view from the entrance
// (assets/dungeon/outside_<zone>.png), so the green of a meadow or the gold of the dunes shows
// without anything clear in it. One-sided: the camera may pass behind it (a cave).

uniform sampler2D outside_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float has_outside = 0.0;
uniform float outside_mix = 0.8;     // how much of the picture comes through the glow
uniform vec2 open_size = vec2(4.4, 4.6);   // m: the opening's width and height (its middle shines brightest)

// The pane's own space (Dungeon turns it to face into the dungeon): x across, +x on the right
// as seen from inside; y up from the dungeon's floor.
varying vec3 m_pos;

void vertex() {
	m_pos = VERTEX;
}

void fragment() {
	float h = clamp(m_pos.y / open_size.y, 0.0, 1.0);
	vec2 a = vec2(m_pos.x / (open_size.x * 0.5), (m_pos.y - open_size.y * 0.45) / (open_size.y * 0.55));
	float mid = 1.0 - smoothstep(0.0, 0.9, length(a));
	vec3 sky = vec3(0.72, 0.86, 1.0);
	vec3 land = vec3(0.95, 0.97, 0.82);
	vec3 c = mix(land, sky, smoothstep(0.25, 0.75, h));
	if (has_outside > 0.5) {
		// The picture at a fixed size (8.4 m across, its middle 1.9 m up: the horizon a little
		// over eye height), whatever the opening's: a narrow door shows less of it. Lifted
		// toward the light, less of it where the middle blows out.
		vec2 uv = vec2(0.5 + m_pos.x / 8.4, 0.5 - (m_pos.y - 1.9) / 5.3);
		vec3 o = textureLod(outside_tex, uv, 1.5).rgb;
		o = mix(o, vec3(dot(o, vec3(0.3, 0.55, 0.15))), 0.1) * 1.1;
		c = mix(c, o, outside_mix * (1.0 - 0.5 * mid));
	}
	// Far brighter than the torchlit rock (the eye is used to the dark): it blooms over the
	// opening's edge, the middle blown out nearly white.
	c = mix(c, vec3(1.0, 0.99, 0.95), 0.35 * mid) * (1.7 + 1.5 * mid);
	ALBEDO = c;
}
