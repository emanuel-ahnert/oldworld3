// A large bird's skin (world/vulture_mesh.gd), drawn from its vertex colours: UV2.x says what it is
// (0 plain, 1 body feathers lapping like scales, 2 long flight feathers, 3 bare wrinkled skin, 4 down).
// UV: for the feathers in feathers (across, along to the tail), for skin and down about 1 per cm.
shader_type spatial;
render_mode cull_disabled;

varying flat float kind;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	kind = UV2.x;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float shade = 1.0;          // drawn over the colour
	float pale = 0.0;           // the feathers' worn, paler edge
	float h = 0.0;              // height, for the relief
	float blur = clamp(max(fwidth(UV.x), fwidth(UV.y)) * 1.6 - 0.25, 0.0, 1.0);      // (too small to see: its average)
	if (kind > 0.5 && kind < 1.5) {
		// Rows of feathers, each row half a feather over, its rounded tips lying on the next.
		float row = floor(UV.y);
		float fy = UV.y - row;
		float x0 = UV.x + 0.5 * mod(row - 1.0, 2.0);
		float dx = fract(x0) - 0.5;
		float tip = 0.62 * sqrt(max(0.0, 1.0 - 4.0 * dx * dx));
		vec2 id = vec2(floor(x0), row - 1.0);
		float t;
		float edge;
		if (fy < tip) {
			t = (fy + 1.0) / 1.62;
			edge = tip - fy;
		} else {
			float x1 = UV.x + 0.5 * mod(row, 2.0);
			dx = fract(x1) - 0.5;
			id = vec2(floor(x1), row);
			t = fy / 1.62;
			edge = 1.0;
			shade *= mix(0.42, 1.0, smoothstep(0.0, 0.3, fy - tip));          // (in the shadow of the one above)
		}
		pale = (1.0 - smoothstep(0.02, 0.2, edge)) * 0.5;
		shade *= mix(0.72, 1.12, t) * mix(0.8, 1.2, hash(id));
		shade *= 1.0 - 0.35 * (1.0 - smoothstep(0.015, 0.05, abs(dx)));                // the shaft
		shade *= 0.93 + 0.14 * step(0.5, fract((t * 9.0 + abs(dx) * 7.0)));           // the barbs
		h = t * 0.8 - dx * dx * 1.5;
	} else if (kind > 1.5 && kind < 2.5) {
		// A long feather for each whole UV.x.
		float dx = fract(UV.x) - 0.5;
		float id = floor(UV.x);
		shade *= mix(0.8, 1.2, hash(vec2(id, 3.0)));
		shade *= mix(0.55, 1.0, smoothstep(0.0, 0.16, 0.5 - abs(dx)));                // dark where they lap
		pale = (1.0 - smoothstep(0.02, 0.1, 0.5 + dx)) * 0.5;
		shade *= 1.0 - 0.4 * (1.0 - smoothstep(0.02, 0.06, abs(dx + 0.12)));
		shade *= 0.9 + 0.2 * step(0.5, fract(UV.y * 5.0 + abs(dx + 0.12) * 4.0));
		shade *= 0.85 + 0.3 * noise(vec2(id * 7.0, UV.y * 2.0));
		h = 0.5 - dx * dx * 2.0;
	} else if (kind > 2.5 && kind < 3.5) {
		// Folds round the neck, blotches, sparse bristles.
		float folds = noise(vec2(UV.x * 0.35, UV.y * 1.7 + noise(UV * 0.5) * 1.5));
		shade *= mix(0.68, 1.1, smoothstep(0.2, 0.65, folds));
		c = mix(c, c * vec3(1.05, 0.62, 0.6), smoothstep(0.5, 0.8, noise(UV * 0.45 + 9.0)) * 0.7);
		shade *= 1.0 - 0.35 * step(0.955, hash(floor(UV * 5.0)));
		h = folds * 0.7;
	} else if (kind > 3.5) {
		// Down: tufts and strands.
		float n = noise(UV * vec2(2.2, 0.9)) * 0.6 + noise(UV * vec2(6.0, 2.0)) * 0.4;
		shade *= mix(0.55, 1.15, smoothstep(0.2, 0.75, n));
		h = n;
	}
	c = mix(c, mix(c, vec3(0.36, 0.27, 0.17), 0.6), pale * (1.0 - blur));
	ALBEDO = c * mix(shade, 0.9, blur);
	// The relief: the normal tilted along the height's slope on the screen.
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	vec3 slope = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * 0.007 * (1.0 - blur);
	NORMAL = normalize(abs(det) * NORMAL - slope);
	ROUGHNESS = kind > 2.5 && kind < 3.5 ? 0.55 : (kind < 0.5 ? 0.35 : 0.8);
	SPECULAR = 0.3;
}
