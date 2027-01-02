shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// A beam of daylight falling into a dungeon from its mouth (Dungeon): faint, strongest at the
// top (UV.y 0), fading down its length and toward its sides.

uniform vec3 color = vec3(1.0, 0.96, 0.85);
uniform float strength = 0.16;
// 1: seen only looking toward where the light comes from (a dungeon's mouth). From the mouth, looking in, one
// looks down along the beams: their crossed panes lay on the floor as pale smears.
uniform float against = 0.0;

varying vec3 v_up;      // the beam's way up to the light, in view space

void vertex() {
	v_up = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	float across = sin(UV.x * PI);
	float along = pow(1.0 - UV.y, 1.4);
	// Gone near the camera: it starts right among them, where they showed as pale panes.
	float near = smoothstep(2.0, 5.0, length(VERTEX));
	float seen = mix(1.0, smoothstep(0.1, 0.5, dot(-VIEW, normalize(v_up))), against);
	ALBEDO = color * strength * across * across * along * near * seen;
}
