// Generated plants that give in the wind (scatter.gd SWAY: the palms, the dry bushes): their
// glTF material as the standard one had it (color, metallic-roughness texture, the near-camera
// dither), bending in the wind (shaders/wind) as the procedural trees do, the top (a palm's
// fronds) fluttering.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/wind.gdshaderinc"
#include "res://shaders/far_fade.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D mr_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float metallic = 0.0;
uniform float roughness = 0.85;
uniform vec2 near_fade = vec2(0.6, 2.4);
uniform vec4 wind_box = vec4(0.0);           // the model's foot (x, y, z) and height (0: no wind)
uniform float wind_amount = 1.0;
uniform float flutter = 1.0;                 // how much the top shivers (fronds, twigs)

varying flat float far;                      // 1: near enough, 0: out of view (far_fade)

void vertex() {
	far = far_seen(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (wind_box.w > 0.0) {
		vec3 root = (MODEL_MATRIX * vec4(wind_box.xyz, 1.0)).xyz;
		float height = wind_box.w * length(MODEL_MATRIX[1].xyz);
		float h = clamp((VERTEX.y - wind_box.y) / wind_box.w, 0.0, 1.5);
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 off = wind_bend(root, h, height, wind_time) + wind_flutter(wp, root, h, height, wind_time) * flutter * h * h;
		VERTEX += wind_to_model(MODEL_MATRIX, off * wind_amount);
	}
	if (far <= 0.0) {
		VERTEX = vec3(0.0);             // (out of view: nothing of it to draw)
	}
}

void fragment() {
	float fade = min(smoothstep(near_fade.x, near_fade.y, -VERTEX.z), far);
	ivec2 q = ivec2(FRAGCOORD.xy) % 4;
	int i = q.x + q.y * 4;
	float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	if (fade < (bayer[i] + 0.5) / 16.0) {
		discard;
	}
	vec4 mr = texture(mr_tex, UV);
	ALBEDO = texture(albedo_tex, UV).rgb * tint.rgb;
	METALLIC = metallic * mr.b;
	ROUGHNESS = roughness * mr.g;
}
