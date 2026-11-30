shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// A beam of daylight falling into a dungeon from its mouth (Dungeon): faint, strongest at the
// top (UV.y 0), fading down its length and toward its sides.

uniform vec3 color = vec3(1.0, 0.96, 0.85);
uniform float strength = 0.16;

void fragment() {
	float across = sin(UV.x * PI);
	float along = pow(1.0 - UV.y, 1.4);
	ALBEDO = color * strength * across * across * along;
}
