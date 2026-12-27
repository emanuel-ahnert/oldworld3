// Holy Seal's extra hit (SpellFx.holy_glint): a four-pointed glint of light facing the camera.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.45, 1.0);
uniform float size = 1.0;            // m across
uniform float pull = 0.0;            // m drawn nearer to the camera (a glint on a body, not in it)
uniform float strength = 1.0;        // 0..1 fade
uniform float turn = 0.0;            // rad (the glint)

void vertex() {
	vec3 c = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	c *= 1.0 - min(pull / max(length(c), 0.01), 0.5);
	POSITION = PROJECTION_MATRIX * vec4(c + vec3(VERTEX.xy * size, 0.0), 1.0);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float r = length(p);
	float cs = cos(turn), sn = sin(turn);
	p = mat2(vec2(cs, sn), vec2(-sn, cs)) * p;
	vec2 a = sqrt(abs(p));
	vec2 b = sqrt(abs(vec2(p.x + p.y, p.x - p.y)) * 1.1);
	float v = smoothstep(0.0, 0.45, 1.0 - a.x - a.y) * 1.3 + smoothstep(0.0, 0.5, 1.0 - b.x - b.y) * 0.6;
	v += 0.35 * smoothstep(0.6, 0.0, r);
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(v - 0.9, 0.0, 0.6)) * 1.5;
	ALPHA = clamp(v, 0.0, 1.0) * strength;
}
