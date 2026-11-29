shader_type spatial;
// Worn steel for weapons (Humanoid._worn_steel: the swords' and daggers' steel), as on the plate
// armour (cloth.gdshaderinc, kind 4): brushed streaks, pits and scratches with dirt in them,
// patches of wear (grit_tex, tools/pipeline/detail_textures.py), polished where nothing collects.
// The grit is projected from three sides in the model's own space (weapon UVs are not even).

uniform vec4 tint : source_color = vec4(0.6, 0.6, 0.6, 1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform sampler2D grit_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float grit_scale = 1.6;          // tiles per model unit (finer was lost on a thin blade)

varying vec3 o_pos;
varying vec3 o_nrm;

void vertex() {
	o_pos = VERTEX;
	o_nrm = NORMAL;
}

void fragment() {
	vec3 w = abs(normalize(o_nrm));
	w /= (w.x + w.y + w.z);
	vec3 p = o_pos * grit_scale;
	vec3 g = texture(grit_tex, p.yz).rgb * w.x + texture(grit_tex, p.xz).rgb * w.y + texture(grit_tex, p.xy).rgb * w.z;
	float dirt = g.g * 0.8 + 0.25 * smoothstep(0.55, 0.9, g.b);
	vec3 c = tint.rgb * texture(albedo_tex, UV).rgb;
	c *= 0.82 + 0.22 * (g.r - 0.5);
	c *= 1.0 - 0.5 * clamp(dirt, 0.0, 1.0);
	c *= vec3(1.04, 1.0, 0.94);          // (a little warm: the sky's reflection turned steel blue)
	ALBEDO = c;
	METALLIC = 0.75;
	ROUGHNESS = clamp(0.26 + 0.2 * (g.r - 0.5) + 0.45 * dirt, 0.12, 0.9);
}
