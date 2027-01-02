// Castle and town walls, laid stone by stone (StoneKit's masonry): every stone its own size, colour
// and piece of hewn surface, worn round at the edges, so no wall repeats itself. The tops of the
// walls and the steps are the same stone, cut flatter and laid along their edges. UV is in metres;
// UV2: x 0 a wall in courses, else a single course x m broad (a step, a coping, an arch's stone),
// y its length + 100 * its own number.
// With `yard`: cobbles, no two alike, with trodden earth and grass where nobody mends them.
shader_type spatial;
render_mode cull_back;

uniform sampler2D hewn : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hewn_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 stone_a : source_color = vec3(0.5, 0.47, 0.4);
uniform vec3 stone_b : source_color = vec3(0.42, 0.42, 0.41);
uniform vec3 stone_c : source_color = vec3(0.58, 0.53, 0.43);
uniform vec3 stone_d : source_color = vec3(0.36, 0.38, 0.42);
uniform vec3 mortar_col : source_color = vec3(0.34, 0.31, 0.26);
uniform vec2 block = vec2(0.72, 0.36);     // m: a stone's usual length and height
uniform float rough_laid = 1.0;            // 0 squared blocks .. 1 field stones
uniform float weather = 0.5;               // streaks, damp, lichen
uniform vec3 green : source_color = vec3(0.27, 0.32, 0.15);
uniform bool yard = false;
uniform vec3 earth : source_color = vec3(0.34, 0.27, 0.19);

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

uvec3 pcg(uvec3 v) {
	v = v * uvec3(1664525u) + uvec3(1013904223u);
	v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
	v ^= v >> uvec3(16u);
	v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
	return v;
}

vec3 h3(ivec3 p) {
	return vec3(pcg(uvec3(p + ivec3(40000))) & uvec3(0xffffffu)) / 16777215.0;
}

float noise(vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h3(ivec3(i, 7)).x, h3(ivec3(i + ivec2(1, 0), 7)).x, f.x), mix(h3(ivec3(i + ivec2(0, 1), 7)).x, h3(ivec3(i + ivec2(1, 1), 7)).x, f.x), f.y);
}

// The cell of a row of uneven joints that x lies in: its number, where it starts and ends.
vec3 joints(float x, float wide, float uneven, int row, int salt) {
	float q = x / wide;
	int i = int(floor(q));
	float a = float(i) + uneven * (h3(ivec3(i, row, salt)).x - 0.5);
	float b = float(i + 1) + uneven * (h3(ivec3(i + 1, row, salt)).x - 0.5);
	if (q < a) {
		i -= 1;
		b = a;
		a = float(i) + uneven * (h3(ivec3(i, row, salt)).x - 0.5);
	} else if (q >= b) {
		i += 1;
		a = b;
		b = float(i + 1) + uneven * (h3(ivec3(i + 1, row, salt)).x - 0.5);
	}
	return vec3(float(i), a * wide, b * wide);
}

