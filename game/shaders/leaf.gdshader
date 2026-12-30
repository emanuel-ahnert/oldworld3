// Tree and bush leaves (tools/pipeline/tree.py cards; scatter.gd puts this on the leaf surface):
// one double-sided card per sprig. Godot turns a card's normal around on its back side, which
// lit the crown dark from behind; the cards' normals are bent out of the crown (it shades like
// one volume), so both sides keep them. Alpha clip, tint, and the near-camera dither (a camera
// pushed into a crown sees through it) as the standard material had them. The wind
// (shaders/wind): the tree bends as its bark does (shaders/bark), the leaves flutter.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/wind.gdshaderinc"
#include "res://shaders/far_fade.gdshaderinc"

global uniform float tree_detail;            // 1 on High (GameMenu.apply_quality)
uniform float glow = 0.0;                    // how much sun comes through the leaves (High)
uniform float fine = 0.0;                    // 1: small leaves (tree.py "fine"): sprays seen edge-on go, crowns stay ragged far off
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness = 0.85;
uniform vec2 near_fade = vec2(0.6, 2.4);     // gone within x m, solid from y m
uniform float snow = 0.0;                    // snow lying on the upward-facing sprigs (0..1)
uniform vec4 wind_box = vec4(0.0);           // the model's foot (x, y, z) and height (0: no wind)
uniform float wind_amount = 1.0;             // how much it gives (stiff kinds less)

varying flat float far;                      // 1: near enough, 0: out of view (far_fade)

void vertex() {
	far = far_seen(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (wind_box.w > 0.0) {
		vec3 root = (MODEL_MATRIX * vec4(wind_box.xyz, 1.0)).xyz;
		float height = wind_box.w * length(MODEL_MATRIX[1].xyz);
		float h = clamp((VERTEX.y - wind_box.y) / wind_box.w, 0.0, 1.5);
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 off = wind_bend(root, h, height, wind_time) + wind_branch(wp, root, height, wind_time) + wind_flutter(wp, root, h, height, wind_time);
		VERTEX += wind_to_model(MODEL_MATRIX, off * wind_amount);
	}
	if (far <= 0.0) {
		VERTEX = vec3(0.0);             // (out of view: nothing of it to draw)
	}
}

void fragment() {
	vec4 c = texture(albedo_tex, UV, -0.5 * fine);
	float fade = min(smoothstep(near_fade.x, near_fade.y, -VERTEX.z), far);
	if (fine > 0.0) {
		// A card seen from its edge smears its leaves into one long spike: gone before that.
		vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		fade = min(fade, smoothstep(0.10, 0.30, abs(dot(flat_n, VIEW))));
	}
	// Ordered dither (4x4 Bayer) by screen pixel, as the standard material's pixel dither.
	ivec2 q = ivec2(FRAGCOORD.xy) % 4;
	int i = q.x + q.y * 4;
	float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	if (fade < (bayer[i] + 0.5) / 16.0) {
		discard;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;               // the card's own (bent) normal on its back as well
	}
	ALBEDO = c.rgb * tint.rgb;
	if (snow > 0.0) {
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		// Snow on the tops of the tiers; a little patchy by the sprig's own brightness.
		float lie = smoothstep(-0.05, 0.5, wn.y + (c.g - 0.2) * 0.8) * snow;
		ALBEDO = mix(ALBEDO, vec3(0.88, 0.92, 0.97), lie);
	}
	// (coverage kept at a distance: the mipmaps average thin sprigs below the clip and the cards
	// thinned out to nothing far off; the alpha raised by the mip level the texture is read at)
	vec2 tx = UV * vec2(textureSize(albedo_tex, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(tx), dFdx(tx)), dot(dFdy(tx), dFdy(tx)))));
	ALPHA = c.a * (1.0 + lod * mix(0.3, 0.13, fine));
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = roughness;
	SPECULAR = 0.3;
	BACKLIGHT = c.rgb * vec3(1.15, 1.25, 0.55) * glow * tree_detail;      // (the sun behind a leaf: brighter, yellower)
}
