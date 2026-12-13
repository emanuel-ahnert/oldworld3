// The sea's waves, shared by the water (shaders/water: its surface rises and falls) and the
// ground (shaders/terrain: the sand the wash runs up wet, shining where it has just drained),
// so the two agree to the frame. All of it from world positions, the shore distance (Terrain
// _coast: m from the shore, + inland, - out to sea) and TIME: two zones meet without a seam.

const float SEA_LEVEL_W = -6.0;          // Terrain.SEA_LEVEL
const float SHORE_PERIOD = 7.5;          // s between breakers
const float SHORE_LEN = 15.0;            // m between them coming in
const float WASH_UP = 0.22;              // of a cycle the wash takes to run up (then drains)

float wv_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Smooth value noise, 0..1.
float wv_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(wv_hash(i), wv_hash(i + vec2(1.0, 0.0)), u.x),
		mix(wv_hash(i + vec2(0.0, 1.0)), wv_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// The breakers' phase (radians): their crests run in square to the shore (along the shore
// distance), not all at once along a beach (noise, ~60 m).
float shore_phase(vec2 xz, float coast, float t) {
	return TAU * (t / SHORE_PERIOD - coast / SHORE_LEN + wv_noise(xz / 60.0) * 1.7);
}

// How far up (m over the sea's level) the wash runs on this beach: 0.1-0.22 m (on a gentle
// beach, 1 in 80, 8-18 m up the sand).
float wash_reach(vec2 xz) {
	return 0.1 + 0.12 * wv_noise(xz / 37.0 + 11.0);
}

// The wash now: x the water's height over the sea's level on the beach (a little under it when
// it has drained, -0.05), y where in its cycle it is (0..1: running up till WASH_UP, then out).
vec2 wash(vec2 xz, float t) {
	float p = fract(shore_phase(xz, 0.0, t) / TAU);
	float a = wash_reach(xz);
	float f = p < WASH_UP ? sin(p / WASH_UP * 1.5708) : pow(1.0 - (p - WASH_UP) / (1.0 - WASH_UP), 1.7);
	return vec2(-0.05 + (a + 0.05) * f, p);
}

// Seconds since the water last left ground at height h over the sea's level (0 while under
// it; large where it never comes).
float since_wet(vec2 xz, float h, float t) {
	float a = wash_reach(xz);
	vec2 w = wash(xz, t);
	if (h <= w.x) {
		return 0.0;
	}
	if (h >= a) {
		return 1e4;
	}
	// The draining branch reaches h at q = 1 - r^(1/1.7) of it.
	float r = clamp((h + 0.05) / (a + 0.05), 0.0, 1.0);
	float ph = WASH_UP + (1.0 - WASH_UP) * (1.0 - pow(r, 1.0 / 1.7));
	float p = w.y;
	float cyc = p >= ph ? p - ph : p + 1.0 - ph;
	return cyc * SHORE_PERIOD;
}
