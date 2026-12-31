// All open water: lakes, rivers and the sea (Terrain.water_material). Instead of a see-through
// sheet laid over the ground (two of them overlapping, a river running into its lake, showed as
// a darker band, and each looked different over different ground), the water is worked out
// from what lies behind it: the scene under the surface (the screen, bent by the waves), dimmed
// and tinted by how much water lies over it (the depth buffer: clear in the shallows, then the
// water's own colour, deep blue far down), the sky's reflection on top (fresnel), foam where it
// laps on the shore. It is drawn whole (alpha 1): where two surfaces meet at one level they
// come out the same.
//   Rivers: UV2 their flow (m/s along the surface), CUSTOM0 m along and across them: the waves
//   and flecks of foam run downstream in the river's own frame, fastest mid-stream; UV.x 1 on white water (where one runs down into its lake).
//   The sea (lapping): a grid that rises and falls: a swell out at sea, breakers rolling in
//   square to the shore where it shallows (they foam as they break), and the wash running up
//   the beach and draining (shaders/waves, which the ground's wet sand follows too). It reads
//   the zone's sea floor and shore distance (sea_floor, sea_coast: one sample every 2 m) to
//   know where it is shallow and which way the shore lies.
shader_type spatial;
// (no sun shadows on it: the sea bed a few cm under the surface shadowed it in the coarser
// cascade, and its foam in the shallows went dark beyond a straight line through the hero;
// what lies under it, the scene it shows through, keeps its own)
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx, shadows_disabled;

#include "res://shaders/waves.gdshaderinc"

uniform sampler2D wave_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D fleck_tex : filter_linear_mipmap, repeat_enable;   // rivers: patches of foam drifting (plain noise)
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
// The distance fog as it is now (DayNight._fog_globals): begin, end, curve, its strength at the end
// (end 0: exponential, w its density), and its colour (linear).
global uniform vec4 fog_now;
global uniform vec3 fog_tint;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 shallow : source_color = vec4(0.16, 0.42, 0.4, 1.0);   // the water's colour in a few metres
uniform vec4 deep : source_color = vec4(0.03, 0.14, 0.22, 1.0);     // far down
uniform float clarity = 1.6;       // m of water that dim what's under it by about two thirds
uniform float deep_at = 9.0;       // m of water where it is all `deep`
uniform float wave_scale = 9.0;    // m per tile of the wave pattern
uniform float wave_depth = 0.6;    // how strongly the waves bend the light
uniform float refract = 0.035;     // how far they shift what's seen under them (of the screen)
uniform float shore_foam = 0.12;   // m of water at the edge that foams
uniform bool lapping = false;      // the sea: waves, breakers and the wash
uniform bool river = false;
uniform float swell = 1.0;         // the sea's swell and breakers, times
uniform int debug_view = 0;        // test (--water-debug): 1 chunk, 2 depth, 3 foam, 4 shore, 5 bed

// The sea's zone (Terrain._build_sea): its floor and shore distance per sample, and where its
// chunk lies in it (each chunk the same 64 m grid, moved there).
uniform sampler2D sea_floor : filter_linear, repeat_disable;
uniform sampler2D sea_coast : filter_linear, repeat_disable;
uniform float zone_half = 672.0;
uniform float zone_step = 2.0;
uniform float zone_n = 673.0;
instance uniform vec2 chunk_at;
// The sea in cold lands (the North): dark grey-green instead of turquoise, by how cold it is
// where it lies (Terrain._cold_at at the chunk's four corners: -x-z, +x-z, -x+z, +x+z).
instance uniform vec4 cold4;
// A lake a river runs into: its mouth (m from the lake's centre) and way (x, z) ...
instance uniform vec4 inflow = vec4(0.0);
// ... and m along the river there, its pace (m/s), its strip's half width, 1 + its white water
// there (0: no river comes in)
instance uniform vec4 inflow2 = vec4(0.0);

