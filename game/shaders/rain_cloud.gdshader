// The rain dance's cloud (combat/rain_dance_fx.gd): a MultiMesh of soft puffs turned to the
// camera, ragged with drifting noise, dark underneath and a little lighter toward the top.
// INSTANCE_CUSTOM: a random number, the puff's distance from the middle (0..1).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float grown = 0.0;               // 0..1: how far it has gathered (from the middle out)
uniform float light = 1.0;               // day, dusk, night
uniform float flash = 0.0;               // lightning inside it
uniform vec3 dark : source_color = vec3(0.13, 0.145, 0.175);
uniform vec3 pale : source_color = vec3(0.36, 0.385, 0.43);

varying vec4 rnd;
varying float show;

void vertex() {
	rnd = INSTANCE_CUSTOM;
	show = smoothstep(rnd.y * 0.75, rnd.y * 0.75 + 0.25, grown);
	vec3 c = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz) * mix(0.55, 1.0, show);
	VERTEX = c + vec3(VERTEX.x, VERTEX.y * 0.72, 0.0) * size;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	vec2 at = UV * 0.32 + rnd.xz * 7.0;
	float n = texture(noise_tex, at + vec2(TIME * 0.006, 0.0)).r * 0.65 + texture(noise_tex, at * 2.7 - vec2(TIME * 0.011, 0.0)).r * 0.35;
	float body = smoothstep(1.0, 0.25, r + (n - 0.5) * 0.9);
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
	float soft = clamp((VERTEX.z - vp.z / vp.w) / 2.5, 0.0, 1.0);
	float near = smoothstep(1.0, 6.0, -VERTEX.z);      // (never a grey wall right at the camera)
	float top = clamp(0.5 - q.y * 0.5 + (n - 0.5) * 1.1, 0.0, 1.0);
	ALBEDO = mix(dark, pale, top * top) * light + vec3(0.55, 0.62, 0.8) * flash * (0.4 + n);
	ALPHA = body * soft * near * show * 0.92;
}
