shader_type spatial;
// The rock of a dungeon (Dungeon: design/dungeons.md): packed dirt and stone, projected from
// three sides in world space (the meshes have no UVs). part: 0 floor (trodden dirt, stones),
// 1 walls (rock with bands and patches of earth), 2 vault (rock, darker).

uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int part = 1;
uniform float scale = 0.45;           // tiles per metre

varying vec3 w_pos;
varying vec3 w_nrm;

vec3 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy).rgb * w.x + texture(t, p.xz).rgb * w.y + texture(t, p.xy).rgb * w.z;
}

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 w = pow(abs(w_nrm), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = w_pos * scale;
	vec3 rock = tri(rock_tex, p, w);
	vec3 dirt = tri(dirt_tex, p * 1.3, w);
	// Large, slow patches deciding where earth shows through the rock.
	float patch = tri(dirt_tex, p * 0.13 + vec3(0.37), w).r;
	vec3 c;
	// Grey-brown stone and dark packed earth (the textures alone read as sunny sandstone).
	float lr = dot(rock, vec3(0.3, 0.5, 0.2));
	vec3 stone = mix(vec3(lr), rock, 0.35) * vec3(0.62, 0.56, 0.5);
	float ld = dot(dirt, vec3(0.3, 0.5, 0.2));
	vec3 earth_c = mix(vec3(ld), dirt, 0.55) * vec3(0.5, 0.4, 0.3);
	if (part == 0) {
		c = mix(earth_c, stone * 0.85, smoothstep(0.55, 0.75, patch) * 0.6);
	} else if (part == 1) {
		float band = 0.5 + 0.5 * sin(w_pos.y * 2.3 + patch * 6.0);
		float earth = clamp(smoothstep(0.35, 0.6, patch) * 0.8 + band * 0.25, 0.0, 1.0);
		c = mix(stone, earth_c, earth);
	} else {
		c = stone * 0.75;
	}
	ALBEDO = c;
	ROUGHNESS = 0.93;
	SPECULAR = 0.25;
}
