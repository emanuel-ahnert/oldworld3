// The procedural trees' bark (tools/pipeline/tree.py; scatter.gd puts this on the bark
// surface): the bark texture tinted, dithered out close to the camera (as the leaves:
// shaders/leaf), bending in the wind with the leaves (shaders/wind), darker and glossier wet
// with rain (world/weather.gd). The finer barks (tree.py "fine") have their height in alpha: relief of it,
// moss at the foot, on High (tree_detail).
shader_type spatial;

#include "res://shaders/wind.gdshaderinc"
#include "res://shaders/far_fade.gdshaderinc"

global uniform float rain_wet;
global uniform float tree_detail;            // 1 on High (GameMenu.apply_quality)
uniform float relief = 0.0;                  // m from the deepest crack to the ridges (0: no height in alpha)
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness = 0.95;
uniform vec2 near_fade = vec2(0.6, 2.4);     // gone within x m, solid from y m
uniform vec4 wind_box = vec4(0.0);           // the model's foot (x, y, z) and height (0: no wind)
uniform float wind_amount = 1.0;

varying float up_m;                          // m over the tree's foot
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
	up_m = (VERTEX.y - wind_box.y) * length(MODEL_MATRIX[1].xyz);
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
	vec4 tex = texture(albedo_tex, UV);
	vec3 c = tex.rgb * tint.rgb;
	if (relief > 0.0 && tree_detail > 0.0) {
		// The surface tilted by the height's change over the screen (no tangents needed).
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec3 rx = cross(py, NORMAL);
		vec3 ry = cross(NORMAL, px);
		float det = dot(px, rx);
		vec3 grad = sign(det) * (dFdx(tex.a) * rx + dFdy(tex.a) * ry) * relief * tree_detail;
		NORMAL = normalize(abs(det) * NORMAL - grad);
		AO = mix(1.0, smoothstep(0.0, 0.6, tex.a), 0.6);
		// Moss climbing from the foot, in the hollows first.
		float moss = smoothstep(1.3, 0.0, up_m + tex.a * 0.9) * 0.6;
		c = mix(c, vec3(0.13, 0.17, 0.055) * (0.6 + 0.7 * tex.a), moss);
	}
	float wet = smoothstep(0.0, 0.6, rain_wet);
	ALBEDO = mix(c, c * 0.62, wet);
	ROUGHNESS = mix(roughness, 0.45, wet);
	SPECULAR = 0.3;
}
