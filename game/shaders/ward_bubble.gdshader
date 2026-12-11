shader_type spatial;
// Ward of Light (SpellFx.WardBubble): a bubble of light round the priest. Clear in the middle,
// bright at its rim (fresnel), with faint bands of light drifting over it and a soft shimmer;
// `flash` (a hit soaked) lights it all up for a moment, `fade` takes it away.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.4, 1.0);
uniform float strength = 1.0;     // how much shield is left (1 full): a weaker ward glows less
uniform float flash = 0.0;
uniform float fade = 1.0;

void fragment() {
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float edge = pow(rim, 3.4);
	// Bands of light drifting up over the surface, and a finer shimmer crossing them.
	vec3 p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 d = normalize(p - o);
	float bands = smoothstep(0.75, 1.0, sin(d.y * 9.0 - TIME * 1.6) * 0.5 + 0.5);
	float shimmer = sin(atan(d.z, d.x) * 14.0 + d.y * 6.0 + TIME * 2.3) * 0.5 + 0.5;
	float a = edge * (0.55 + 0.45 * strength) + bands * 0.06 * (0.5 + shimmer) + 0.025;
	a += flash * (0.07 + edge * 0.6);
	ALBEDO = tint.rgb * a * fade * 1.1;
}
