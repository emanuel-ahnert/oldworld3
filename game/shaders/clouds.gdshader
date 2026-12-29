// Clouds (day_night.gd): drawn on a dome around the camera, inside the far plane (behind the
// world, in front of the moon). They have thickness: each view ray is marched through a slab of
// air (heights 1 .. 1 + `thickness`, bent like the earth, so it sinks toward the horizon instead
// of lying overhead like a ceiling). In it a layered noise drifting with the wind (world/wind.gd)
// says how far the cloud bulges up and down at a spot (`coverage` per zone type). Lit from the
// sun or moon (`sun_dir`): bright rims and flanks (`light`), dark bellies (`shade`); thin streaks
// far above them; the far ones fade into the horizon (`horizon`).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_front, shadows_disabled, fog_disabled;

#include "res://shaders/wind.gdshaderinc"

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler3D billow_tex : filter_linear, repeat_enable;   // round lumps, in all three directions
uniform float coverage = 0.5;         // 0 none .. 1 overcast
uniform vec3 light : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 shade : source_color = vec3(0.62, 0.66, 0.74);
uniform vec3 horizon : source_color = vec3(0.7, 0.78, 0.86);
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.4);   // toward the light
uniform float scale = 0.44;           // the noise's scale (bigger: smaller clouds)
uniform float opacity = 0.95;
uniform float thickness = 0.6;        // of the slab (1 = its height over the ground)
uniform int steps = 10;               // through the slab (Low quality: fewer)

const float EARTH = 16.0;             // its radius (in the slab's heights: smaller bends more)

varying vec3 dir;

void vertex() {
	dir = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
}

// How far along the ray (its slope `y`) height `h` is reached.
float reach(float y, float h) {
	float b = EARTH * y;
	return sqrt(b * b + 2.0 * EARTH * h + h * h) - b;
}

// The big masses (0..1), without the texture's fine wisps (they run straight up through the slab
// and would show as streaks). Drifting with the wind: 1000 m of its shift is two whole turns of the
// texture, so its wrap doesn't show (the lumps' drift: whole turns too).
float masses(vec2 p, vec2 t, float lod) {
	return textureLod(noise_tex, p * 0.35 + t, max(lod - 2.2, 3.5)).r;
}

// The lumps on them: big ones, and small ones that go with the distance (`fine`; no flicker).
float lumps(vec3 p, vec2 t, float fine) {
	float big = texture(billow_tex, p * 0.8 + vec3(t.x, 0.0, t.y) * 1.5).r;
	if (fine < 0.02) {
		return big;
	}
	return mix(big, texture(billow_tex, p * 2.7 + vec3(t.x, 0.0, t.y) * 3.0 + 0.37).r, 0.34 * fine);
}

void fragment() {
	vec3 d = normalize(dir);
	if (d.y < 0.005 || coverage <= 0.001) {
		discard;
	}
	vec2 t = -wind_shift * 0.002;
	vec2 eye = CAMERA_POSITION_WORLD.xz * 0.0004;
	float edge = (1.0 - coverage) * 0.82 + 0.13;
	float s0 = reach(d.y, 1.0);
	float s1 = reach(d.y, 1.0 + thickness);
	// Low over the horizon the ray stays longer in the slab: more steps there, or every step shows
	// as a line across the clouds.
	int count = int(float(steps) * clamp((s1 - s0) / thickness * 0.8, 1.0, 2.6));
	float ds = (s1 - s0) / float(count);
	float lod = log2(max(s0 * 1.2 / max(d.y, 0.15), 1.0));
	float fine = 1.0 - smoothstep(0.06, 0.17, ds);     // (no lumps smaller than a step)
	// (each pixel starts a bit further in: no visible steps)
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec2 toward = sun_dir.xz / max(length(sun_dir), 0.001) * 0.22 * scale;
	float through = 1.0;                // what still shines through
	vec3 sum = vec3(0.0);
	for (int i = 0; i < count; i++) {
		float h = (float(i) + 0.25 + jitter * 0.5) / float(count);       // 0 the slab's bottom .. 1 its top
		vec2 p = d.xz * (s0 + (s1 - s0) * h) * scale + eye;
		float m = masses(p, t, lod);
		float n = m * 0.62 + lumps(vec3(p.x, h * thickness * scale, p.y), t, fine) * 0.38;
		// Thickest a third up: bellies hang down a little, the tops billow higher.
		float narrow = h < 0.35 ? (0.35 - h) * 0.55 : (h - 0.35) * 0.42;
		float dens = n - edge - narrow;
		if (dens > 0.0) {
			float a = 1.0 - exp(-smoothstep(0.0, 0.2, dens) * ds * 7.0);
			// How much cloud lies between here and the light.
			float before = masses(p + toward, t, lod) * 0.62 + (n - m * 0.62);
			float lit = clamp(0.62 + (n - before) * 4.0 + (h - 0.35) * 1.3 - dens * 1.8, 0.0, 1.0);
			sum += mix(shade, light, lit) * a * through;
			through *= 1.0 - a;
			if (through < 0.03) {
				break;
			}
		}
	}
	float a = 1.0 - through;
	vec3 c = a > 0.001 ? sum / a : light;
	// High above, thin streaks behind the clouds, drawn out along one way, drifting slower.
	vec2 q = d.xz * reach(d.y, 2.6) * scale * vec2(0.6, 0.33) + eye * 0.5;
	float streaks = textureLod(noise_tex, q + t * 0.5, max(lod - 2.0, 2.0)).r;
	float high = smoothstep(0.5, 0.95, streaks) * 0.3 * smoothstep(0.1, 0.4, coverage);
	c = mix(light, c, a / max(a + high * (1.0 - a), 0.001));
	a = a + high * (1.0 - a);
	// Into the horizon: in its color, and gone at the very edge.
	c = mix(horizon, c, smoothstep(0.0, 0.3, d.y) * 0.85 + 0.15);
	ALBEDO = c;
	ALPHA = a * opacity * smoothstep(0.01, 0.16, d.y);
}
