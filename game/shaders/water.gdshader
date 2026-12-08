// All open water: lakes, rivers and the sea (Terrain.water_material). Instead of a see-through
// sheet laid over the ground (two of them overlapping, a river running into its lake, showed as
// a darker band, and each looked different over different ground), the water is worked out
// from what lies behind it: the scene under the surface (the screen, bent by the waves), dimmed
// and tinted by how much water lies over it (the depth buffer: clear in the shallows, then the
// water's own colour, deep blue far down), the sky's reflection on top (fresnel), foam where it
// laps on the shore. It is drawn whole (alpha 1): where two surfaces meet at one level they
// come out the same.
//   Rivers: UV2 their flow (m/s along the surface): the waves run downstream; UV.x 1 on white
//   water (where one runs down into its lake).
shader_type spatial;
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx, fog_disabled;

uniform sampler2D wave_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 shallow : source_color = vec4(0.16, 0.42, 0.4, 1.0);   // the water's colour in a few metres
uniform vec4 deep : source_color = vec4(0.03, 0.14, 0.22, 1.0);     // far down
uniform float clarity = 1.6;       // m of water that dim what's under it by about two thirds
uniform float deep_at = 9.0;       // m of water where it is all `deep`
uniform float wave_scale = 9.0;    // m per tile of the wave pattern
uniform float wave_depth = 0.6;    // how strongly the waves bend the light
uniform float refract = 0.035;     // how far they shift what's seen under them (of the screen)
uniform float shore_foam = 0.12;   // m of water at the edge that foams
uniform bool lapping = false;      // the sea: its foam comes and goes with the waves
uniform bool river = false;

// The sea in cold lands (the North): dark grey-green instead of turquoise, by how cold it is
// where it lies (the sea mesh's vertex colour, red; Terrain._cold_at).
uniform vec4 cold_shallow : source_color = vec4(0.17, 0.27, 0.29, 1.0);
uniform vec4 cold_deep : source_color = vec4(0.03, 0.07, 0.11, 1.0);

varying vec3 wpos;
varying float cold;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cold = lapping ? COLOR.r : 0.0;      // (lakes and rivers have no vertex colour: white)
}

// View-space distance to the opaque scene at a screen point.
float scene_depth(vec2 suv, mat4 inv_proj) {
	float d = texture(depth_tex, suv).r;
	vec4 v = inv_proj * vec4(suv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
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

void fragment() {
	vec2 uv = wpos.xz / wave_scale;
	vec3 n = waves(uv, UV2);
	// The waves' normal straight from the world's up (not through a normal map: that needs the
	// mesh's tangents, which the rivers' and the sea's lacked: flat mirrors beside wavy lakes).
	vec3 nw = normalize(vec3(n.x * wave_depth, max(n.z, 0.2), n.y * wave_depth));
	if (CAMERA_POSITION_WORLD.y < wpos.y) {
		nw = -nw;                      // (from under the water; not FRONT_FACING: the rivers' strips
	}                                  // are wound the other way round, they came out half as bright)
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	float surf = -VERTEX.z;
	float behind = scene_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	float thick0 = max(behind - surf, 0.0);
	// What is seen through it, shifted by the waves (more where it's deeper); not what stands in
	// front of the water (then straight through).
	vec2 ruv = SCREEN_UV + n.xy * refract * clamp(thick0 * 0.5, 0.0, 1.0);
	float behind_r = scene_depth(ruv, INV_PROJECTION_MATRIX);
	if (behind_r < surf) {
		ruv = SCREEN_UV;
		behind_r = behind;
	}
	float thick = max(behind_r - surf, 0.0);
	vec3 under = textureLod(screen_tex, ruv, 0.0).rgb;
	// The water's real depth here (straight down to the ground seen through it): towards the
	// shore everything fades in with it, not at the waterline at once (there the ground's 2 m
	// triangles showed as a hard, straight-edged line).
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vb = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
	vec3 wb = (INV_VIEW_MATRIX * vec4(vb.xyz / vb.w, 1.0)).xyz;
	float shore = smoothstep(0.0, 0.45, wpos.y - wb.y);

	// Its own colour comes in with the depth of water, the scene under it goes.
	float sees = mix(1.0, exp(-thick / clarity), shore);
	vec3 body = mix(mix(shallow.rgb, cold_shallow.rgb, cold), mix(deep.rgb, cold_deep.rgb, cold), smoothstep(0.0, deep_at, thick));

	// Foam: a band at the shore, broken up by the waves; on the sea it laps in and out.
	float edge = shore_foam;
	if (lapping) {
		edge *= 0.6 + 0.8 * (0.5 + 0.5 * sin(TIME * 1.3 + (wpos.x + wpos.z) * 0.05));
	}
	float brk = texture(wave_normal, uv * 2.7 + TIME * 0.02).r;
	float foam = (1.0 - smoothstep(0.0, edge, thick0)) * smoothstep(0.3, 0.6, brk + 0.2);
	if (river && UV.x > 0.01) {
		float s = texture(wave_normal, uv * 2.5 - UV2 * TIME * 0.12).r;
		float across = 1.0 - pow(abs(UV.y * 2.0 - 1.0), 2.0);      // (less towards the banks)
		foam = max(foam, smoothstep(0.45, 0.75, s + n.y * 0.3) * UV.x * across * 0.85);
	}
	foam = clamp(foam, 0.0, 1.0);

	// The light the water itself scatters is lit (ALBEDO); what's under it shines through as it
	// was (EMISSION: it's lit already), less of it at a slant (there the surface mirrors the sky
	// instead, the specular's part). Foam takes its brightness from the scene round it (lit as
	// itself, in dim lands it came out darker than the sand beside it).
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * shore;
	vec3 through = under * sees * (1.0 - fres * 0.7);
	float lum = max(dot(under, vec3(0.3, 0.5, 0.2)), 0.05);
	ALBEDO = body * (1.0 - sees) * (1.0 - foam) + vec3(0.25) * foam;
	EMISSION = mix(through, vec3(lum * 1.15), foam);
	ROUGHNESS = mix(mix(0.5, 0.04, shore), 0.6, foam);
	METALLIC = 0.0;
	SPECULAR = mix(0.25 * shore, 0.1, foam);         // (water reflects 2% straight down: 0.25; at a slant more, fresnel)
	ALPHA = 1.0;
}
