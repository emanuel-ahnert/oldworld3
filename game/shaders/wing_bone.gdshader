// The demon wings' bones, thorns and claws (DemonWings): black horn, grooved and pitted, worn brown on
// the ridges. Vertex colour: paler at the knuckles, darker along the shafts and at the claws' tips.
shader_type spatial;

uniform sampler2D horn : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D horn_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float solid = 1.0;         // less: see-through, in a fine grain (the camera close up)

void fragment() {
	if (solid < 1.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) >= solid) {
		discard;
	}
	ALBEDO = texture(horn, UV).rgb * COLOR.rgb * 1.5;
	NORMAL_MAP = texture(horn_normal, UV).rgb;
	ROUGHNESS = 0.45;
	SPECULAR = 0.45;
}