uniform vec4 cold_shallow : source_color = vec4(0.17, 0.27, 0.29, 1.0);
uniform vec4 cold_deep : source_color = vec4(0.03, 0.07, 0.11, 1.0);
// The unholy and undead lands' water (ZoneTypes "murk"): near black, a little green, murky (less
// of the ground under it shows through); the sea's per corner as cold4, a lake's or river's one value.
instance uniform vec4 murk4 = vec4(0.0);
uniform vec4 murk_shallow : source_color = vec4(0.05, 0.065, 0.055, 1.0);
uniform vec4 murk_deep : source_color = vec4(0.008, 0.012, 0.014, 1.0);

varying vec3 wpos;
varying float cold;
varying float murk;
varying vec2 slope;        // the big waves' rise per m along x and z
varying vec2 lake_rel;     // lakes: m from the lake's centre
varying vec4 rc;           // rivers: m along it, m across it; the borders' 1 in their lake, 1 where their water is its (Terrain._build_border_water)
varying vec2 dbg_chunk;
varying vec2 shore_at;     // the sea: m of water at rest, m from the shore (the breakers' foam, per pixel)

// The swell: four long waves from the open sea, their speed from their length (deep water).
const vec4 SW_LEN = vec4(31.0, 19.0, 11.0, 6.5);
const vec4 SW_AMP = vec4(0.2, 0.13, 0.065, 0.03);

vec3 sea_surface(vec2 xz, float d, float co, vec2 gco, float t) {
	vec2 dirs[4] = vec2[](normalize(vec2(0.8, 0.6)), normalize(vec2(-0.3, 0.95)), normalize(vec2(0.95, -0.25)), normalize(vec2(-0.7, -0.7)));
	float env = smoothstep(0.5, 7.0, d) * swell;
	vec3 h = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		float k = TAU / SW_LEN[i];
		float w = sqrt(9.8 * k);
		float ph = k * dot(dirs[i], xz) - w * t + float(i) * 1.7;
		// (crests a little sharper than the troughs)
		float s = sin(ph);
		float a = SW_AMP[i] * env;
		h.x += a * (s + 0.18 * s * s);
		h.yz += a * k * cos(ph) * (1.0 + 0.36 * s) * dirs[i];
	}
	// Breakers: where it shallows, crests in square to the shore rolling in, taller and
	// steeper the shallower it gets, gone in the last few cm (the wash is there).
	float envb = smoothstep(0.12, 1.0, d) * (1.0 - smoothstep(2.5, 9.0, d)) * swell;
	if (envb > 0.001) {
		float ph = shore_phase(xz, co, t);
		float c = 0.5 + 0.5 * cos(ph);
		float a = envb * mix(0.3, 0.1, smoothstep(1.0, 7.0, d));
		h.x += a * (c * c * c - 0.2);
		h.yz += a * 3.0 * c * c * (-0.5 * sin(ph)) * (-TAU / SHORE_LEN) * gco;
	}
	// The wash: near the shore the whole surface rises with it (up the beach) and drains.
	h.x += wash(xz, t).x * smoothstep(-35.0, -6.0, co) * swell;
	return h;
}

