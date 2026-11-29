// Clothes and hair on the MakeHuman bodies (tools/pipeline/mh_body.py shells), all procedural.
// The shells bring: UV (the body's own, about even texel density: the weave and wrinkles tile in
// it), COLOR.r = distance to the border (0..1 over 6 cm: hems, cuffs, the hairline), COLOR.g =
// how open the spot is (ambient occlusion against the body), and for hair UV2 = (around the
// head, down from the crown), COLOR.a = the angle round the torso (0.5 the front middle).
// kind 0 cloth, 1 leather, 2 hair, 3 mail, 4 plate, 5 scale.
// (Hull pieces, boots, gauntlets and plate, have no UVs: their pattern stays plain.)
// Bumps without tangents (some shells have none): the normal is tilted by the height's screen
// derivatives (Mikkelsen's bump mapping).
// (The body of shaders/cloth and shaders/cloth_fade.)

uniform vec4 tint : source_color = vec4(0.5, 0.4, 0.3, 1.0);
uniform int kind = 0;
uniform bool front_seam = false;
uniform float fade_alpha = 1.0;          // cloth_fade: see-through (stealth)
uniform bool lames = false;              // plate: bands drawn on (unused: the plate skirt has real bands)
// Detail textures (tools/pipeline/detail_textures.py), mipmapped: the fine patterns stay right at
// every distance (computed per pixel they shimmered, or, faded out, looked like plastic).
uniform sampler2D mail_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hair_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// How much of a pattern of this frequency survives at this pixel's footprint: whole down to about
// three pixels a cycle, gone at a little over one (no shimmer; earlier it looked flat).
float keep(vec2 p) {
	return 1.0 - smoothstep(0.35, 0.8, max(fwidth(p.x), fwidth(p.y)));
}

// Value noise, periodic in x with period `per` lattice cells (hair: no seam round the head).
float vnoise(vec2 p, float per) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, per);
	float x1 = mod(i.x + 1.0, per);
	float a = hash(vec2(x0, i.y));
	float b = hash(vec2(x1, i.y));
	float c = hash(vec2(x0, i.y + 1.0));
	float d = hash(vec2(x1, i.y + 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Each octave fades to its mean where it gets too fine for the pixel (the finer ones flickered
// at a distance and at low resolution).
float fbm(vec2 p, float per) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * mix(0.5, vnoise(p, per), keep(p));
		p *= 2.03;
		per *= 2.0;
		a *= 0.5;
	}
	return s;
}

vec3 bump(vec3 n, vec3 pos, float h, float k) {
	vec3 dpdx = dFdx(pos);
	vec3 dpdy = dFdy(pos);
	float dhdx = dFdx(h);
	float dhdy = dFdy(h);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhdx * r1 + dhdy * r2);
	return normalize(abs(det) * n - k * grad);
}


