// Rain over the whole screen (world/weather.gd: a quad on the camera, like shaders/sandstorm):
// grey veils of rain drifting through the air with the wind, a field fixed in the world,
// marched along the view ray up to what it hits (the falling drops are particles). Blended
// over the scene, not reading the screen (the water would vanish under it).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix, fog_disabled, shadows_disabled;

#include "res://shaders/wind.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float rain = 0.0;
uniform vec3 tint : source_color = vec3(0.4, 0.43, 0.48);
uniform float light = 1.0;                // day, dusk, night
uniform float fall = 10.0;                // m/s the drops (flakes) fall: the veils slant with the wind

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

void fragment() {
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
	vp.xyz /= vp.w;
	float dist = -vp.z;
	vec3 dir = normalize((INV_VIEW_MATRIX * vec4(vp.xyz, 0.0)).xyz);
	vec3 col = vec3(0.0);
	float a = 0.0;
	if (rain > 0.001) {
		// (from a few metres out: the rain right by the camera is the particles' alone; fine
		// streaks marched here made bands and a grid on the ground)
		float prev = 4.0;
		for (int k = 0; k < 7; k++) {
			float d = 4.0 * pow(1.6, float(k + 1));           // m: 6 .. 107
			float seg = min(d, dist) - prev;
			if (seg <= 0.0) {
				break;
			}
			vec3 p = CAMERA_POSITION_WORLD + dir * (prev + seg * 0.5);
			// (veils: denser rain carried through by the wind, slanted as its drops fall)
			vec2 v = p.xz - wind_shift - wind_dir * p.y * min(wind_speed * 0.9 / fall, 2.0);
			float veil = texture(noise_tex, v * 0.008 + vec2(0.71, 0.13)).r;
			float fine = texture(noise_tex, v * 0.03 + vec2(0.23, 0.57)).r;
			float dens = 0.3 + 1.2 * smoothstep(0.35, 0.75, veil) * (0.6 + 0.8 * fine);
			float t = 1.0 - exp(-dens * rain * 0.012 * seg);
			col += (1.0 - a) * t * tint * mix(0.9, 1.1, fine);
			a += (1.0 - a) * t;
			prev = d;
		}
		col = col / max(a, 0.0001) * light;
		a = min(a, 0.4);
	}
	ALBEDO = col;
	ALPHA = a;
}
