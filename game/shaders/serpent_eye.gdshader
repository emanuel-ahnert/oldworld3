// A serpent's eye (Serpent): a wet golden iris, darker at its rim, with a black pupil, a vertical
// slit (the sand viper) or round (the cobra). Built looking along +Z.
shader_type spatial;

uniform vec3 iris : source_color = vec3(0.85, 0.62, 0.12);
uniform bool slit = true;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec3 p = normalize(lp);
	vec3 col = iris * (0.75 + 0.35 * p.y);
	col *= mix(0.45, 1.0, smoothstep(0.0, 0.55, p.z));          // (darker toward its rim)
	float pupil;
	if (slit) {
		float w = 0.16 * sqrt(max(0.0, 1.0 - p.y * p.y / 0.75));
		pupil = (1.0 - smoothstep(w * 0.75, w, abs(p.x))) * step(0.0, p.z);
	} else {
		pupil = (1.0 - smoothstep(0.3, 0.36, length(p.xy))) * step(0.0, p.z);
	}
	col = mix(col, vec3(0.01), pupil);
	ALBEDO = col;
	EMISSION = col * 0.18 * (1.0 - pupil);
	ROUGHNESS = 0.12;
	SPECULAR = 0.9;
}