void fragment() {
	vec2 uv = UV;
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	float px = max(length(dx), length(dy));           // m a pixel covers
	float fine = 1.0 - smoothstep(0.1, 0.4, px);      // (far off: the stones run together)
	float level = smoothstep(0.75, 0.95, wnormal.y);
	float rough = rough_laid * (1.0 - 0.75 * level);
	float soft = noise(wpos.xz * 0.23 + wpos.y * 0.31);
	vec3 id;                  // the stone's own random numbers
	vec3 id2;
	vec2 away;                // from the stone's nearest edge toward its middle
	float inside;             // m from its edge
	float bevel;
	float gap;
	if (yard) {
		// Cobbles: the nearest two middles of a shaken grid, its rows bent.
		vec2 p = uv + 0.35 * vec2(noise(uv * 0.35), noise(uv * 0.35 + 31.0));
		float size = 0.235;
		vec2 q = p / size;
		q.x += 0.5 * mod(floor(q.y), 2.0);
		ivec2 c = ivec2(floor(q));
		vec2 near = vec2(0.0);
		float d1 = 9.0;
		ivec2 who = c;
		vec2 at[9];
		for (int k = 0; k < 9; k++) {
			ivec2 g = c + ivec2(k % 3 - 1, k / 3 - 1);
			vec3 r = h3(ivec3(g, 3));
			at[k] = vec2(g) + 0.5 + (r.xy - 0.5) * 0.62;
			float d = distance(q, at[k]);
			if (d < d1) {
				d1 = d;
				near = at[k];
				who = g;
			}
		}
		float edge = 9.0;
		float sum = 0.0;
		vec2 e_dir = vec2(1.0, 0.0);
		for (int k = 0; k < 9; k++) {
			vec2 to = at[k] - near;
			if (dot(to, to) > 0.0001) {
				float e = dot((near + at[k]) * 0.5 - q, normalize(to));
				sum += exp(-e * 13.0);
				if (e < edge) {
					edge = e;
					e_dir = -normalize(to);
				}
			}
		}
		id = h3(ivec3(who, 11));
		id2 = h3(ivec3(who, 12));
		inside = -log(sum) / 13.0 * size;        // (its corners rounded)
		away = e_dir;
		bevel = 0.07;
		gap = 0.004 + 0.008 * id2.x;
	} else {
		vec2 lo;
		vec2 hi;
		ivec3 key;
		if (UV2.x > 0.01) {
			// One course: its stones along its length, the joints at its ends.
			float len = mod(UV2.y, 100.0);
			int own = int(floor(UV2.y / 100.0));
			float n = max(1.0, round(len / (block.x * 0.95)));
			float w = len / n;
			float i = clamp(floor(uv.x / w), 0.0, n - 1.0);
			float a = i < 0.5 ? 0.0 : (i + 0.4 * (h3(ivec3(int(i), own, 5)).x - 0.5)) * w;
			float b = i > n - 1.5 ? len : (i + 1.0 + 0.4 * (h3(ivec3(int(i) + 1, own, 5)).x - 0.5)) * w;
			if (uv.x < a) {
				b = a;
				i -= 1.0;
				a = i < 0.5 ? 0.0 : (i + 0.4 * (h3(ivec3(int(i), own, 5)).x - 0.5)) * w;
			} else if (uv.x > b) {
				a = b;
				i += 1.0;
				b = i > n - 1.5 ? len : (i + 1.0 + 0.4 * (h3(ivec3(int(i) + 1, own, 5)).x - 0.5)) * w;
			}
			lo = vec2(a, 0.0);
			hi = vec2(b, UV2.x);
			key = ivec3(int(i), own, 21);
			rough *= 0.3;
		} else {
			// In courses, each its own height, its stones each their own length; here and there two
			// small ones in the place of a big one.
			uv += rough * 0.05 * (vec2(noise(uv * 2.6), noise(uv * 2.6 + 17.0)) - 0.5) * 2.0;
			vec3 r = joints(uv.y, block.y, 0.35 + 0.4 * rough, 0, 1);
			int row = int(r.x);
			float wide = block.x * mix(0.75, 1.35, h3(ivec3(row, 0, 2)).x);
			vec3 s = joints(uv.x + h3(ivec3(row, 1, 2)).y * 3.0, wide, 0.5 + 0.35 * rough, row, 3);
			float shift = h3(ivec3(row, 1, 2)).y * 3.0;
			lo = vec2(s.y - shift, r.y);
			hi = vec2(s.z - shift, r.z);
			key = ivec3(int(s.x), row, 22);
			vec3 cut = h3(ivec3(int(s.x), row, 23));
			if (cut.x < 0.1 + 0.3 * rough && hi.y - lo.y > block.y * 0.8) {
				float m = mix(lo.y, hi.y, 0.35 + 0.3 * cut.y);
				if (uv.y < m) {
					hi.y = m;
				} else {
					lo.y = m;
					key.z = 24;
				}
			} else if (cut.x > 1.0 - 0.2 * rough && hi.x - lo.x > block.x * 0.7) {
				float m = mix(lo.x, hi.x, 0.35 + 0.3 * cut.y);
				if (uv.x < m) {
					hi.x = m;
				} else {
					lo.x = m;
					key.z = 25;
				}
			}
		}
		id = h3(key);
		id2 = h3(key + ivec3(0, 0, 100));
		// (each corner worn round)
		vec2 mid = (lo + hi) * 0.5;
		vec2 hs = (hi - lo) * 0.5;
		float round_ = min(min(hs.x, hs.y) * 0.9, 0.025 + rough * (0.05 + 0.1 * id2.x));
		vec2 q = uv - mid;
		vec2 e = abs(q) - hs + round_;
		float d = length(max(e, 0.0)) + min(max(e.x, e.y), 0.0) - round_;
		inside = -d + rough * 0.012 * (noise(uv * 14.0) - 0.5);
		away = e.x > 0.0 && e.y > 0.0 ? -normalize(e) * sign(q) : (e.x > e.y ? vec2(-sign(q.x), 0.0) : vec2(0.0, -sign(q.y)));
		bevel = mix(0.022, 0.06, rough);
		gap = mix(0.006, 0.016, rough);
	}
	float stone = smoothstep(gap - px * 0.5, gap + 0.008 + px * 0.5, inside);
	stone = mix(0.86, stone, fine);
	// Its surface: a piece of hewn stone of its own, turned over or not.
	vec2 turn = vec2(id.y < 0.5 ? -1.0 : 1.0, id.z < 0.5 ? -1.0 : 1.0);
	vec2 tuv = (UV * turn) / 1.7 + id2.xy * 7.0;
	vec3 skin = textureGrad(hewn, tuv, dx * turn / 1.7, dy * turn / 1.7).rgb;
	vec2 bump = textureGrad(hewn_n, tuv, dx * turn / 1.7, dy * turn / 1.7).xy * 2.0 - 1.0;
	bump *= turn * vec2(1.0, -1.0);
	vec3 col = id.x < 0.4 ? mix(stone_a, stone_b, id2.z) : (id.x < 0.75 ? mix(stone_a, stone_c, id2.z) : mix(stone_b, stone_d, id2.z));
	vec3 mean = (stone_a * 2.0 + stone_b + stone_c) * 0.25;
	col = mix(mean, col, 0.35 + 0.65 * fine) * mix(1.0, 0.76 + 0.44 * id.y, 0.3 + 0.7 * fine);
	col *= skin * 1.62;
	// Darker toward the joint.
	col *= mix(1.0, 0.72 + 0.28 * smoothstep(gap, gap + bevel, inside), fine);
	vec3 mortar = mortar_col * (0.75 + 0.5 * noise(UV * 22.0));
	float grow = 0.0;         // moss and grass in the joints
	if (yard) {
		// Where the yard isn't mended: cobbles sunk in trodden earth, grass between them.
		float worn = noise(UV * 0.16 + 5.0) * 0.6 + noise(UV * 0.47) * 0.28 + noise(UV * 1.9) * 0.12;
		float bare = smoothstep(0.56, 0.7, worn + 0.1 * (id.z - 0.5));
		float damp = smoothstep(0.55, 0.8, noise(UV * 0.21 + 40.0));
		mortar = mix(earth * (0.7 + 0.5 * noise(UV * 9.0)), green * 0.8, smoothstep(0.5, 0.75, noise(UV * 0.3 + 90.0)) * 0.8);
		col *= 1.0 - 0.3 * damp;
		vec3 ground_ = earth * (0.72 + 0.35 * noise(UV * 3.1) + 0.25 * noise(UV * 17.0));
		ground_ = mix(ground_, green * (0.7 + 0.6 * noise(UV * 26.0)), smoothstep(0.52, 0.72, noise(UV * 0.9 + 12.0)) * 0.75);
		stone *= 1.0 - bare;
		mortar = mix(mortar, ground_, bare);
		ROUGHNESS = mix(0.95, 0.72, damp * (1.0 - bare));
	} else {
		// Rain run down from the top, damp patches, lichen; moss in the joints low down.
		float side = wpos.x * 0.9 + wpos.z * 1.1;
		float run = smoothstep(0.5, 0.85, noise(vec2(side * 1.7, wpos.y * 0.13)) * 0.65 + noise(vec2(side * 5.3, wpos.y * 0.3)) * 0.35) * (1.0 - level);
		col *= 1.0 - weather * (0.5 * run + 0.38 * soft);
		mortar *= 1.0 - weather * 0.4 * run;
		float spots = smoothstep(0.72, 0.8, noise(UV * 7.0) * 0.5 + noise(UV * 19.0) * 0.2 + soft * 0.45);
		col = mix(col, vec3(0.5, 0.5, 0.38), spots * weather * 0.5 * fine);
		grow = smoothstep(0.55, 0.8, soft * 0.6 + noise(UV * 1.3) * 0.5) * weather;
		mortar = mix(mortar, green * 0.6, grow);
		col = mix(col, green * (0.5 + 0.6 * skin.r), grow * 0.35);
		ROUGHNESS = 0.95;
	}
	ALBEDO = mix(mortar, col, stone) * COLOR.rgb;
	SPECULAR = 0.25;
	// The stones stand out of their joints (no tangents in the mesh: from the metres themselves).
	vec3 vx = dFdx(VERTEX);
	vec3 vy = dFdy(VERTEX);
	float det = dx.x * dy.y - dx.y * dy.x;
	if (abs(det) > 1e-12) {
		vec3 t = normalize((vx * dy.y - vy * dx.y) * sign(det));
		vec3 b = normalize((vy * dx.x - vx * dy.x) * sign(det));
		float slope = (1.0 - smoothstep(gap, gap + bevel, inside)) * step(gap * 0.5, inside) * mix(0.55, 0.9, rough);
		vec2 tilt = (id2.xy - 0.5) * 0.16 * (0.3 + rough);
		vec2 g = -away * slope + bump * 0.8 * (yard ? 0.5 : 1.0) + tilt;
		NORMAL = normalize(NORMAL + (t * g.x + b * g.y) * fine * stone);
	}
}