void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float edge = COLOR.r;
	float open = COLOR.g;
	vec3 c = tint.rgb;
	if (kind == 2) {
		// Hair: strands running down from the crown, gathered in locks, a ragged edge.
		float th = UV2.x;
		float ph = UV2.y;
		float wave = sin(ph * 26.0 + th * 6.2831 * 3.0) * 0.006;
		vec2 lp = vec2((th + wave) * 28.0, ph * 2.5);
		float locks = fbm(lp, 28.0);
		float strands = texture(hair_tex, vec2(th + wave, ph * 5.0 / 8.0)).r;
		c *= 0.72 + 0.4 * strands + 0.3 * (locks - 0.5);
		c *= mix(0.75, 1.0, smoothstep(0.0, 0.35, edge));
		if (edge < 0.4 * (1.0 - locks) - 0.06) {
			discard;                       // the hairline and the nape fray into tufts
		}
		ROUGHNESS = 0.62;
		SPECULAR = 0.22;
		NORMAL = bump(n, VERTEX, locks * 0.7 + strands * 0.3, 0.1);
	} else if (kind == 3) {
		// Mail: rows of rings, each row offset by half a ring; dark between them (mail_tex, its
		// mipmaps average the rings further off).
		vec2 rp = UV * vec2(170.0, 250.0);
		float r = texture(mail_tex, rp / 4.0).r;
		c *= 0.28 + 0.9 * r;
		METALLIC = 0.45;
		ROUGHNESS = 0.55;
		NORMAL = bump(n, VERTEX, r, 0.12 * keep(rp));     // (the relief only while a ring has a few pixels: it glittered)
	} else if (kind == 4) {
		// Plate: steel with a rolled rim along every edge and a groove inside it; on the skirt
		// (lames) overlapping bands, from the rest height (COLOR.b).
		float hgt = COLOR.b * 2.0;
		float lame = fract(hgt / 0.075);
		float groove = (1.0 - smoothstep(0.0, 0.09, lame)) * float(lames);
		float rim = 1.0 - smoothstep(0.03, 0.07, edge);
		float inner = (1.0 - smoothstep(0.08, 0.12, edge)) * (1.0 - rim);
		float mott = fbm(vec2(hgt * 30.0, edge * 8.0 + COLOR.g * 5.0), 1e6);
		// Worn steel (grit_tex): brushed streaks, pits and scratches with dirt in them, patches
		// of wear; polished where nothing collects, so it shines (it was dull, like plastic).
		vec3 g = texture(grit_tex, UV * vec2(2.5, 3.5)).rgb;
		float dirt = g.g * 0.8 + 0.25 * smoothstep(0.55, 0.9, g.b) + 0.2 * inner + 0.3 * groove;
		c *= 0.86 + 0.12 * mott + 0.3 * rim - 0.4 * inner - 0.45 * groove + 0.14 * (g.r - 0.5);
		c *= 1.0 - 0.45 * clamp(dirt, 0.0, 1.0);
		c *= vec3(1.06, 1.0, 0.9);                    // (a little warm: the sky's reflection turned it blue)
		METALLIC = 0.7;
		ROUGHNESS = clamp(0.33 + 0.12 * (g.r - 0.5) + 0.35 * dirt + 0.08 * mott - 0.08 * rim, 0.2, 0.85);
		NORMAL = bump(n, VERTEX, rim - inner - groove, 0.35);      // (the pits not in the relief: they glittered)
	} else if (kind == 5) {
		// Scale armour: rows of domed scales hanging down, each row half a scale over, a dark
		// outline round each (from the height and the angle round the torso).
		float hgt = COLOR.b * 2.0;
		vec2 sp = vec2(COLOR.a * 0.95 / 0.026, hgt / 0.021);
		float fade = keep(sp);
		float row = floor(sp.y);
		float x = sp.x + 0.5 * mod(row, 2.0);
		vec2 f = vec2(fract(x), fract(sp.y));
		float d1 = length(vec2(f.x - 0.5, f.y - 1.0)) / 0.8;
		float h;
		float outline;
		if (d1 < 1.0) {
			h = 1.0 - d1;
			outline = smoothstep(0.82, 1.0, d1);
		} else {
			float d2 = length(vec2(fract(x + 0.5) - 0.5, f.y)) / 0.8;
			h = max(0.0, 1.0 - d2);
			outline = smoothstep(0.82, 1.0, d2);
		}
		c *= mix(0.75, 0.45 + 0.8 * h - 0.55 * outline, fade);
		METALLIC = 0.35;                       // (more: the sky's blue on every scale)
		ROUGHNESS = 0.5;
		NORMAL = bump(n, VERTEX, h - outline * 0.5, 0.2 * fade);
	} else if (kind == 1) {
		// Leather: tanned hide, not a smooth skin: a pebbled grain, darker creases, lighter worn
		// patches, panels with stitched seams, darker at the edges; matte.
		vec2 gp = UV * 240.0;
		float grain = mix(0.5, fbm(gp, 1e6), keep(gp));
		float crease = fbm(UV * vec2(16.0, 28.0), 1e6);
		float wear = fbm(UV * 5.0 + 7.0, 1e6);
		c *= 0.86 + 0.16 * grain;
		c *= 0.9 + 0.2 * smoothstep(0.4, 0.75, wear);
		c *= 1.0 - 0.2 * smoothstep(0.55, 0.78, crease);
		vec2 panel = abs(fract(UV * vec2(5.0, 7.0)) - 0.5);
		float seam = smoothstep(0.465, 0.49, max(panel.x, panel.y));
		vec2 sdp = UV * 260.0;
		float stitch = (1.0 - smoothstep(0.42, 0.45, max(panel.x, panel.y))) * smoothstep(0.4, 0.42, max(panel.x, panel.y))
			* step(0.5, fract(sdp.x + sdp.y)) * keep(sdp);
		c *= 1.0 - 0.3 * seam - 0.25 * stitch;
		c *= mix(0.7, 1.0, smoothstep(0.0, 0.2, edge));
		ROUGHNESS = 0.74 + 0.12 * grain - 0.1 * wear;
		SPECULAR = 0.22;
		NORMAL = bump(n, VERTEX, grain * 0.15 + crease * 0.5 - seam * 0.6, 0.045);     // (stronger read as bark)
	} else {
		// Cloth: a faint weave, soft wrinkles, mottling, a hem with a row of stitches.
		vec2 wuv = UV * 400.0;
		float fade = keep(wuv);
		float weave = (sin(wuv.x * 6.2831) * sin(wuv.y * 6.2831)) * fade;
		float wrinkle = fbm(UV * vec2(7.0, 11.0), 1e6);
		float mottle = fbm(UV * 3.0 + 3.1, 1e6);
		c *= 0.94 + 0.1 * (mottle - 0.5) + 0.04 * weave;
		c *= 0.9 + 0.2 * wrinkle;
		float hem = 1.0 - smoothstep(0.18, 0.24, edge);
		c *= 1.0 - 0.15 * hem;
		vec2 dp = vec2((UV.x + UV.y) * 200.0);
		float stitch_row = 1.0 - smoothstep(0.0, 0.03, abs(edge - 0.3));
		float dash = step(0.5, fract(dp.x)) * keep(dp);
		c = mix(c, c * 0.6, stitch_row * dash);
		if (front_seam) {
			// The robe: a darker placket down the front with a seam in the middle and stitched
			// edges; a lighter trim band along the hem, the cuffs and the collar.
			float w = abs(COLOR.a - 0.5) * 0.95;          // m round the torso from the front middle
			float hgt = COLOR.b * 2.0;
			float placket = 1.0 - smoothstep(0.019, 0.022, w);
			c = mix(c, c * 0.7, placket);
			c *= 1.0 - 0.45 * (1.0 - smoothstep(0.001, 0.0035, w));
			vec2 sp2 = vec2(hgt * 110.0);
			float stitch2 = step(0.5, fract(sp2.x)) * (1.0 - smoothstep(0.0, 0.0025, abs(w - 0.016))) * keep(sp2);
			c *= 1.0 - 0.35 * stitch2;
			float trim = smoothstep(0.02, 0.05, edge) * (1.0 - smoothstep(0.17, 0.21, edge));
			c = mix(c, c * 1.45 + vec3(0.05, 0.04, 0.0), trim * 0.85);
		}
		ROUGHNESS = 0.95;
		SPECULAR = 0.2;
		NORMAL = bump(n, VERTEX, wrinkle, 0.06);
	}
	c *= mix(0.55, 1.0, open);             // shut-in spots (armpits, inner arms) darker
	if (!FRONT_FACING) {
		c *= 0.5;                          // the inside of a sleeve or collar
	}
	ALBEDO = c;
#ifdef FADE
	ALPHA = fade_alpha;
#endif
}
