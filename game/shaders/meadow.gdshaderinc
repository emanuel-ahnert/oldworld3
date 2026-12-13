// The meadow's colour over the land: the ground (terrain.gdshader) and the dense grass on it
// (clutter.gdshader, its blades) alike, so the blades stand in the ground's own colour.
//   lush: 0..1, 0.5 on even ground, more in hollows (and by the water), less on ridges
//         (Terrain.lush_at, the ground's vertex colour alpha and the blades' instance alpha)
//   sunny: -1..1, how far the ground faces the midday sun (slopes facing it dry out)
//   n_big, n_mid, n_clover: noise_tex at 46 m, 5.3 m and 13 m (meadow_noise)

const vec2 SUNNY_DIR = vec2(-0.57, 0.82);       // (toward the sun's midday side, flat)

float meadow_sunny(vec3 n) {
	return clamp(dot(n.xz, SUNNY_DIR) * 3.0, -1.0, 1.0);
}

vec3 meadow_tint(vec3 g, float lush, float sunny, float n_big, float n_mid, float n_clover) {
	// Broad shifts across the meadow, warmer and cooler greens over tens of metres.
	g *= mix(vec3(0.82, 0.96, 0.86), vec3(1.12, 1.04, 0.76), smoothstep(0.3, 0.7, n_big));
	// Dry, yellowish grass: in patches, on ridges and on the slopes the sun bakes.
	float dry = smoothstep(0.52, 0.74, n_big) * 0.7;
	dry = max(dry, smoothstep(0.42, 0.18, lush) * 0.55 + max(sunny, 0.0) * 0.3 * smoothstep(0.65, 0.4, lush));
	dry = clamp(dry, 0.0, 0.75);
	g = mix(g, g * vec3(1.14, 1.03, 0.64), dry);
	// Lush: deeper, cooler green in the hollows and by the water.
	float wet = smoothstep(0.55, 0.85, lush) * (1.0 - dry);
	g = mix(g, g * vec3(0.76, 0.9, 0.76), wet * 0.75);
	// Clover: darker, bluer patches of a few metres.
	float cl = smoothstep(0.5, 0.66, n_clover) * (1.0 - dry);
	g = mix(g, g * vec3(0.66, 0.82, 0.8), cl * 0.85);
	return g * mix(0.8, 1.06, n_mid);
}
