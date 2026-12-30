// The procedural trees' bark (tools/pipeline/tree.py; scatter.gd puts this on the bark
// surface): the bark texture tinted, dithered out close to the camera (as the leaves:
// shaders/leaf), bending in the wind with the leaves (shaders/wind), darker and glossier wet
// with rain (world/weather.gd).
shader_type spatial;

#include "res://shaders/wind.gdshaderinc"
#include "res://shaders/far_fade.gdshaderinc"

global uniform float rain_wet;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness = 0.95;
uniform vec2 near_fade = vec2(0.6, 2.4);     // gone within x m, solid from y m
uniform vec4 wind_box = vec4(0.0);           // the model's foot (x, y, z) and height (0: no wind)
uniform float wind_amount = 1.0;

varying flat float far;                      // 1: near enough, 0: out of view (far_fade)

void vertex() {
	far = far_seen(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (wind_box.w > 0.0) {
		vec3 root = (MODEL_MATRIX * vec4(wind_box.xyz, 1.0)).xyz;
		float height = wind_box.w * length(MODEL_MATRIX[1].xyz);
		float h = clamp((VERTEX.y - wind_box.y) / wind_box.w, 0.0, 1.5);
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 off = wind_bend(root, h, height, wind_time) + wind_branch(wp, root, height, wind_time);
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
	vec3 c = texture(albedo_tex, UV).rgb * tint.rgb;
	float wet = smoothstep(0.0, 0.6, rain_wet);
	ALBEDO = mix(c, c * 0.62, wet);
	ROUGHNESS = mix(roughness, 0.45, wet);
	SPECULAR = 0.3;
}
