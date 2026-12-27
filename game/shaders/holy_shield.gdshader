// Holy Shield (SpellFx.ShieldGlow): golden light laid over the paladin's shield, brightest at its
// edges, a band of light passing over it now and then; `flash` when it blocks a blow.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled, cull_back;

uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.36, 1.0);
uniform float amount = 0.0;
uniform float flash = 0.0;
varying float up;

void vertex() {
	VERTEX += NORMAL * 0.006;
	up = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.6);
	float band = smoothstep(0.12, 0.0, abs(fract(up * 0.5 - TIME * 0.35) - 0.5));
	float v = 0.15 + 0.04 * sin(TIME * 2.4) + rim * 0.75 + band * 0.22 + flash * 0.9;
	ALBEDO = tint.rgb * v;
	ALPHA = clamp(amount, 0.0, 1.0);
}
