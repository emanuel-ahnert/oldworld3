// Dense short grass round the hero (world/clutter.gd: _build_grass), patches of blades as
// MultiMesh instances. Each blade takes the ground's colour where it stands (the same land and
// noise as the terrain under it: shaders/meadow), dark at its foot (so it grows out of the
// ground, no seam) and lighter to its tip; it is lit as the ground (an up normal). None on the
// ground's worn patches (the terrain shader's own formula), fewer and then none toward the edge
// of the range. The wind (world/wind.gd, shaders/wind): the blades lean with it, harder as it
// blows harder, gusts rolling across the meadow with the air, a flutter in them.
//   INSTANCE_CUSTOM: r lush (Terrain.lush_at), g sunny, b height, a a random number
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/meadow.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"

global uniform float rain_wet;
uniform vec3 base : source_color = vec3(0.2, 0.31, 0.105);   // the zone's grass (as the terrain shows it)
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;   // Terrain._noise: the ground's own
uniform float bare = 0.5;
uniform float fade_start = 12.0;
uniform float fade_end = 25.0;
uniform vec2 center;               // the hero (Clutter: the grass is built round him, not the camera)

varying vec3 col;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 xz = origin.xz;
	// (from the hero: from the camera, some 8 m behind him, Medium's 14 m ended at his feet)
	float d = length(xz - center);
	// Thinner toward the edge, then gone (by its random number: no line where they end).
	float keep = 1.0 - smoothstep(fade_start, fade_end, d);
	float show = step(INSTANCE_CUSTOM.a, keep * 1.15 - 0.15) * (0.4 + 0.6 * keep);
	// The ground's noise here (terrain.gdshader: n_big, n_mid, clover), its worn patches.
	float n_big = textureLod(noise_tex, xz / 46.0, 1.0).r;
	float n_mid = textureLod(noise_tex, xz / 5.3 + vec2(0.31, 0.77), 0.0).r;
	float n_clover = textureLod(noise_tex, xz / 13.0 + vec2(0.53, 0.19), 0.0).r;
	float patch = smoothstep(0.66, 0.84, n_big * 0.75 + n_mid * 0.35) * bare;
	show *= 1.0 - smoothstep(0.1, 0.6, patch);
	VERTEX *= show;
	// The wind: leaning with it, more in the gusts rolling across, a flutter in them.
	float h = max(VERTEX.y, 0.0);
	float f = wind_force();
	float gust = wind_gust_at(xz);
	gust = gust * gust;
	float t = wind_time * 2.8 + xz.x * 0.9 + xz.y * 0.7;
	vec2 sway = wind_dir * (0.08 + 2.3 * f * (0.4 + gust)) + vec2(sin(t), cos(t * 0.8)) * (0.08 + 0.6 * f * (0.4 + gust));
	sway *= min(1.0, 1.6 / max(length(sway), 0.001));
	// (into the patch's own frame: turned and scaled; its rotation's transpose over its scale²)
	float sc2 = dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	VERTEX.xz += (transpose(mat3(MODEL_MATRIX)) * vec3(sway.x, 0.0, sway.y)).xz / sc2 * h * h * 2.2;
	VERTEX.y -= h * h * min(length(sway), 1.6) * 0.5;
	NORMAL = vec3(0.0, 1.0, 0.0);
	vec3 g = meadow_tint(base, INSTANCE_CUSTOM.r, INSTANCE_CUSTOM.g, n_big, n_mid, n_clover);
	// Dark at the foot (in the grass's own shade), lighter toward the tip, and in a gust (the
	// blades bent show their paler side).
	col = g * mix(0.62, 1.18, COLOR.r) * (1.0 + 0.12 * gust * COLOR.r);
}

void fragment() {
	// World up in view space, also on back faces (Godot flips their normal: dark blades).
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	// (wet with rain, like the ground under it: world/weather.gd)
	ALBEDO = mix(col, pow(col, vec3(1.2)) * 0.72, smoothstep(0.0, 0.5, rain_wet) * 0.55);
	ROUGHNESS = mix(0.9, 0.62, smoothstep(0.2, 0.8, rain_wet));
	SPECULAR = 0.2;
}
