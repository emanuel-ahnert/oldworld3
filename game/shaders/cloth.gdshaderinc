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
// A pattern in a second colour (Items.PATTERNS: the item's look), by kind:
// cloth 1 stripes, 2 checks, 3 an embroidered border, 4 parti-coloured (the halves), 5 wrapped
// strips (handwraps);
// leather 1 studs (rivets in rows), 2 tooled (a pressed lattice); plate 1 gilt edges,
// 2 etched bands; scale 1 rows of two colours.
uniform int pattern = 0;
// Hair: how much finer the strands and locks are (a whole number: the strands go round the head
// without a seam). Beards 4 (Humanoid: their strands were as coarse as the scalp's, in streaks).
uniform float hair_fine = 1.0;
uniform vec4 tint2 : source_color = vec4(0.7, 0.55, 0.25, 1.0);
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

// A beard (hair_fine > 2): thin toward its edge, down to the skin (it ended in a slab's rim, the
// cut planes' straight lines), and lumpy over the jaw (it lay smooth on it like a mask).
void vertex() {
	if (kind == 2 && hair_fine > 2.0) {
		float e = smoothstep(0.0, 0.12, COLOR.r);
		// (Lumps a few cm across: finer than the mesh, its triangles folded over, their dark
		// backs in patches.)
		float lump = vnoise(vec2(UV2.x * 26.0, UV2.y * 9.0), 26.0) * 0.65 + vnoise(vec2(UV2.x * 52.0, UV2.y * 17.0), 52.0) * 0.35 - 0.5;
		VERTEX += NORMAL * (-0.002 * (1.0 - e) + 0.006 * lump * e);
	}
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
		float hf = hair_fine;
		float wave = sin(ph * 26.0 * hf + th * 6.2831 * 3.0 * hf) * 0.006 / hf;
		vec2 lp = vec2((th + wave) * 28.0 * hf, ph * 2.5 * hf);
		float locks = fbm(lp, 28.0 * hf);
		float strands = texture(hair_tex, vec2((th + wave) * hf, ph * 5.0 / 8.0 * max(1.0, hf * 0.4))).r;      // (finer across, still long)
		if (hf > 2.0) {
			// A beard: short curls in tufts rather than long streaks, the strands less marked;
			// toward its edge it thins out in wisps along the hairs (a ragged line, the skin
			// showing between), not the cut's straight one.
			vec2 tp = vec2(th * 130.0, ph * 55.0);
			float tufts = fbm(tp, 130.0);
			float curl = vnoise(vec2(th * 520.0, ph * 190.0), 520.0);
			// Hairs as thin dashes down the beard (about 1.5 mm by 12 mm), in wisps; the closer to
			// the edge the fewer (thinning out to the skin, a soft ragged line).
			float hairs = vnoise(vec2(th * 380.0, ph * 26.0), 380.0);
			float wisp = vnoise(vec2(th * 180.0, ph * 16.0), 180.0);
			float k = keep(vec2(th * 380.0, ph * 26.0));
			float dense = smoothstep(0.0, 0.12, edge) * (0.75 + 0.5 * wisp);
			float hn = mix(0.5, hairs, k) * 0.65 + wisp * 0.35;
			if (hn > dense * 1.25 + 0.08 * (1.0 - k) || edge < 0.006) {
				discard;
			}
			c *= 0.85 + 0.14 * strands + 0.16 * (tufts - 0.5) + 0.1 * (curl - 0.5) * keep(vec2(th * 520.0, ph * 190.0));
			c *= mix(0.6, 1.0, smoothstep(0.0, 0.12, edge));         // thin at the edge: darker, the skin under it
			ROUGHNESS = 0.7;
			SPECULAR = 0.18;
			NORMAL = bump(n, VERTEX, tufts, 0.012);       // (gently: steeper, the light broke into dark patches)
		} else {
			c *= 0.72 + 0.4 * strands + 0.3 * (locks - 0.5);
			c *= mix(0.75, 1.0, smoothstep(0.0, 0.35, edge));
			if (edge < 0.4 * (1.0 - locks) - 0.06) {
				discard;                       // the hairline and the nape fray into tufts
			}
			ROUGHNESS = 0.62;
			SPECULAR = 0.22;
			NORMAL = bump(n, VERTEX, locks * 0.7 + strands * 0.3, 0.1);
		}
	} else if (kind == 3) {
		// Mail: rows of rings, each row offset by half a ring; dark between them (mail_tex, its
		// mipmaps average the rings further off).
		vec2 rp = UV * vec2(170.0, 250.0);
		float r = texture(mail_tex, rp / 4.0).r;
		c *= 0.28 + 0.9 * r;
		float mdark = 1.0 - smoothstep(0.12, 0.4, dot(tint.rgb, vec3(0.3, 0.5, 0.2)));
		c *= mix(vec3(1.0), vec3(1.12, 1.04, 0.86), mdark);
		METALLIC = mix(0.45, 0.12, mdark);          // (dark rings dull: they mirrored the sky blue)
		SPECULAR = mix(0.5, 0.22, mdark);
		ROUGHNESS = 0.55 + 0.3 * mdark;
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
		if (pattern == 1) {
			c = mix(c, tint2.rgb * (0.8 + 0.4 * rim), rim * 0.9);          // gilt along the rims
		} else if (pattern == 2) {
			// Etched: bands of fine scrollwork darkened into the steel, inside the rims.
			float band = (1.0 - smoothstep(0.16, 0.2, edge)) * smoothstep(0.1, 0.13, edge);
			vec2 ep = UV * vec2(90.0, 120.0);
			float scroll = step(0.55, sin(ep.x + 2.0 * sin(ep.y)) * 0.5 + 0.5) * keep(ep);
			c = mix(c, tint2.rgb * 0.7, band * (0.55 + 0.35 * scroll));
		}
		// Dark finishes (blackened, russet) are dull: polished, they mirrored the sky and read blue.
		float dark = 1.0 - smoothstep(0.12, 0.4, dot(tint.rgb, vec3(0.3, 0.5, 0.2)));
		c *= mix(vec3(1.0), vec3(1.12, 1.04, 0.86), dark);      // (and warmed: the sky's light still tinted it)
		METALLIC = mix(0.7, 0.15, dark);
		SPECULAR = mix(0.5, 0.22, dark);
		ROUGHNESS = clamp(0.33 + 0.12 * (g.r - 0.5) + 0.35 * dirt + 0.08 * mott - 0.08 * rim + 0.35 * dark, 0.2, 0.92);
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
		if (pattern == 1 && mod(floor(row / 2.0), 2.0) > 0.5) {
			c = tint2.rgb;                     // every other pair of rows in the second colour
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
		float stud = 0.0;
		float tool = 0.0;
		if (pattern == 1) {
			// Studs: round rivet heads in rows (the panels' grid, offset every other row).
			vec2 sg = UV * vec2(48.0, 66.0);
			sg.x += 0.5 * mod(floor(sg.y), 2.0);
			float d = length(fract(sg) - 0.5);
			stud = (1.0 - smoothstep(0.1, 0.14, d)) * keep(sg * 0.7);
			c = mix(c, tint2.rgb * (0.6 + 0.6 * (0.14 - d) / 0.14), stud);
		} else if (pattern == 2) {
			// Tooled: a diamond lattice pressed in, darker in the grooves.
			vec2 tg = UV * vec2(44.0, 60.0);
			float diag = min(abs(fract(tg.x + tg.y) - 0.5), abs(fract(tg.x - tg.y) - 0.5));
			tool = (1.0 - smoothstep(0.02, 0.05, diag)) * keep(tg);
			c *= 1.0 - 0.22 * tool;
		}
		c *= mix(0.7, 1.0, smoothstep(0.0, 0.2, edge));
		ROUGHNESS = mix(0.74 + 0.12 * grain - 0.1 * wear, 0.35, stud);
		METALLIC = 0.8 * stud;
		SPECULAR = 0.22;
		NORMAL = bump(n, VERTEX, grain * 0.15 + crease * 0.5 - seam * 0.6 + stud * 3.0 - tool * 0.8, 0.045);     // (stronger read as bark)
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
		// The pattern: woven or sewn in the second colour (keeps the weave's shading).
		float w0 = (COLOR.a - 0.5) * 0.95;          // m round the torso from the front middle
		float h0 = COLOR.b * 2.0;                    // m up
		vec3 c2 = tint2.rgb * (c / max(tint.rgb, vec3(0.02)));
		if (pattern == 1) {
			// Stripes 1.5 cm wide every 4.5 cm, up and down.
			vec2 st = vec2(w0 / 0.045, h0);
			float s = smoothstep(0.31, 0.34, abs(fract(st.x) - 0.5));
			float k = keep(st * 3.0);
			c = mix(c, c2, s * k + (1.0 - k) * 0.33);
		} else if (pattern == 2) {
			vec2 ck = vec2(w0, h0) / 0.05;
			float a = step(0.5, fract(ck.x));
			float b = step(0.5, fract(ck.y));
			float k = keep(ck * 2.0);
			c = mix(c, mix(c, c2, 0.5), abs(a - b) * k + (1.0 - k) * 0.25);
		} else if (pattern == 3) {
			// A broad embroidered border at the hem, the cuffs and the collar: a band in the second
			// colour with a zigzag of the first through it.
			float band = smoothstep(0.03, 0.06, edge) * (1.0 - smoothstep(0.5, 0.55, edge));
			vec2 zp = vec2((UV.x + UV.y) * 70.0, edge * 6.0);
			float zig = 1.0 - smoothstep(0.07, 0.12, abs(fract(zp.x + abs(fract(zp.y) - 0.5)) - 0.5));
			c = mix(c, mix(c2, c, zig * keep(zp) * 0.8), band);
		} else if (pattern == 4) {
			c = mix(c, c2, smoothstep(-0.004, 0.004, w0));      // parti-coloured: the left half
		} else if (pattern == 5) {
			// Handwraps: strips wound round the hand at a slant, each overlapping the next (a dark
			// edge, the strip lighter where it bulges).
			vec2 wp = vec2((UV.x * 0.6 + UV.y) * 150.0, 0.0);
			float f = fract(wp.x);
			float k = keep(wp);
			c *= mix(1.0, 0.72 + 0.38 * smoothstep(0.0, 0.6, f) - 0.3 * (1.0 - smoothstep(0.0, 0.08, f)), k);
		}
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
	// See-through by a screen-space dither, not blending: every part drops the same pixels, so
	// where two overlap (the belt over the trousers, the boots' tops) the front one shows or
	// nothing does (blended, the layers stacked up darker).
	{
		ivec2 q = ivec2(FRAGCOORD.xy) % 4;
		const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		if (fade_alpha <= (BAYER[q.y * 4 + q.x] + 0.5) / 16.0) {
			discard;
		}
	}
#endif
}
