// Shadow Form (priest): put on every part of the hero in place of its own material (Shadow
// Form's override) it turns him black from head to toe, a figure cut out of darkness; the dark
// smoke and violet-black flames round him (SpellFx.ShadowForm) do the rest. (A violet rim by
// the angle to the eye lit the MakeHuman body all over: its normals don't give a clean rim.)
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform float solid = 1.0;      // less: see-through, in a fine grain (the camera close up)

void fragment() {
	if (solid < 1.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) >= solid) {
		discard;
	}
	ALBEDO = vec3(0.0);
}
