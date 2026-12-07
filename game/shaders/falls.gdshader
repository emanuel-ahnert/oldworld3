// A little waterfall where a river drops into its lake (Terrain._build_fall): streaks of white
// water running down the sheet (UV.y: 0 at the lip, 1 at the lake), thinning towards its foot;
// COLOR.r = 1 marks the foam that churns on the lake round its foot.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 water : source_color = vec4(0.42, 0.6, 0.62, 1.0);

void fragment() {
	if (COLOR.r > 0.5) {
		// The foam: patches drifting out from the foot, fading at the edge of the patch.
		float r = length(UV - 0.5) * 2.0;
		float f = texture(noise, UV * 2.2 + vec2(0.0, -TIME * 0.12)).r;
		f = smoothstep(0.42, 0.52, f + 0.3 * (1.0 - r));
		ALBEDO = vec3(0.93, 0.96, 0.96);
		ROUGHNESS = 0.6;
		ALPHA = f * (1.0 - smoothstep(0.45, 1.0, r)) * 0.95;
	} else {
		float s = texture(noise, vec2(UV.x * 3.0, UV.y * 0.6 - TIME * 0.9)).r;
		float s2 = texture(noise, vec2(UV.x * 7.0 + 0.3, UV.y * 1.2 - TIME * 1.4)).r;
		float white = max(smoothstep(0.2, 0.5, s * 0.6 + s2 * 0.6 + UV.y * 0.4), 0.6);   // (mostly white: tumbling)
		ALBEDO = mix(water.rgb, vec3(0.94, 0.97, 0.97), white);
		ROUGHNESS = mix(0.1, 0.5, white);
		SPECULAR = 0.6;
		// Clear at the lip (the river runs over it), its edges ragged.
		float edge = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
		ALPHA = clamp(mix(0.6, 1.0, white) * smoothstep(0.0, 0.12, UV.y) * edge, 0.0, 1.0);
	}
}
