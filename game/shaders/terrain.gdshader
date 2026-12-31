// Terrain: grass, dirt (vertex color R: roads, plaza) and rock on steep slopes.
// Textures tile in world space; grass is sampled at two scales to hide the repetition.
shader_type spatial;

#include "res://shaders/waves.gdshaderinc"
#include "res://shaders/meadow.gdshaderinc"

uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tex_plain : source_color, filter_linear_mipmap, repeat_enable;   // the same texture, cheaper filtering (the second, blended read)
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Cliff faces (Terrain._rock_textures): ledges and massive rock, grey (0, 1) and the deserts' red (2, 3).
uniform sampler2DArray rock_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rock_kind = 0.0;      // this land's first layer in it
uniform sampler2D rock_top_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;  // rock seen from above
uniform float grass_tile = 2.2;   // meters per texture repeat (the grass textures hold 2x2 copies: small blades)
uniform float dirt_tile = 1.6;
uniform float road_relief = 0.0;   // m from alpha 0 to 1 where dirt_tex holds its height there (road_dirt.png); 0: it doesn't
uniform vec3 road_tint = vec3(0.66, 0.56, 0.44);           // per zone: roads and plaza (North: grey)
uniform float road_sat = 0.5;                              // how much of the dirt texture's color stays
// Roads paved with stones (the deserts: zone info "road_stones"): drawn here instead of the
// road texture, a texture's painted light and shade came out flat and smeared once it was turned
// and blended against repetition. x: on (0/1), y: a stone's size (m); road_stone_color: the
// stones' color against the ground's (sand) own.
uniform vec2 road_stones = vec2(0.0, 0.34);
uniform vec3 road_stone_color = vec3(1.04, 0.99, 0.92);
uniform float rock_k = 1.0;                             // 0: no rock however steep (the sandworm's heaps)
uniform vec3 rock_tint : source_color = vec3(1.0);        // per zone: warm, cool or purple rock
uniform vec4 rock_moss = vec4(0.33, 0.42, 0.18, 0.0);     // rgb: moss on rock facing up, a: how much
uniform vec4 grass_tint = vec4(1.0, 1.0, 1.0, 0.0);   // rgb: color the grass is pulled toward, a: how far
uniform float snow = 0.0;
// Variety: a tileable noise (terrain.gd) drives drier/darker grass patches, ragged bare-soil
// patches (`bare` = how much; per zone) and fine soil grit between the grass.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
// How wet the rain has made the land (world/weather.gd: soaks in as it rains, dries after).
global uniform float rain_wet;
global uniform float rain_fall;     // how hard it rains now (the drops' rings)

// Rain drops ringing out on wet ground: per cell of 0.33 m one drop, at its own place and time,
// its ring spreading and fading; the slope of the ring (for the normal), two offset layers.
vec2 rain_rings(vec2 p, float t) {
	vec2 sum = vec2(0.0);
	for (int l = 0; l < 2; l++) {
		vec2 q = p / 0.33 + float(l) * vec2(0.37, 0.71);
		vec2 c = floor(q);
		vec2 h = fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
		float ph = fract(t * 1.3 + h.x + float(l) * 0.5);
		vec2 d = fract(q) - (0.25 + 0.5 * h);
		float r = length(d);
		float front = ph * 0.45;
		float ring = sin((r - front) * 50.0) * smoothstep(0.09, 0.0, abs(r - front)) * (1.0 - ph) * (1.0 - ph);
		sum += d / max(r, 1e-3) * ring;
	}
	return sum * 0.35;
}
// Small lumps and hollows of the ground, lit by the sun (a normal map of noise, Terrain._bump):
// without it the meadow was lit as one flat sheet, a coloured carpet.
uniform sampler2D bump_tex : filter_linear_mipmap, repeat_enable;
uniform float bump = 1.0;
uniform float bare = 0.5;
uniform float snow_line = 1000.0;   // snow caps on mountains above this height (per zone)
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;  // shores and sea beds, all zones (a zone's path may be cobbles)
// The shore's look from sand_tex: brightness kept from the texture (detail), the rest a flat
// base, then tinted. Pale warm sand by default; dark wet earth in the Unholy lands (zone_types).
uniform float shore_base = 0.6;
uniform float shore_detail = 0.45;
uniform vec3 shore_tint = vec3(0.98, 0.9, 0.74);
uniform sampler2D soil_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;  // plain soil, all zones          // 1 in snow zones: the "grass" texture is snow, keep it bright

// Another land behind a border (Terrain.seam): its ground reaches over the line in tongues and
// patches, and this one's over there; both zones work out the same edge. Per side (+x, -x, +z, -z).
uniform sampler2D near0_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D near1_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D near2_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D near3_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 near_tint[4];          // (its grass_tint)
uniform vec4 near_look[4];          // its snow, bare, grass_tile, snow_line
uniform vec3 near_rock[4];          // its rock_tint
uniform vec4 near_moss[4];
uniform vec4 near_road[4];          // its road_tint and road_sat
uniform vec4 near_shore[4];         // its shore's tint and base
uniform vec4 near_land[4];          // its shore's layer in land_tex and detail; its road's layer (-1: paved, -2: as here), m a tile
uniform float near_cliff[4];         // its rock's first layer in rock_arr (-1: the same rock as here)
uniform sampler2DArray land_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying float seam;         // m from that edge (+ this land, - the other's), +20; 0 or over 33.9: none near
varying vec2 lpos;
varying vec3 wnorm;
varying float road_in;      // m inside (+) or outside (-) the road's edge (Terrain.road_in), +10; under 1: only COLOR.r
varying float dirt_v;
varying float shore_w;
varying float lush_w;       // hollows and ridges (Terrain.lush_at: COLOR.a): the meadow greener or drier
varying float ash_w;        // a volcano's slopes (Terrain: COLOR.b): dark ash and rock, no snow
// Large-scale variation (tens of meters), read once per vertex (2 m apart) instead of per pixel:
// x: the meadow's brightness (grass texture, 97 m, blurred), y: its warmth (for the roads),
// z: patches (noise, 46 m), w: the rock's tint (noise, 90 m). Texture reads were the main cost.
varying vec4 large;
// Wet ground (UV2, Terrain._build_meshes): x m from the sea's shore (1e4: no coast), y the level
// of the lake or river beside it (-1e4: none).
varying vec2 wet_at;

