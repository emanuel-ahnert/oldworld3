// The deserts' air over the whole screen (world/weather.gd: a quad on the camera): in a
// sandstorm, streaks of sand blowing through the air (a field fixed in the world, marched
// along the view ray up to what it hits), and on hot days a mirage, the far ground at the
// horizon wavering pale like the sky. Blended over the scene (it doesn't read the screen: that copy is made before the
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
		// The mirage: just under the horizon, far off, the ground wavers pale as the sky.
		float band = 1.0 - smoothstep(0.0, 0.045, abs(dir.y + 0.012));
		float far = smoothstep(70.0, 160.0, dist);
		float w = texture(noise_tex, vec2(az * 6.0 + TIME * 0.05, dir.y * 60.0 - TIME * 0.6)).r;
		float m = heat * band * far * smoothstep(0.35, 0.75, w) * 0.6;
		c = mix(c, horizon * 1.08, m / max(a + m, 0.001));
		a = max(a, m);
	}
	ALBEDO = c;
	ALPHA = a;
}
