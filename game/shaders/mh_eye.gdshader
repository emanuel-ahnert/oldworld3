shader_type spatial;
// The MakeHuman heroes' eyes (Humanoid.build): drawn here rather than from a little painted
// texture. The eyeball's UVs are projected from the front (tools/pipeline/mh_body.py): its middle
// at (0.5, 0.5), the iris out to IRIS in UV. A white that is not quite white (faint veins, shaded
// toward the lids), a fibrous iris in `iris` (darker at its rim, a lighter ring round the pupil,
// little crypts), a soft dark limbal ring, a round black pupil; all of it wet and glossy.
// `void_eyes`: entirely black, still wet (the warlock). `hidden`: not drawn (stealth, set_fade).

uniform vec3 iris : source_color = vec3(0.3, 0.42, 0.52);
uniform vec3 white = vec3(0.86, 0.83, 0.79);
uniform bool void_eyes = false;
uniform bool hidden = false;

const float IRIS = 0.2;
const float PUPIL = 0.072;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	if (hidden) {
		discard;
	}
	vec2 p = UV - 0.5;
	float r = length(p);
	float a = atan(p.y, p.x);
	vec3 col;
	if (void_eyes) {
		// Black through and through: only the wet shine on it shows it is an eye.
		col = vec3(0.012, 0.01, 0.012) + vec3(0.02, 0.005, 0.01) * smoothstep(0.3, 0.0, r);
	} else {
		// The white: ivory, a touch pink and darker out toward the lids, fine red veins
		// creeping in from the edges.
		vec3 sclera = white;
		sclera *= 1.0 - 0.35 * smoothstep(0.24, 0.46, r);
		sclera = mix(sclera, sclera * vec3(1.0, 0.82, 0.8), smoothstep(0.28, 0.45, r) * 0.6);
		float vein = 1.0 - abs(vnoise(vec2(a * 9.0, r * 7.0)) * 2.0 - 1.0);
		vein = pow(vein, 18.0) * smoothstep(0.27, 0.42, r);
		sclera = mix(sclera, vec3(0.62, 0.2, 0.2), vein * 0.45);
		// The iris: radial fibres (fine and coarse), crypts, a lighter warmer collarette round the
		// pupil, darker toward its rim.
		float t = clamp((r - PUPIL) / (IRIS - PUPIL), 0.0, 1.0);
		float fib = vnoise(vec2(a * 40.0, r * 6.0)) * 0.6 + vnoise(vec2(a * 95.0, r * 14.0)) * 0.4;
		float crypt = smoothstep(0.62, 0.8, vnoise(vec2(a * 14.0, r * 30.0))) * smoothstep(0.15, 0.4, t) * smoothstep(0.9, 0.6, t);
		vec3 ic = iris * (0.55 + 0.75 * fib);
		ic = mix(ic, iris * 0.35, crypt * 0.7);
		vec3 warm = mix(iris, vec3(0.75, 0.55, 0.28), 0.45) * 1.25;
		ic = mix(ic, warm * (0.7 + 0.5 * fib), smoothstep(0.35, 0.0, t) * 0.65);
		ic *= 1.0 - 0.55 * smoothstep(0.7, 1.0, t);
		// The limbal ring: a soft dark band where iris meets the white.
		float limbus = smoothstep(IRIS - 0.03, IRIS, r) * smoothstep(IRIS + 0.03, IRIS, r);
		col = mix(ic, sclera, smoothstep(IRIS - 0.004, IRIS + 0.012, r));
		col *= 1.0 - 0.6 * limbus;
		// The pupil, its edge a little soft.
		col = mix(vec3(0.008), col, smoothstep(PUPIL - 0.006, PUPIL + 0.004, r));
	}
	ALBEDO = col;
	METALLIC = 0.0;
	if (void_eyes) {
		// Black: a faint glint only (with the full wet shine they mirrored the sky and looked blue).
		ROUGHNESS = 0.45;
		SPECULAR = 0.05;
	} else {
		// Wet: glossy all over, the cornea over the iris glossier still.
		ROUGHNESS = mix(0.04, 0.12, smoothstep(IRIS, IRIS + 0.05, r));
		// (Over a dark iris less: the sky in it turned brown eyes grey.)
		float wet = mix(mix(0.3, 1.0, smoothstep(0.12, 0.35, dot(iris, vec3(0.3, 0.5, 0.2)))), 1.0, smoothstep(IRIS, IRIS + 0.03, r));
		SPECULAR = 0.65 * wet;
		CLEARCOAT = wet;
		CLEARCOAT_ROUGHNESS = 0.02;
	}
}
