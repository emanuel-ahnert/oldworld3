shader_type spatial;
// Ward of Light (SpellFx.WardBubble): a bubble of light round the priest. Fully clear in the
// middle, a solid band of light at its border, with faint bands of light drifting over it and a soft shimmer;
// `flash` (a hit soaked) lights it all up for a moment, `fade` takes it away.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.4, 1.0);
uniform float strength = 1.0;     // how much shield is left (1 full): a weaker ward glows less
uniform float flash = 0.0;
uniform float fade = 1.0;
uniform float ribs = 0.0;         // Divine Shield: ribs of light from pole to pole, turning

void fragment() {
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// Clear through the middle: nothing shows inside rim 0.45; a solid band of light at the
	// border, with a soft glow leading into it.
	float mask = smoothstep(0.45, 0.8, rim);
	float border = smoothstep(0.78, 0.93, rim);
	float edge = border * 0.85 + pow(rim, 3.0) * 0.5;
	// Bands of light drifting up over the surface, and a finer shimmer crossing them (rim only).
	vec3 p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 d = normalize(p - o);
	float bands = smoothstep(0.75, 1.0, sin(d.y * 9.0 - TIME * 1.6) * 0.5 + 0.5);
	float shimmer = sin(atan(d.z, d.x) * 14.0 + d.y * 6.0 + TIME * 2.3) * 0.5 + 0.5;
	float a = edge * (0.55 + 0.45 * strength) + bands * 0.25 * (0.5 + shimmer) * mask;
	a += flash * (0.25 * mask + border * 0.6);
	if (ribs > 0.0) {
		float rib = pow(abs(cos(atan(d.z, d.x) * 5.0 + TIME * 0.7)), 40.0) * (1.0 - smoothstep(0.75, 0.98, abs(d.y)));
		float belt = smoothstep(0.035, 0.0, abs(abs(d.y) - 0.42)) * 0.7;
		a += ribs * max(rib, belt) * (0.1 + 0.6 * mask) * (0.4 + 0.6 * strength);
	}
	ALBEDO = tint.rgb * a * fade * 1.1;
}
