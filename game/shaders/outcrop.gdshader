shader_type spatial;
// Rock standing out of the ground (the old mine's outcrop, SideQuests.Mine): the land's own cliff
// texture laid on from three sides in world space, as the terrain's mountains have it
// (terrain.gdshader), its tint, moss or snow lying where it faces up.
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D top_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec4 moss = vec4(0.0);
uniform float snow = 0.0;
uniform float tile = 12.0;

varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec3 tri(sampler2D t, vec3 p, vec3 n, float s) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(t, vec2(p.z, -p.y) / s).rgb * w.x + texture(t, p.xz / s).rgb * w.y + texture(t, vec2(p.x, -p.y) / s).rgb * w.z;
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 c = mix(tri(rock_tex, wpos, n, tile), tri(rock_tex, wpos + 3.7, n, tile * 0.37), 0.35);
	float lum = dot(c, vec3(0.33));
	float up = smoothstep(0.55, 0.85, n.y + (lum - 0.4) * 0.5);
	c = mix(c, texture(top_tex, wpos.xz / tile).rgb, up * 0.6) * tint;
	c = mix(c, moss.rgb * (0.5 + lum), up * moss.a);
	c = mix(c, vec3(1.0, 1.05, 1.12), up * snow);
	ALBEDO = c * 0.8;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
