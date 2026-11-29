shader_type spatial;
// Spirits (frost wisps, ember and wind spirits): a see-through body of light. The middle faint,
// the rim glowing in the element's colour, the lower part trailing away, a slow waver and a
// flicker. (They were solid painted models.)
render_mode blend_mix, depth_draw_always, cull_back, specular_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform bool has_tex = false;
uniform vec3 glow : source_color = vec3(0.5, 0.8, 1.0);
uniform float core_alpha = 0.3;
uniform float bottom = 0.0;          // the mesh's lowest point (local y)
uniform float height = 2.0;          // and its height

varying vec3 lp;

void vertex() {
	lp = VERTEX;
	float t = TIME * 1.6;
	float k = clamp((VERTEX.y - bottom) / height, 0.0, 1.0);
	float sway = (1.0 - k) * 0.08 + 0.02;      // the tail wavers more than the head
	VERTEX.x += sin(VERTEX.y * 3.0 / height + t) * sway * height;
	VERTEX.z += cos(VERTEX.y * 2.6 / height + t * 1.2) * sway * height;
}

void fragment() {
	vec3 base = has_tex ? texture(albedo_tex, UV).rgb : glow;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float k = (lp.y - bottom) / height;
	float fade = smoothstep(0.0, 0.4, k);
	float flick = 0.85 + 0.15 * sin(TIME * 5.0 + lp.y * 6.0 / height);
	ALBEDO = mix(base, glow, 0.4) * 0.5;
	EMISSION = glow * (0.3 + fres * 1.5) * flick;
	ALPHA = clamp((core_alpha + fres * 0.6) * fade, 0.0, 0.85);
}