void vertex() {
	if (IN_SHADOW_PASS) {
		// Its shadow cast from a little deeper down: on slopes the sun only grazes, the shadow map's
		// texels shaded the ground itself in rows of dashes. (A normal bias on the sun cures it too,
		// but pushes everyone's shadow off their feet.)
		VERTEX -= NORMAL * 0.15;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	dirt_v = COLOR.r;
	road_in = UV.x;
	seam = UV.y;
	lpos = VERTEX.xz;
	shore_w = COLOR.g;
	ash_w = COLOR.b;
	lush_w = COLOR.a;
	wet_at = UV2 == vec2(0.0) ? vec2(1e4, -1e4) : UV2;      // (meshes without it: the crypts' mounds)
	vec3 big = textureLod(grass_tex_plain, wpos.xz / 97.0, 5.0).rgb;
	large = vec4(big.g, big.r,
		textureLod(noise_tex, wpos.xz / 46.0, 1.0).r,
		textureLod(noise_tex, wpos.xz / 90.0 + vec2(wpos.y / 120.0, 0.0), 1.0).r);
}

// Reads inside branches use explicit derivatives (textureGrad, from dx/dy of the world position
// taken once outside them): a plain texture() needs its neighbors' coordinates, so the GPU
// compiler pulled such reads out of their branches and ran them for every pixel (rock, roads
// and shores everywhere: the terrain was half the frame on an integrated GPU).
// Stochastic hex tiling (after Heitz & Neyret / Mikkelsen): the ground is split into large
// hexagonal cells (HEX_CELL texture repeats across), each reading the texture with its own random
// offset and rotation, blended over the cells' corners. No grid of repeats shows; three reads
// replace the two it took before (the second, rotated read only softened the repeat).
const float HEX_CELL = 2.6;

// Paving stones (Voronoi cells): x the stone's height (0 in the joints, rounding up to its
// flat top, the stone's own height), y the stone's random id (0..1). p in stones.
vec2 paving(vec2 p) {
	vec2 cell = floor(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	vec2 rel = vec2(0.0);
	vec2 tilt = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			vec2 h = fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
			vec2 r = c + 0.15 + 0.7 * h - p;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = h.x;
				rel = -r;
				tilt = h.yx - 0.5;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float edge = sqrt(d2) - sqrt(d1);            // (about twice the way to the joint)
	float top = 1.0 - pow(1.0 - smoothstep(0.1, 0.55, edge), 2.0);
	// (each stone set a little askew: they catch the light differently)
	float lie = 0.7 + 0.3 * fract(id * 7.13) + dot(rel, tilt) * 0.6;
	return vec2(top * lie, id);
}

vec2 hex_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

vec4 hex_sample4(sampler2D tex, vec2 uv, vec2 dx, vec2 dy) {
	vec2 st = uv / HEX_CELL * 3.4641;
	vec2 skew = vec2(st.x - 0.57735027 * st.y, 1.15470054 * st.y);
	vec2 base = floor(skew);
	vec3 f = vec3(fract(skew), 0.0);
	f.z = 1.0 - f.x - f.y;
	vec3 w;
	vec2 v1, v2, v3;
	if (f.z > 0.0) {
		w = vec3(f.z, f.y, f.x); v1 = base; v2 = base + vec2(0.0, 1.0); v3 = base + vec2(1.0, 0.0);
	} else {
		w = vec3(-f.z, 1.0 - f.y, 1.0 - f.x); v1 = base + vec2(1.0); v2 = base + vec2(1.0, 0.0); v3 = base + vec2(0.0, 1.0);
	}
	vec4 c = vec4(0.0);
	float wsum = 0.0;
	vec2 vs[3] = vec2[3](v1, v2, v3);
	for (int i = 0; i < 3; i++) {
		vec2 h = hex_hash(vs[i]);
		float a = h.x * 6.2832;
		mat2 rot = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		vec2 ouv = rot * uv + h * 17.0;
		vec4 s = textureGrad(tex, ouv, rot * dx, rot * dy);
		// Sharper blending than linear keeps the texture's contrast where cells meet.
		float k = pow(w[i], 5.0);
		c += s * k;
		wsum += k;
	}
	return c / max(wsum, 1e-5);
}

// The same from one layer of an array.
vec4 hex_layer(sampler2DArray tex, float layer, vec2 uv, vec2 dx, vec2 dy) {
	vec2 st = uv / HEX_CELL * 3.4641;
	vec2 skew = vec2(st.x - 0.57735027 * st.y, 1.15470054 * st.y);
	vec2 base = floor(skew);
	vec3 f = vec3(fract(skew), 0.0);
	f.z = 1.0 - f.x - f.y;
	vec3 w;
	vec2 v1, v2, v3;
	if (f.z > 0.0) {
		w = vec3(f.z, f.y, f.x); v1 = base; v2 = base + vec2(0.0, 1.0); v3 = base + vec2(1.0, 0.0);
	} else {
		w = vec3(-f.z, 1.0 - f.y, 1.0 - f.x); v1 = base + vec2(1.0); v2 = base + vec2(1.0, 0.0); v3 = base + vec2(0.0, 1.0);
	}
	vec4 c = vec4(0.0);
	float wsum = 0.0;
	vec2 vs[3] = vec2[3](v1, v2, v3);
	for (int i = 0; i < 3; i++) {
		vec2 h = hex_hash(vs[i]);
		float a = h.x * 6.2832;
		mat2 rot = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		vec2 ouv = rot * uv + h * 17.0;
		vec4 s = textureGrad(tex, vec3(ouv, layer), rot * dx, rot * dy);
		// Sharper blending than linear keeps the texture's contrast where cells meet.
		float k = pow(w[i], 5.0);
		c += s * k;
		wsum += k;
	}
	return c / max(wsum, 1e-5);
}

vec3 hex_sample(sampler2D tex, vec2 uv, vec2 dx, vec2 dy) {
	return hex_sample4(tex, uv, dx, dy).rgb;
}

// A cliff face (uv in tiles) without a grid of repeats: hex cells, each with its own piece of the
// texture, some mirrored, tilted by up to `tilt` either way (ledges only a little: they stay level).
vec3 rock_face(float layer, vec2 uv, vec2 dx, vec2 dy, float tilt) {
	vec2 st = uv / 0.85 * 3.4641;
	vec2 skew = vec2(st.x - 0.57735027 * st.y, 1.15470054 * st.y);
	vec2 base = floor(skew);
	vec3 f = vec3(fract(skew), 0.0);
	f.z = 1.0 - f.x - f.y;
	vec3 w;
	vec2 v1, v2, v3;
	if (f.z > 0.0) {
		w = vec3(f.z, f.y, f.x); v1 = base; v2 = base + vec2(0.0, 1.0); v3 = base + vec2(1.0, 0.0);
	} else {
		w = vec3(-f.z, 1.0 - f.y, 1.0 - f.x); v1 = base + vec2(1.0); v2 = base + vec2(1.0, 0.0); v3 = base + vec2(0.0, 1.0);
	}
	vec3 c = vec3(0.0);
	float wsum = 0.0;
	vec2 vs[3] = vec2[3](v1, v2, v3);
	for (int i = 0; i < 3; i++) {
		float k = pow(w[i], 5.0);
		if (k < 0.004) {
			continue;
		}
		vec2 h = hex_hash(vs[i] + 71.0);
		float a = (h.x - 0.5) * 2.0 * tilt;
		float flip = h.y < 0.5 ? -1.0 : 1.0;                // mirrored left to right
		mat2 m = mat2(vec2(cos(a) * flip, sin(a) * flip), vec2(-sin(a), cos(a)));
		c += textureGrad(rock_arr, vec3(m * uv + h * 13.0, layer), m * dx, m * dy).rgb * k;
		wsum += k;
	}
	return c / max(wsum, 1e-5);
}

// One upright side of a mountain. at: m along it and down; p: the place in the world; kind: the
// land's first layer in rock_arr; px: m a pixel spans.
// Rock is no pile of equal ledges: it lies in beds 5 to 30 m thick, tilted and buckled, each with a
// shade and a coarseness of its own; most are massive (broken blocks, long upright fissures), only
// some split into ledges, and only for a stretch. Far off, where the texture melts into an even
// tone, broad shapes (two more reads, turned, of sizes that never fall in step) carry the face.
vec3 rock_side(float kind, vec2 at, vec3 p, vec2 dx, vec2 dy, float px) {
	vec2 q = p.xz;
	float lift = (wv_noise(q / 71.0) - 0.5) * 34.0 + (wv_noise(q / 23.0 + 5.0) - 0.5) * 9.0 + dot(q, vec2(0.11, -0.07));
	float t = (p.y + lift) / 15.0;
	t += 0.3 * sin(t * 1.7 + 0.8) + 0.16 * sin(t * 4.3);        // (thick beds and thin ones)
	float id = floor(t);
	float in_bed = fract(t);
	vec2 h = hex_hash(vec2(id, 17.0));
	vec2 h2 = hex_hash(vec2(id, 53.0));
	// Where it splits into ledges: some beds, for some 40 m.
	float where = wv_noise(vec2(at.x / 41.0 + h.x * 90.0, id * 3.7));
	float ledgy = smoothstep(0.62, 0.72, where * 0.75 + h.y * 0.5 + (wv_noise(at / 5.0) - 0.5) * 0.16);
	vec3 mean = textureLod(rock_arr, vec3(0.5, 0.5, kind), 10.0).rgb;
	vec3 c = vec3(0.0);
	if (ledgy < 0.99) {
		float tile = mix(20.0, 38.0, h2.x);
		c += rock_face(kind + 1.0, at / tile + h * 7.0, dx / tile, dy / tile, kind > 1.0 ? 0.3 : 1.2) * (1.0 - ledgy);
	}
	if (ledgy > 0.01) {
		float tile = mix(9.0, 21.0, h2.y);
		c += rock_face(kind, at / tile + h * 7.0, dx / tile, dy / tile, 0.13) * ledgy;
	}
	// The broad shapes.
	const mat2 T1 = mat2(vec2(0.921, 0.389), vec2(-0.389, 0.921));
	const mat2 T2 = mat2(vec2(0.766, -0.643), vec2(0.643, 0.766));
	vec3 b1 = textureGrad(rock_arr, vec3(T1 * at / 67.0, kind + 1.0), T1 * dx / 67.0, T1 * dy / 67.0).rgb / mean;
	vec3 b2 = textureGrad(rock_arr, vec3(T2 * at / 173.0, kind + 1.0), T2 * dx / 173.0, T2 * dy / 173.0).rgb / mean;
	float far = smoothstep(0.03, 0.3, px);
	c = mix(c, c * b1, mix(0.45, 0.85, far)) * mix(vec3(1.0), b2, mix(0.3, 0.6, far));
	// Each bed's shade, and the dark joint under it.
	float bold = 0.35 + 0.65 * wv_noise(q / 53.0 + 31.0);        // (in places the beds hardly show)
	c *= mix(vec3(1.0), mix(vec3(0.74, 0.77, 0.82), vec3(1.24, 1.17, 1.06), h.x), bold);
	float joint = 1.0 - smoothstep(0.0, 0.05 + px * 0.06, min(in_bed, 1.0 - in_bed));
	c *= 1.0 - 0.4 * joint * bold;
	// Upright fissures, winding a little, tens of metres high.
	float wind = (wv_noise(vec2(at.x / 13.0, at.y / 17.0)) - 0.5) * 7.0;
	float fis = 1.0 - abs(2.0 * wv_noise(vec2((at.x + wind) / 8.5, at.y / 60.0 + h.y * 0.4)) - 1.0);
	float open = smoothstep(0.45, 0.65, wv_noise(at / vec2(29.0, 37.0) + 3.0));
	c *= 1.0 - 0.5 * smoothstep(0.88, 1.0, fis) * open * (1.0 - 0.7 * ledgy);
	return c;
}

// The rock of a mountain at p (n its facing).
vec3 mountain_rock(float kind, vec3 p, vec3 n, vec3 dx, vec3 dy) {
	vec3 w = pow(abs(n), vec3(7.0));
	w /= (w.x + w.y + w.z);
	w *= step(0.03, w);
	float px = sqrt(length(dx) * length(dy));
	vec3 c = vec3(0.0);
	if (w.x > 0.0) {
		c += rock_side(kind, vec2(p.z, -p.y), p, vec2(dx.z, -dx.y), vec2(dy.z, -dy.y), px) * w.x;
	}
	if (w.z > 0.0) {
		c += rock_side(kind, vec2(p.x + 400.0, -p.y), p, vec2(dx.x, -dx.y), vec2(dy.x, -dy.y), px) * w.z;
	}
	if (w.y > 0.0) {
		c += (kind == rock_kind ? hex_sample(rock_top_tex, p.xz / 12.0, dx.xz / 12.0, dy.xz / 12.0)
			: hex_layer(rock_arr, kind + 1.0, p.xz / 16.0, dx.xz / 16.0, dy.xz / 16.0).rgb) * 0.8 * w.y;
	}
	return c / (w.x + w.y + w.z);
}

// A land's ground texture with its broad shades (big: the texture blurred over 97 m).
vec3 ground_look(vec3 g, float big, float sn, vec4 tint) {
	// Large-scale tint variation so meadows are not one flat green.
	g *= mix(0.82, 1.08, big);
	g = mix(mix(vec3(dot(g, vec3(0.3, 0.59, 0.11))), g, 0.82) * 0.88, g * 1.02, sn);   // grass: a bit less saturated
	return mix(g, vec3(dot(g, vec3(0.3, 0.59, 0.11))) * tint.rgb * 2.0, tint.a);
}

vec4 near_ground(sampler2D tex, vec2 uv, float tile, vec2 dx, vec2 dy) {
	return vec4(hex_sample(tex, uv / tile, dx / tile, dy / tile), textureLod(tex, uv / 97.0, 5.0).g);
}

// A paved road here (stones about `size` m across in ground of colour g): its colour, the stones' own
// number (0..1), their slope for the normal.
vec3 paved(vec2 uv, float size, vec3 g, float n_fine, vec2 px, out float id, out vec2 lean) {
	// Stones set in the sand: rounded, each its own shade, sand in the joints (the
	// ground's own), their slopes lit by the sun; smoothed out with distance (where a
	// pixel spans a good part of a stone, the average color, no shimmer).
	vec2 sp = uv / size;
	// (a pixel's footprint: the mean of its two axes; at the low angle the ground is seen
	// at, the longer one runs away from the camera and grew fast, and the stones melted
	// into a smear some 20 m ahead)
	float foot = sqrt(px.x * px.y) / size;
	float relief = 1.0 - smoothstep(0.2, 0.65, foot);
	vec2 s0 = paving(sp);
	float e = 0.03;
	float sx = paving(sp + vec2(e, 0.0)).x;
	float sz = paving(sp + vec2(0.0, e)).x;
	float hgt = 0.07;                                         // m from the joints to a stone's top
	lean = -vec2(sx - s0.x, sz - s0.x) / (e * size) * hgt * relief;
	id = s0.y;
	float tone = 0.78 + 0.4 * fract(s0.y * 13.7);
	vec3 warm = mix(vec3(0.96, 0.98, 1.02), vec3(1.08, 0.97, 0.86), fract(s0.y * 5.3));
	// Paler and greyer than the sand they lie in (its grain kept), each its own shade.
	vec3 stone = mix(vec3(dot(g, vec3(0.3, 0.59, 0.11))), g, 0.55) * road_stone_color * tone * warm * (0.92 + 0.16 * n_fine);
	stone *= 0.75 + 0.25 * s0.x;                               // (rounding down into the joints)
	vec3 d = mix(g * 0.62, stone, smoothstep(0.02, 0.15, s0.x));
	return mix(g * mix(0.62, 0.85, 0.8) * road_stone_color, d, relief);
}

void fragment() {
	// Texture reads are the main cost on integrated graphics (the terrain was half of the frame):
	// rock and dirt are only sampled where they show (branches are coherent: whole screen areas
	// are meadow), the slow variation comes from the vertices (`large`).
	vec2 uv = wpos.xz;
	// (From the place relative to the camera: kilometres from the world's middle wpos is only good
	// to a millimetre, a third of a pixel up close; the triangle's facing below was noise there,
	// and dots of rock in the snow flickered as the camera moved.)
	mat3 to_world = mat3(INV_VIEW_MATRIX);
	vec3 dpx = to_world * dFdx(VERTEX);
	vec3 dpy = to_world * dFdy(VERTEX);
	// The grass without a visible repeat: stochastic hex tiling (hex_sample).
	vec3 g = hex_sample(grass_tex, uv / grass_tile, dpx.xz / grass_tile, dpy.xz / grass_tile);
	float g_rel = dot(g, vec3(0.3, 0.59, 0.11)) / max(large.x * 0.75, 0.02);    // (blade tips over 1, gaps under)
	g = ground_look(g, large.x, snow, grass_tint);
	float sn = snow;
	float bare_k = bare;
	float grassy = snow > 0.99 ? 0.0 : 1.0;      // off on snow and sand
	vec4 tint = grass_tint;
	vec3 rock_t = rock_tint;
	vec4 moss_t = rock_moss;
	float snow_at = snow_line;
	vec4 road_t = vec4(road_tint, road_sat);
	vec3 g_own = g;               // this land's ground, and the other's
	vec3 g_near = g;
	int ns = -1;                  // the border whose other land shows here,
	float shore_o = 0.0;          // how much of its shore,
	float road_o = 0.0;           // and road (0 .. 1 far in it)
	bool flip = false;            // (the same patches from both sides)
	if (seam > 0.0 && seam < 33.9) {
		int s = abs(lpos.x) > abs(lpos.y) ? (lpos.x > 0.0 ? 0 : 1) : (lpos.y > 0.0 ? 2 : 3);
		float e = (wv_noise(uv / 3.3 + 5.1) - 0.5) * 3.4 + (wv_noise(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * uv / 1.1) - 0.5) * 1.7
			+ (wv_noise(uv / 0.31) - 0.5) * 0.7;
		// (and patches of a few metres either way: a rag, not a line)
		e += (wv_noise(uv / 9.1 + 17.3) - 0.5) * 11.0 + (wv_noise(uv / 4.3 + 3.9) - 0.5) * 4.0;
		flip = s == 0 || s == 2;
		ns = s;
		e = seam - 20.0 + (flip ? -e : e);
		shore_o = 1.0 - smoothstep(-2.6, 2.6, e);
		road_o = 1.0 - smoothstep(-10.0, 10.0, seam - 20.0);
		float other = 1.0 - smoothstep(-0.55, 0.55, e);
		float far_off = 1.0 - smoothstep(-13.0, 13.0, seam - 20.0);       // (the rock's colour: slowly)
		vec4 look = near_look[s];
		if (other > 0.0 || (near_land[s].z == -1.0 && road_o > 0.0 && road_in > 7.0)) {
			vec4 o;
			if (s == 0) {
				o = near_ground(near0_tex, uv, look.z, dpx.xz, dpy.xz);
			} else if (s == 1) {
				o = near_ground(near1_tex, uv, look.z, dpx.xz, dpy.xz);
			} else if (s == 2) {
				o = near_ground(near2_tex, uv, look.z, dpx.xz, dpy.xz);
			} else {
				o = near_ground(near3_tex, uv, look.z, dpx.xz, dpy.xz);
			}
			g_rel = mix(g_rel, dot(o.rgb, vec3(0.3, 0.59, 0.11)) / max(o.a * 0.75, 0.02), other);
			g_near = ground_look(o.rgb, o.a, look.x, near_tint[s]);
			g = mix(g, g_near, other);
			sn = mix(sn, look.x, other);
			bare_k = mix(bare_k, look.y, other);
			grassy = mix(grassy, look.x > 0.99 ? 0.0 : 1.0, other);
			tint = mix(tint, near_tint[s], other);
		}
		if (near_cliff[s] < 0.0) {
			rock_t = mix(rock_t, near_rock[s], far_off);
		}
		road_t = mix(road_t, near_road[s], near_land[s].z > -1.5 ? 0.0 : 1.0 - smoothstep(-7.0, 7.0, e));
		moss_t = mix(moss_t, near_moss[s], far_off);
		snow_at = mix(min(snow_at, 200.0), min(look.w, 200.0), far_off);
	}
	float n_big = large.z;                                        // patches, tens of meters
	vec2 nm = texture(noise_tex, uv / 5.3 + vec2(0.31, 0.77)).rg;
	float n_mid = nm.r;                                          // their ragged edges
	float n_fine = nm.g;                                         // grit speckles (0.9 m)
	// The meadow over the land (shaders/meadow, as the blades on it): drier on the ridges, the
	// slopes facing the sun and in patches, lusher in the hollows and by the water, clover.
	float in_h = wpos.y - wet_at.y;
	float lush = max(lush_w, smoothstep(5.0, 0.8, in_h) * 0.85);
	float n_clover = texture(noise_tex, uv / 13.0 + vec2(0.53, 0.19)).r;
	vec3 gm = meadow_tint(g, lush, meadow_sunny(wnorm), n_big, n_mid, n_clover);
	g = mix(g, gm, grassy);
	// Bare soil: patches with ragged edges, and grit showing between the blades.
	float patch_raw = n_big * 0.75 + n_mid * 0.35;
	float patch = smoothstep(0.68, 0.86, patch_raw) * 0.9 * bare_k;
	float grit = smoothstep(0.6, 0.85, n_fine) * 0.5 * bare_k;
	vec3 col = g;
	float gl = dot(g, vec3(0.3, 0.59, 0.11));
	float soil_w = 0.0;     // bare earth and roads (the wettest in rain)
	vec2 stone_n = vec2(0.0);   // the paving's slopes (for the normal)
	if (patch * grassy > 0.01) {
		// Worn patches: soil of its own (the dirt texture, darker and redder than the roads),
		// showing first between the blades (where the grass texture is dark) toward their edge,
		// so the grass thins out into them instead of a smudge.
		vec3 d = hex_sample(soil_tex, uv / 1.9, dpx.xz / 1.9, dpy.xz / 1.9);
		d = mix(vec3(dot(d, vec3(0.33))), d, 0.25) * vec3(0.5, 0.43, 0.35) * mix(0.8, 1.05, n_mid);
		d = mix(d, d * tint.rgb * 2.0, tint.a) * (tint.a > 0.0 ? 0.65 : 1.0);   // Unholy: dark olive soil
		float thin = smoothstep(0.1, 0.95, patch * 1.2 - (g_rel - 1.0) * 0.35);
		col = mix(col, d, thin * grassy);
		soil_w = thin * grassy;
	}
	if (grit * grassy > 0.01) {
		// Grit between the blades: the soil's colour from the grass texture's shading (no read
		// of its own: it shows all over the meadows).
		vec3 d = vec3(0.36) * (0.55 + 1.3 * gl) * vec3(0.55, 0.47, 0.38) * 1.25 * mix(0.75, 1.05, n_mid);
		d = mix(d, d * tint.rgb * 2.0, tint.a) * (tint.a > 0.0 ? 0.65 : 1.0);
		col = mix(col, d, grit * grassy * (1.0 - patch));
	}
	// m inside the road's line (between vertices 2 m apart a fade of 1.5 m made teeth along slanting roads).
	float inside = road_in > 1.0 ? road_in - 10.0 : (dirt_v - 0.5) * 4.6;
	float road_h = 0.0;         // the road's height here (m), and how much of it shows
	float road_k = 0.0;
	if (inside > -2.2) {
		// Ragged road edges and grass growing into the road: the way to its line moved by noise worked
		// out here, not read from a picture (at 5.3 m a repeat, a straight road had the same bites
		// out of its edge over and over), and the grass's own blades and gaps in the last of it.
		float dw = 1.0;
		if (inside < 2.3) {
			float e = inside
				+ (wv_noise(uv / 7.9 + 31.7) - 0.5) * 1.3
				+ (wv_noise(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * uv / 2.3) - 0.5) * 1.5
				+ (wv_noise(mat2(vec2(0.28, 0.96), vec2(-0.96, 0.28)) * uv / 0.83) - 0.5) * 1.1
				+ (wv_noise(uv / 0.29) - 0.5) * 0.5
				- clamp(g_rel - 1.0, -0.8, 0.8) * mix(0.35, 0.1, sn);
			dw = smoothstep(-0.2, 0.2, e);
		}
		vec3 d;
		vec2 px = vec2(length(dpx.xz), length(dpy.xz));
		float id = 0.0;
		if (road_stones.x > 0.5) {
			d = paved(uv, road_stones.y, road_o > 0.0 ? g_own : g, n_fine, px, id, stone_n);
		} else {
			vec4 dh = hex_sample4(dirt_tex, uv / dirt_tile, dpx.xz / dirt_tile, dpy.xz / dirt_tile);
			d = dh.rgb;
			road_h = dh.a * road_relief;
			road_k = dw * step(1e-5, road_relief);
			// Pull the generated soil toward a muted earth brown, with large-scale variation.
			d = mix(vec3(dot(d, vec3(0.33))), d, road_t.a) * road_t.rgb;
		}
		if (ns >= 0 && road_o > 0.0 && near_land[ns].z > -1.5) {
			// Roads of two kinds meeting: the paving breaks up, stone by stone, into the other's
			// dirt; two of earth or gravel run into each other in patches, stones and grit of one
			// scattered over the other.
			vec4 nl = near_land[ns];
			vec3 d2;
			float take;
			if (nl.z < -0.5) {
				vec2 lean;
				d2 = paved(uv, 0.4, g_near, n_fine, px, id, lean);
				float h = fract(id * 91.7);
				take = step(1.0 - h, road_o);
				stone_n = lean * take;
			} else {
				vec4 t2 = hex_layer(land_tex, nl.z, uv / nl.w, dpx.xz / nl.w, dpy.xz / nl.w);
				d2 = mix(vec3(dot(t2.rgb, vec3(0.33))), t2.rgb, near_road[ns].a) * near_road[ns].rgb;
				if (road_stones.x > 0.5) {
					take = step(fract(id * 91.7), road_o);
				} else {
					float m = wv_noise(uv / 3.1 + 9.7) * 0.5 + wv_noise(uv / 0.9 + 2.3) * 0.3 + wv_noise(uv / 0.23) * 0.2;
					m = clamp((m - 0.5) * 1.7 + 0.5, 0.0, 1.0);
					take = smoothstep(-0.09, 0.09, road_o - (flip ? 1.0 - m : m));
				}
				stone_n *= 1.0 - take;
			}
			d = mix(d, d2, take);
			road_k *= 1.0 - take;
		}
		d *= mix(0.85, 1.1, large.y);
		stone_n *= dw;
		col = mix(col, d, dw);
		soil_w = max(soil_w, dw);
	}
	// The road's grit and stones lit by the sun: the slope of its height, from the neighbouring
	// pixels (outside the branches: they must all have it); gone where a pixel spans a stone.
	vec2 dh2 = vec2(dFdx(road_h), dFdy(road_h));
	if (road_k > 0.01) {
		float det = dpx.x * dpy.z - dpx.z * dpy.x;
		vec2 slope2 = vec2(dh2.x * dpy.z - dh2.y * dpx.z, dh2.y * dpx.x - dh2.x * dpy.x) / (abs(det) < 1e-9 ? 1e-9 : det);
		float near = 1.0 - smoothstep(0.006, 0.03, sqrt(length(dpx.xz) * length(dpy.xz)));
		stone_n = -slope2 / (1.0 + 0.6 * length(slope2)) * road_k * near;
	}
	if (shore_w > 0.01) {
		// Lake shores and beds: pale sand (or mud, the shore_ uniforms).
		vec3 sand = hex_sample(sand_tex, uv / 1.5, dpx.xz / 1.5, dpy.xz / 1.5);
		float sl = dot(sand, vec3(0.33));
		sand = mix(vec3(shore_base), vec3(sl), shore_detail) * shore_tint;   // (its ripples, softened)
		if (shore_o > 0.0) {
			// (the other land's behind a border: one ran into the other at a hard line)
			vec4 ss = near_shore[ns];
			vec3 s2 = hex_layer(land_tex, near_land[ns].x, uv / 1.5, dpx.xz / 1.5, dpy.xz / 1.5).rgb;
			sand = mix(sand, mix(vec3(ss.w), vec3(dot(s2, vec3(0.33))), near_land[ns].y) * ss.rgb, shore_o);
		}
		col = mix(col, sand, smoothstep(0.1, 0.6, shore_w));
	}
	// The triangle's own facing (its smooth normal, blended over 2 m, took the foot of a high
	// wall for nearly flat ground: grass and rock smeared up it, the projections stretched).
	vec3 fnorm = normalize(cross(dpy, dpx));
	fnorm *= sign(fnorm.y + 1e-4);
	vec3 rnorm = normalize(mix(wnorm, fnorm, smoothstep(0.15, 0.4, wnorm.y - fnorm.y)));
	float slope = 1.0 - rnorm.y;
	float rock_w = smoothstep(0.16, 0.30, slope) * rock_k;
	if (rock_w > 0.001) {
		// Mountains (mountain_rock), warm and cool tints over the range.
		vec3 rk = mountain_rock(rock_kind, wpos, rnorm, dpx, dpy);
		float n_rock = large.w;
		rk *= mix(vec3(0.86, 0.9, 1.0), vec3(1.1, 1.0, 0.86), n_rock);
		// Streaks running down the faces (water and weathering), across the layers.
		float streak = texture(noise_tex, vec2((wpos.x + wpos.z) * 0.035, wpos.y * 0.004)).r;
		rk *= 0.8 + 0.35 * streak;
		rk *= rock_t;
		if (ns >= 0 && near_cliff[ns] >= 0.0 && seam < 33.9) {
			// Two kinds of rock: one runs into the other in blotches and along the layers, up the whole
			// wall (they met at a straight line).
			float m = wv_noise(vec2((wpos.x + wpos.z) / 11.0, wpos.y / 5.0)) * 0.6 + wv_noise(vec2((wpos.x - wpos.z) / 3.7, wpos.y / 1.6)) * 0.4;
			float into = 1.0 - smoothstep(-13.0, 13.0, seam - 20.0);
			m = clamp((m - 0.5) * 1.8 + 0.5, 0.0, 1.0);
			float take = smoothstep(-0.16, 0.16, into - (flip ? 1.0 - m : m)) * smoothstep(0.0, 0.05, into);
			take = max(take, smoothstep(0.95, 1.0, into));
			if (take > 0.0) {
				vec3 ro = mountain_rock(near_cliff[ns], wpos, rnorm, dpx, dpy);
				ro *= mix(vec3(0.86, 0.9, 1.0), vec3(1.1, 1.0, 0.86), n_rock) * (0.8 + 0.35 * streak) * near_rock[ns];
				rk = mix(rk, ro, take);
			}
		}
		// Moss and grass in the ledges (rock facing up), patchy.
		float moss = moss_t.a * smoothstep(0.5, 0.8, wnorm.y) * smoothstep(0.3, 0.6, n_rock + n_mid * 0.5);
		rk = mix(rk, moss_t.rgb * (0.7 + 0.6 * dot(rk, vec3(0.333))), moss);
		col = mix(col, rk, rock_w);
	}
	// A volcano: dark grey ash over everything, black rock on its steeper parts and rusty
	// streaks running down (old lava); no snow.
	if (ash_w > 0.001) {
		float n_ash = large.z;
		vec3 ash = mix(vec3(0.12, 0.11, 0.1), vec3(0.19, 0.17, 0.15), n_ash) * (0.85 + 0.3 * n_mid);
		vec3 basalt = mountain_rock(0.0, wpos, wnorm, dpx, dpy) * vec3(0.32, 0.3, 0.3);
		ash = mix(ash, basalt, smoothstep(0.1, 0.3, slope));
		float streak = smoothstep(0.62, 0.8, large.w) * smoothstep(0.08, 0.2, slope);
		ash = mix(ash, vec3(0.32, 0.15, 0.08), streak * 0.6);
		col = mix(col, ash, ash_w);
	}
	// Snow caps: above the zone's snow line, on the flatter parts.
	if (wpos.y > snow_at - 12.0 && ash_w < 0.5) {
		float sw = smoothstep(snow_at, snow_at + 10.0, wpos.y + (n_mid - 0.5) * 16.0) * smoothstep(0.45, 0.72, wnorm.y);
		col = mix(col, vec3(0.9, 0.92, 0.96), sw);
	}
	// Wet ground: darker where the water reaches, shining where it has just left. On the sea's
	// beach the wash runs up and drains (shaders/waves, as the water does: the sheen follows
	// it down and dries off in a few seconds); a lake's or river's banks just over the water.
	float wet = 0.0;
	float gloss = 0.0;
	float ragged = (n_mid - 0.5) * 0.1;
	float sea_h = wpos.y - SEA_LEVEL_W;
	if (wet_at.x < 80.0 && sea_h < 1.0) {
		float a = wash_reach(wpos.xz);
		float damp = 1.0 - smoothstep(a + 0.02, a + 0.12, sea_h + ragged * 0.4);
		// (a few cm of noise: on a flat beach a line at one height follows the ground's 2 m
		// triangles, straight runs and corners)
		float wob = (wv_noise(wpos.xz * 0.8) - 0.5) * 0.05 + (wv_noise(wpos.xz * 2.3 + 7.0) - 0.5) * 0.02;
		float since = since_wet(wpos.xz, sea_h + wob, TIME);
		float film = exp(-since / 2.5);
		wet = max(damp * 0.8, film);
		// (the sheen only once the water has left: under the clear edge of the water it shone
		// through as a bright line tracing the waterline)
		gloss = film * smoothstep(0.0, 0.4, since);
		// (patchy, and soft: a low sun's highlight off it blew out white along the contours)
		gloss *= 0.35 + 0.65 * smoothstep(0.3, 0.7, wv_noise(wpos.xz * 1.6 + 3.0));
	}
	if (in_h < 2.5) {
		// About 3 m up from the water, however steep the bank (a river's rises a metre in two:
		// a band by height alone was a line there, and on a flat lake shore tens of metres).
		float lap = 0.035 * sin(TIME * 1.1 + dot(wpos.xz, vec2(0.21, 0.17)));
		float steep = sqrt(max(1.0 - wnorm.y * wnorm.y, 0.0)) / max(wnorm.y, 0.2);
		float across = (in_h + lap) / max(steep, 0.03);
		wet = max(wet, (1.0 - smoothstep(1.2, 4.2, across + ragged * 14.0)) * 0.85 * smoothstep(-0.5, -0.25, in_h));   // (not ground lower than the water beside it: a dark staircase out to the edge of the river's samples)
		gloss = max(gloss, (1.0 - smoothstep(0.0, 1.2, across)) * 0.5);
	}
	// Rain: the land soaked, darker, and glossy (the sky in it), bare earth and roads the most
	// (the grass a little less: its blades soak it up); while it still falls, drops ringing
	// out on the flat.
	float rain_gloss = 0.0;
	float ring_amt = 0.0;
	if (rain_wet > 0.001) {
		float soak = smoothstep(0.0, 0.6, rain_wet);
		float pn = textureLod(noise_tex, wpos.xz / 14.0 + vec2(0.17, 0.43), 0.0).r;
		wet = max(wet, soak * mix(0.7, 1.0, soil_w) * (0.85 + 0.3 * (pn - 0.5)));
		// (patchy: where water lies longer it shines more)
		rain_gloss = soak * mix(0.3, 0.85, soil_w) * mix(0.75, 1.0, smoothstep(0.4, 0.65, pn)) * (1.0 - rock_w * 0.3);
		ring_amt = rain_fall * smoothstep(0.96, 0.99, wnorm.y) * mix(0.35, 1.0, soil_w);
	}
	col = mix(col, pow(col, vec3(1.25)) * 0.62, wet);
	ALBEDO = col;
	// The ground's small lumps (two scales of the bump map), less on rock (its own texture shows
	// its form) and none under water's sheen or snow.
	vec2 b1 = texture(bump_tex, uv / 7.0).rg * 2.0 - 1.0;
	vec2 b2 = texture(bump_tex, uv / 2.3 + vec2(0.37, 0.61)).rg * 2.0 - 1.0;
	vec2 bxy = (b1 * 0.45 + b2 * 0.22) * bump * (1.0 - 0.6 * rock_w) * (1.0 - sn * 0.8);
	// (the soaked ground's lumps softened: the water's film fills them)
	bxy *= 1.0 - rain_gloss * 0.5;
	if (ring_amt > 0.001) {
		bxy += rain_rings(wpos.xz, TIME) * ring_amt;
	}
	bxy += stone_n * (1.0 - rain_gloss * 0.3);
	vec3 nw = normalize(wnorm + vec3(bxy.x, 0.0, bxy.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	// (a strong sheen mirrored the bright sky: wet sand came out paler than dry from above)
	ROUGHNESS = mix(mix(mix(0.95, 0.7, wet), 0.45, gloss), 0.32, rain_gloss);
	SPECULAR = mix(mix(0.2, 0.3, gloss), 0.3, rain_gloss);
	// (a pixel at a far edge now and then came out broken (no number): one such in the deserts, whose
	// bright sand glows, was a white ball on the screen, a few of them jumping about as the camera turned)
	if (any(isnan(col)) || any(isinf(col)) || any(lessThan(col, vec3(0.0))) || any(greaterThan(col, vec3(20.0)))) {
		ALBEDO = grass_tint.rgb * 0.4;
	}
	if (any(isnan(NORMAL)) || abs(length(NORMAL) - 1.0) > 0.01) {
		NORMAL = vec3(0.0, 0.0, 1.0);
	}
}
