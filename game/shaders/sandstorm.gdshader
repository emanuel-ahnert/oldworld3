// The deserts' air over the whole screen (world/weather.gd: a quad on the camera): in a
// sandstorm, streaks of sand blowing through the air (a field fixed in the world, marched
// along the view ray up to what it hits), and on hot days a mirage, a pool of sky on the far
// ground and the air shimmering over it. Blended over the scene (it doesn't read the screen: that copy is made before the
// transparent pass, the water would have vanished under it).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float storm = 0.0;
uniform float heat = 0.0;                 // the burning sun (0 at night, under a storm)
uniform vec3 sand : source_color = vec3(0.8, 0.64, 0.44);
uniform vec3 horizon : source_color = vec3(0.9, 0.85, 0.75);   // the sky at the horizon (the mirage)
uniform float light = 1.0;                // how lit the sand in the air is (day, dusk, night)
uniform vec2 wind = vec2(1.0, 0.0);       // the wind's way (x, z; held while the storm blows)
uniform float travel = 0.0;               // m it has blown (Wind.travel, wrapped at 1000)

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

void fragment() {
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
	vp.xyz /= vp.w;
	float dist = -vp.z;
	vec3 dir = normalize((INV_VIEW_MATRIX * vec4(vp.xyz, 0.0)).xyz);
	// (round the camera, from the wind's way: the mirage's waver)
	float az = atan(dir.z, dir.x) - atan(wind.y, wind.x);
	vec3 c = vec3(0.0);
	float a = 0.0;
	if (storm > 0.001) {
		// March the view ray through a sand field fixed in the world (not sheets at set distances
		// from the camera: those moved with it, a texture on the lens). Near streaks sweep past
		// fast, far ones slowly, walls of denser sand roll through; front to back, up to what
		// the ray hits.
		vec2 perp = vec2(-wind.y, wind.x);
		float ground = CAMERA_POSITION_WORLD.y - 5.0;
		vec3 col = vec3(0.0);
		float prev = 0.0;
		for (int k = 0; k < 11; k++) {
			float d = 1.0 * pow(1.47, float(k + 1));          // m: 1.5 .. 69
			float seg = min(d, dist) - prev;
			if (seg <= 0.0) {
				break;
			}
			vec3 p = CAMERA_POSITION_WORLD + dir * (prev + seg * 0.5);
			float along = dot(p.xz, wind) - travel;          // blown along at the wind's speed
			float side = dot(p.xz, perp);
			float n1 = texture(noise_tex, vec2(along * 0.03, side * 0.16 + p.y * 0.3)).r;
			float n2 = texture(noise_tex, vec2(along * 0.08, side * 0.55 + p.y * 0.8) + vec2(0.37, 0.61)).r;
			float wall = texture(noise_tex, vec2(along * 0.005, side * 0.004) + vec2(0.71, 0.13)).r;
			float dens = smoothstep(0.4, 0.85, n1) * 0.75 + smoothstep(0.5, 0.9, n2) * 0.5;
			dens *= 0.35 + 1.3 * smoothstep(0.3, 0.72, wall);
			dens *= mix(1.0, 0.4, smoothstep(0.0, 9.0, p.y - ground));   // thicker low down
			float t = 1.0 - exp(-dens * storm * 0.07 * seg);
			// (a little light and shade in the sand: it reads as a volume, not a flat tint)
			col += (1.0 - a) * t * sand * mix(0.8, 1.12, n2);
			a += (1.0 - a) * t;
			prev = d;
		}
		c = col / max(a, 0.0001) * light;
		a = min(a, 0.8);
	}
	if (heat > 0.001) {
		// The mirage, far off on hot days. A pool of sky lies on the ground just under the
		// horizon, its rim rising and falling slowly along it; over it and the hills' feet the
		// air shimmers, thin pale streaks lying flat, wavering sideways and drifting up slowly.
		float far = smoothstep(80.0, 220.0, dist);
		float h = dir.y + 0.006;                              // the line the mirage hugs
		float rim = (texture(noise_tex, vec2(az * 1.2 + TIME * 0.02, TIME * 0.04)).r - 0.5) * 0.03;
		float pool = smoothstep(-0.024 + rim, -0.008, h) * (1.0 - smoothstep(-0.004, 0.008, h));
		// (in pools along the horizon, not one stripe: they open and close slowly)
		pool *= smoothstep(0.42, 0.62, texture(noise_tex, vec2(az * 0.7 + 0.21, TIME * 0.015)).r);
		float ys = dir.y * 28.0 - TIME * 0.1;
		float xs = az * 0.9 + sin(dir.y * 900.0 + TIME * 2.3) * 0.012;
		float s = texture(noise_tex, vec2(xs, ys)).r * 0.65
				+ texture(noise_tex, vec2(xs * 2.1 + 0.3, ys * 1.9 - TIME * 0.06)).r * 0.35;
		float streak = smoothstep(0.5, 0.7, s) * (0.8 + 0.2 * sin(TIME * 5.0 + s * 20.0));
		float band = 1.0 - smoothstep(0.0, 0.05, abs(h + 0.01));
		float m = heat * far * max(pool * 0.4, band * streak * 0.25);
		c = mix(c, horizon * 1.06, m / max(a + m, 0.001));
		a = max(a, m);
	}
	ALBEDO = c;
	ALPHA = a;
}