void vertex() {
	slope = vec2(0.0);
	shore_at = vec2(0.0, -1e4);
	cold = 0.0;
	murk = 0.0;
	rc = river ? CUSTOM0 : vec4(0.0);
	lake_rel = VERTEX.xz;
	dbg_chunk = vec2(0.0);
	if (lapping) {
		dbg_chunk = chunk_at;
		vec2 loc = chunk_at + VERTEX.xz;
		vec2 tuv = ((loc + zone_half) / zone_step + 0.5) / zone_n;
		float e = 1.0 / zone_n;
		float fl = textureLod(sea_floor, tuv, 0.0).r;
		float co = textureLod(sea_coast, tuv, 0.0).r;
		vec2 gco = vec2(textureLod(sea_coast, tuv + vec2(e, 0.0), 0.0).r - textureLod(sea_coast, tuv - vec2(e, 0.0), 0.0).r,
			textureLod(sea_coast, tuv + vec2(0.0, e), 0.0).r - textureLod(sea_coast, tuv - vec2(0.0, e), 0.0).r) / (2.0 * zone_step);
		vec2 wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
		vec3 h = sea_surface(wxz, SEA_LEVEL_W - fl, co, gco, TIME);
		shore_at = vec2(SEA_LEVEL_W - fl, co);
		VERTEX.y += h.x;
		slope = h.yz;
		vec2 f = clamp(VERTEX.xz / 64.0, 0.0, 1.0);
		cold = mix(mix(cold4.x, cold4.y, f.x), mix(cold4.z, cold4.w, f.x), f.y);
		murk = mix(mix(murk4.x, murk4.y, f.x), mix(murk4.z, murk4.w, f.x), f.y);
	} else {
		murk = murk4.x;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// View-space distance to the opaque scene at a screen point.
float scene_depth(vec2 suv, mat4 inv_proj) {
	float d = texture(depth_tex, suv).r;
	vec4 v = inv_proj * vec4(suv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

// The fog's share at `d` m (as the engine works it out).
float fog_at(float d) {
	if (fog_now.y <= 0.0) {
		return 1.0 - exp(-d * fog_now.w);
	}
	return pow(smoothstep(fog_now.x, fog_now.y, d), fog_now.z) * fog_now.w;
}

vec3 waves(vec2 uv, vec2 flow) {
	if (dot(flow, flow) < 0.0001) {
		vec3 n1 = texture(wave_normal, uv + TIME * vec2(0.012, 0.007)).rgb;
		vec3 n2 = texture(wave_normal, uv * 1.9 - TIME * vec2(0.009, 0.014)).rgb;
		vec3 n3 = texture(wave_normal, uv * 0.23 + TIME * vec2(0.003, -0.002)).rgb;
		return normalize(n1 + n2 + n3 * 0.7 - 1.35);
	}
	// Flowing: the pattern dragged downstream in two phases half a cycle apart, each faded out
	// before it stretches too far (it is pulled back then).
	float p0 = fract(TIME * 0.25);
	float p1 = fract(TIME * 0.25 + 0.5);
	vec2 f = flow / wave_scale * 4.0;
	vec3 a = texture(wave_normal, uv - f * p0).rgb + texture(wave_normal, uv * 1.9 - f * p0 * 1.9).rgb;
	vec3 b = texture(wave_normal, uv - f * p1 + 0.37).rgb + texture(wave_normal, uv * 1.9 - f * p1 * 1.9 + 0.61).rgb;
	return normalize(mix(a, b, abs(p0 - 0.5) * 2.0) - 1.0);
}

// A river's waves: in its own coordinates (m along it, m across it: they follow its bends, no
// seam where its segments meet), dragged downstream in the same two phases; the normal turned
// from its frame (x along) to the world's.
vec3 river_waves(vec2 lc, float sp, vec2 t) {
	float p0 = fract(TIME * 0.25);
	float p1 = fract(TIME * 0.25 + 0.5);
	vec2 uv = lc / wave_scale;
	vec2 f = vec2(sp / wave_scale * 4.0, 0.0);
	vec3 a = texture(wave_normal, uv - f * p0).rgb + texture(wave_normal, uv * 1.9 - f * p0 * 1.9).rgb;
	vec3 b = texture(wave_normal, uv - f * p1 + 0.37).rgb + texture(wave_normal, uv * 1.9 - f * p1 * 1.9 + 0.61).rgb;
	// (and the lakes' slow broad swell under it: the same three layers, or at a slant, where the
	// waves make the sky's reflection, the river came out another colour than its lake)
	vec3 c = texture(wave_normal, uv * 0.23 + TIME * vec2(0.003, -0.002)).rgb;
	vec3 n = normalize(mix(a, b, abs(p0 - 0.5) * 2.0) + c * 0.7 - 1.35);
	return vec3(n.x * t.x - n.y * t.y, n.x * t.y + n.y * t.x, n.z);
}

// Flecks of foam and scum drifting downstream with the river (the same two phases as its waves),
// drawn out along the flow: what shows which way and how fast it runs.
float flecks(vec2 lc, float sp) {
	if (sp < 0.01) {
		return 0.0;
	}
	vec2 q = lc * vec2(0.12, 0.6);               // (long along it, narrow across)
	float p0 = fract(TIME * 0.2);
	float p1 = fract(TIME * 0.2 + 0.5);
	float run = sp * 5.0 * 0.12;                 // (5 s a cycle, m along it, in q)
	float a = texture(fleck_tex, (q - vec2(run * p0, 0.0)) / 9.0).r;
	float b = texture(fleck_tex, (q - vec2(run * p1, 0.0)) / 9.0 + 0.43).r;
	float v = mix(a, b, abs(p0 - 0.5) * 2.0);
	return smoothstep(0.68, 0.8, v);
}

void fragment() {
	vec2 uv = wpos.xz / wave_scale;
	// A river runs fastest mid-stream, slow by its banks.
	vec2 flow = river ? UV2 * (0.45 + 0.75 * (1.0 - pow(abs(UV.y * 2.0 - 1.0), 2.0))) : UV2;
	float sp = length(flow);
	vec2 ft = sp > 0.001 ? flow / sp : vec2(1.0, 0.0);
	vec3 n;
	vec2 lc = rc.xy;                       // (m along the river, m across it)
	float carry = 0.0;                     // its flecks here
	float ww = UV.x;                       // its white water here
	float wa = 1.0 - pow(abs(UV.y * 2.0 - 1.0), 2.0);
	if (river) {
		n = river_waves(rc.xy, sp, ft);
		carry = 1.0 - pow(abs(UV.y * 2.0 - 1.0), 3.0);
		// In its lake it turns into the lake's water, towards its end and its sides: there the two
		// come out the same (its strip's outline was straight lines across the lake).
		float still = max(rc.w, rc.z * smoothstep(0.35, 0.92, abs(UV.y * 2.0 - 1.0)));
		if (still > 0.0) {
			n = normalize(mix(n, waves(uv, vec2(0.0)), still));
			carry *= 1.0 - still;
			ww *= 1.0 - still;
		}
	} else {
		n = waves(uv, flow);
		ww = 0.0;
		if (inflow2.w > 0.5) {
			// The river coming in: on from its mouth in the same coordinates and at the same pace
			// and spread across it (where they meet the two are one), fanning out and slowing.
			vec2 d = inflow.zw;
			vec2 rel = lake_rel - inflow.xy;
			float a = dot(rel, d);
			float c = dot(rel, vec2(-d.y, d.x));
			float w0 = inflow2.z;
			float wd = w0 + max(a, 0.0) * 0.35;
			float x = abs(c) / wd;
			float decay = exp(-max(a, 0.0) / 18.0) * smoothstep(-4.0, 0.0, a);
			float prof = x < 1.0 ? 0.45 + 0.75 * (1.0 - x * x) : 0.45 * exp(-pow((x - 1.0) * 3.0, 2.0));
			float jet = decay * (x < 1.0 ? 1.0 : exp(-pow((x - 1.0) * 2.0, 2.0)));
			sp = inflow2.y * decay * (w0 / wd) * prof;
			lc = vec2(inflow2.x + a, c);
			if (jet > 0.001) {
				n = normalize(mix(n, river_waves(lc, sp, d), jet));
			}
			carry = max(1.0 - x * x * x, 0.0) * decay;
			// (churned white where it pours in, the more the more it came down: as white as the
			// river's end is, no whiter; at least 0.3, a calm river's end was a straight line across
			// the water, on the lake's side churned white)
			ww = max(inflow2.w - 1.0, 0.0) * exp(-max(a, 0.0) / 7.0) * jet;
			wa = jet;
		}
	}
	// The waves' normal straight from the world's up (not through a normal map: that needs the
	// mesh's tangents, which the rivers' and the sea's lacked: flat mirrors beside wavy lakes).
	vec3 nw = normalize(vec3(n.x * wave_depth - slope.x, max(n.z, 0.2), n.y * wave_depth - slope.y));
	if (CAMERA_POSITION_WORLD.y < wpos.y) {
		nw = -nw;                      // (from under the water; not FRONT_FACING: the rivers' strips
	}                                  // are wound the other way round, they came out half as bright)
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	float surf = -VERTEX.z;
	float behind = scene_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	float thick0 = max(behind - surf, 0.0);
	// What is seen through it, shifted by the waves (more where it's deeper); not what stands in
	// front of the water (then straight through).
	// (less by the screen's edges: past them there is nothing to see, a pale fringe ran down them)
	vec2 rim = min(SCREEN_UV, 1.0 - SCREEN_UV);
	vec2 ruv = SCREEN_UV + n.xy * refract * clamp(thick0 * 0.5, 0.0, 1.0) * smoothstep(0.0, refract * 1.5, min(rim.x, rim.y));
	float behind_r = scene_depth(ruv, INV_PROJECTION_MATRIX);
	if (behind_r < surf) {
		ruv = SCREEN_UV;
		behind_r = behind;
	}
	float thick = max(behind_r - surf, 0.0);
	vec3 under = textureLod(screen_tex, ruv, 0.0).rgb;
	// What lies under it is fogged already, and the water is fogged as a whole after this: its own
	// fog taken off it here, or the shallows far away went paler than the land beside them. (Not
	// off the sky, seen from under the water: that has none.)
	if (!lapping && texture(depth_tex, ruv).r > 0.0) {
		float fu = min(fog_at(behind_r * length(VERTEX) / surf), 0.9);
		under = max(under - fog_tint * fu, vec3(0.0)) / (1.0 - fu);
	}
	// The water's real depth here (straight down to the ground seen through it): towards the
	// shore everything fades in with it, not at the waterline at once (there the ground's 2 m
	// triangles showed as a hard, straight-edged line).
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vb = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
	vec3 wb = (INV_VIEW_MATRIX * vec4(vb.xyz / vb.w, 1.0)).xyz;
	float vd = wpos.y - wb.y;              // (m of water straight down)
	if (CAMERA_POSITION_WORLD.y > wpos.y) {
		// The water's edge: where its surface crosses the ground's 2 m triangles it ran in
		// straight lines and corners, a staircase (on a flat shore a few cm are metres). A few
		// cm less water by noise, and none drawn where that leaves none: the edge wanders as a
		// real one does. (Lakes and rivers more: their banks step up 0.4 m in one 2 m cell, the noise uncovers their shallows instead.)
		vd -= (wv_noise(wpos.xz * 0.3 + TIME * 0.04) * 0.6 + wv_noise(wpos.xz * 1.1 - TIME * 0.07) * 0.4) * (lapping ? 0.13 : 0.24);
		if (vd < 0.0) {
			discard;
		}
	}
	float shore = smoothstep(0.0, 0.45, vd);

	// Its own colour comes in with the depth of water, the scene under it goes.
	float sees = mix(1.0, exp(-thick / (clarity * mix(1.0, 0.35, murk))), shore);
	vec3 body = mix(mix(shallow.rgb, cold_shallow.rgb, cold), mix(deep.rgb, cold_deep.rgb, cold), smoothstep(0.0, deep_at, thick));
	body = mix(body, mix(murk_shallow.rgb, murk_deep.rgb, smoothstep(0.0, deep_at * 0.5, thick)), murk);

	// Foam: a band at the shore, broken up by the waves; on the sea it laps in and out.
	float edge = shore_foam;
	float brk = texture(wave_normal, uv * 2.7 + TIME * 0.02).r;
	float foam_amt = 1.0;
	if (lapping) {
		// The wash: a broad white edge as it runs up, thinning to a lace as it drains.
		float p = wash(wpos.xz, TIME).y;
		float rush = p < WASH_UP ? 1.0 : 1.0 - smoothstep(WASH_UP, WASH_UP + 0.35, p);
		edge *= 0.6 + 0.8 * rush;
		foam_amt = 0.55 + 0.45 * rush;
	}
	// A fringe of foam along the edge, thinning out from it: patchy (two noises), never a line
	// (a band by the depth traced the staircase of the ground's grid). Lakes and rivers none.
	float fringe = 1.0 - smoothstep(0.0, edge, max(vd, 0.0));
	float patchy = wv_noise(wpos.xz * 0.9 - TIME * 0.12) * 0.6 + brk * 0.4 + n.x * 0.3;
	float foam = smoothstep(0.75 - fringe * 0.45, 0.95 - fringe * 0.45, patchy) * fringe * foam_amt;
	if (!lapping) {
		foam = 0.0;          // (calm water: its edge's foam ran as thin white lines along the grid)
	}
	// A breaker's crest as it breaks, torn by the waves' pattern. Per pixel (worked out at the
	// grid's vertices, 4 m apart, the foam jumped from row to row as the crest came in).
	if (lapping) {
		float d = shore_at.x;
		float envb = smoothstep(0.12, 1.0, d) * (1.0 - smoothstep(2.5, 9.0, d)) * swell;
		if (envb > 0.001) {
			float ph = shore_phase(wpos.xz, shore_at.y, TIME);
			float c = 0.5 + 0.5 * cos(ph);
			float crest = envb * smoothstep(0.55, 0.95, c) * (1.0 - smoothstep(1.2, 3.5, d)) * smoothstep(-0.3, 0.3, sin(ph));
			foam = max(foam, crest * smoothstep(0.25, 0.6, brk + n.x * 0.4));
		}
	}
	if (carry > 0.001) {
		foam = max(foam, flecks(lc, sp) * carry * 0.5);       // (none at the banks)
	}
	if (ww > 0.01) {
		float p0 = fract(TIME * 0.2);
		vec2 wuv = lc / wave_scale * 2.5;
		float s = mix(texture(wave_normal, wuv - vec2(sp * 0.6 * p0, 0.0)).r,
			texture(wave_normal, wuv - vec2(sp * 0.6 * fract(p0 + 0.5), 0.0) + 0.29).r, abs(p0 - 0.5) * 2.0);
		// (over 1: rapids, broken white most of the way across)
		float wild = clamp(ww - 1.0, 0.0, 1.0);
		foam = max(foam, smoothstep(0.45 - 0.13 * wild, 0.75 - 0.18 * wild, s + n.y * 0.3) * min(ww, 1.0) * wa * 0.85);      // (less towards the banks)
	}
	foam = clamp(foam, 0.0, 1.0);

	// The light the water itself scatters is lit (ALBEDO); what's under it shines through as it
	// was (EMISSION: it's lit already), less of it at a slant (there the surface mirrors the sky
	// instead, the specular's part). Foam takes its brightness from the scene round it (lit as
	// itself, in dim lands it came out darker than the sand beside it).
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * shore;
	vec3 through = under * sees * (1.0 - fres * 0.7);
	float lum = max(dot(under, vec3(0.3, 0.5, 0.2)), 0.05);
	// (murky water's foam a dirty grey scum, not white)
	ALBEDO = body * (1.0 - sees) * (1.0 - foam) + mix(vec3(0.25), vec3(0.09, 0.09, 0.075), murk) * foam;
	EMISSION = mix(through, vec3(lum * mix(1.15, 0.55, murk)), foam);
	ROUGHNESS = mix(mix(0.5, 0.04, shore), 0.6, foam);
	METALLIC = 0.0;
	// Lakes and rivers fade into the distance like the land; the sea stays blue to the horizon.
	FOG = lapping ? vec4(0.0) : vec4(fog_tint, clamp(fog_at(length(VERTEX)), 0.0, 1.0));
	// (on lakes and rivers a third: the sun's glint was a bright patch that went along the water
	// with the camera as the hero walked; broader, rougher, only made it bigger)
	SPECULAR = mix(0.25 * shore * (lapping ? 1.0 : 0.3) * mix(1.0, 0.3, murk), 0.1, foam);       // (murky water: the sky's sheen paled it)         // (water reflects 2% straight down: 0.25; at a slant more, fresnel)
	ALPHA = 1.0;
	if (debug_view > 0) {
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		vec3 dv = vec3(0.0);
		if (debug_view == 1) {
			dv = vec3(fract(dbg_chunk.x / 192.0) * 1.5, fract(dbg_chunk.y / 192.0) * 1.5, 0.3);
		} else if (debug_view == 2) {
			dv = vec3(clamp(vd, 0.0, 1.0), clamp(shore_at.x / 5.0, 0.0, 1.0), clamp(thick / 10.0, 0.0, 1.0));
		} else if (debug_view == 3) {
			dv = vec3(foam);
		} else if (debug_view == 4) {
			dv = vec3(fract(shore_at.y / 20.0), clamp(-shore_at.y / 200.0, 0.0, 1.0), 0.0);
		} else {
			dv = vec3(fract(wb.y * 20.0), fract(behind * 2.0), 0.0);     // (5 cm bands of the bed, 0.5 m of distance)
		}
		EMISSION = dv;
	}
}
