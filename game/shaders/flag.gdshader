shader_type spatial;
// A flag at its pole (PirateShip): fast at UV.x 0, flying in waves toward 1.
render_mode cull_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	float far = UV.x;
	float w = TIME * 6.0 - far * 7.0;
	VERTEX.z += (sin(w) * 0.13 + sin(w * 0.47 + UV.y * 2.0) * 0.1) * far;
	VERTEX.y += (sin(w * 0.8 + 1.0) * 0.05 - 0.22 * far) * far;
	NORMAL = normalize(vec3(cos(w) * 0.6 * far, 0.0, 1.0));
}

void fragment() {
	ALBEDO = texture(tex, UV).rgb;
	ROUGHNESS = 0.95;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
