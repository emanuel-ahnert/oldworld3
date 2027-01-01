// The demon wings' skin (DemonWings): thin torn hide between the bones, painted for the whole wing
// (tools/pipeline/demon_wings.py), its holes and torn edge in the picture's alpha. Light behind it
// shines through it red. Folded, the slack skin bags out between the bones in pleats; its free edge
// stirs a little in the air. Vertex colour: r how far from the bones beside it (0 at a bone, 1 midway),
// g how far out from the wrist.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float solid = 1.0;         // less: see-through, in a fine grain (the camera close up)
uniform float slack = 0.0;         // 0 open and taut .. 1 folded
uniform float stir = 0.0;          // how much the air stirs its edge (m)
uniform float beat = 0.0;          // the phase it stirs with

void vertex() {
	float mid = COLOR.r;
	float out_ = COLOR.g;
	float pleat = slack * (0.030 * mid + 0.012 * sin(mid * 9.0 + out_ * 4.0) * mid) * smoothstep(0.1, 0.6, out_);
	float wave = stir * mid * out_ * out_ * sin(beat * 2.0 - out_ * 7.0 + VERTEX.y * 6.0);
	VERTEX += NORMAL * (pleat + wave);
}

void fragment() {
	vec4 c = texture(skin, UV);
	// (Cut, not blended, and no alpha to coverage: that left pale lines along the bones.)
	if (c.a < 0.45 || (solid < 1.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) >= solid)) {
		discard;
	}
	ALBEDO = c.rgb * 1.15;
	EMISSION = c.rgb * 0.10;            // (the hide seen from its shaded side, mostly: without it all black)
	NORMAL_MAP = texture(skin_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = 0.62 - 0.12 * c.r;
	SPECULAR = 0.35;
	BACKLIGHT = c.rgb * vec3(0.9, 0.35, 0.3);
}
