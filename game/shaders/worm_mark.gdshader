// Where the sandworm will strike (Sandworm._mark): the sand darkening and running in toward the
// middle of a circle, or along the line it will fall on.
//   UV.x  0 in the middle .. 1 at the edge, UV.y round it (0..1) or along it (m)
shader_type spatial;
render_mode depth_draw_never, cull_disabled, shadows_disabled;

uniform float progress = 0.0;       // 0 just begun .. 1 it strikes
uniform float alpha = 1.0;
uniform bool line = false;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

void fragment() {
	float r = UV.x;
	float run = TIME * (0.5 + progress);
	vec2 q = line ? vec2(UV.x * 0.4, UV.y * 0.16 - run * 0.2) : vec2(UV.y * 3.0 + (1.0 - r) * 0.7, r * 0.8 + run * 0.55);
	float n = texture(noise_tex, q).r;
	float streak = smoothstep(0.35, 0.7, n);
	float edge = smoothstep(0.8, 0.93, r) * (1.0 - smoothstep(0.95, 1.0, r));
	float hole = 1.0 - smoothstep(progress * 0.75 - 0.15, progress * 0.75 + 0.2, r);
	float inside = 1.0 - smoothstep(0.9, 1.0, r);
	ALBEDO = mix(vec3(0.34, 0.21, 0.10), vec3(0.10, 0.055, 0.03), hole);
	ALPHA = alpha * clamp(inside * (0.18 + 0.32 * streak * (0.4 + progress)) + hole * 0.55 * inside + edge * 0.6, 0.0, 0.92);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
