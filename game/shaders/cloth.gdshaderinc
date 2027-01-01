// Clothes and hair on the MakeHuman bodies (tools/pipeline/mh_body.py shells), all procedural.
// The shells bring: UV (the body's own, about even texel density: the weave and wrinkles tile in
// it), COLOR.r = distance to the border (0..1 over 6 cm: hems, cuffs), COLOR.g =
// how open the spot is (ambient occlusion against the body), COLOR.a = the
// angle round the torso (0.5 the front middle). Hair brings its own (kind 2 below).
// kind 0 cloth, 1 leather, 2 hair, 3 mail, 4 plate, 5 scale, 6 feathers, 7 beadwork, 8 buckskin
// (and its fringe), 9 a breastplate of bone pipes, 10 the Embroidered Robe (tools/pipeline/mh_robe.py),
// 11 horn (fangs, claws, bones), 12 a raw hide, 13 ice, 14 rags (the creatures': mh_creature_gear.py).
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
// strips (handwraps), 6 a mummy's bandages;
// leather 1 studs (rivets in rows), 2 tooled (a pressed lattice); plate 1 gilt edges,
// 2 etched bands; scale 1 rows of two colours.
uniform int pattern = 0;
uniform vec4 tint2 : source_color = vec4(0.7, 0.55, 0.25, 1.0);
// Detail textures (tools/pipeline/detail_textures.py), mipmapped: the fine patterns stay right at
// every distance (computed per pixel they shimmered, or, faded out, looked like plastic).
uniform sampler2D mail_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bead_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D thread_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D strand_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// How much of a pattern of this frequency survives at this pixel's footprint: whole down to about
// five pixels a cycle, gone at two (finer than that a pixel can't show it, only flicker).
float keep(vec2 p) {
	return 1.0 - smoothstep(0.2, 0.5, max(fwidth(p.x), fwidth(p.y)));
}

// Textures of fine patterns are read a little blurrier than the renderer would: below full
// resolution it picks sharper mipmaps (for the upscaling), which flicker on these.
const float SOFTER = 0.7;
const float MAIL_SOFTER = 1.0;          // (its gradients below: twice the pixel's)
const float MAIL_MEAN = 0.34;           // (mail_tex over all)

// A long robe's skirt in the two clips that show most (RobeLegs, tools/pipeline/robe_sim.py): how far the simulated
// cloth is from where the bones put it, a tile a frame (the angle round the body across, the height down),
// under all those the same number of tiles of its normals. skirt: one's phase and share, the other's.
// skirt_sway: how far the hem swings after the body (m, x and z) and turns after it (radians).
uniform sampler2D skirt_a : hint_default_black, filter_nearest, repeat_disable;
uniform sampler2D skirt_b : hint_default_black, filter_nearest, repeat_disable;
uniform vec4 skirt = vec4(0.0);
uniform vec3 skirt_sway = vec3(0.0);
uniform float skirt_size = 1.0;           // this body's legs to the simulated one's
const float ROBE_TOP = 1.06;
const float ROBE_FOOT = 0.06;
const int ROBE_ROWS = 28;

// One tile's value between its four texels; the angle goes round.
vec3 skirt_tile(sampler2D tex, int row0, vec2 at) {
	int w = textureSize(tex, 0).x;
	ivec2 i = ivec2(floor(at));
	vec2 f = at - vec2(i);
	int x0 = (i.x + w) % w;
	int x1 = (i.x + 1 + w) % w;
	int y0 = row0 + clamp(i.y, 0, ROBE_ROWS - 1);
	int y1 = row0 + clamp(i.y + 1, 0, ROBE_ROWS - 1);
	return mix(mix(texelFetch(tex, ivec2(x0, y0), 0).rgb, texelFetch(tex, ivec2(x1, y0), 0).rgb, f.x),
		mix(texelFetch(tex, ivec2(x0, y1), 0).rgb, texelFetch(tex, ivec2(x1, y1), 0).rgb, f.x), f.y);
}

void skirt_at(sampler2D tex, float phase, vec2 at, out vec3 off, out vec3 nrm) {
	int n = textureSize(tex, 0).y / ROBE_ROWS / 2;
	float t = phase * float(n);
	int a = int(floor(t)) % n;
	int b = (a + 1) % n;
	float f = fract(t);
	off = mix(skirt_tile(tex, a * ROBE_ROWS, at), skirt_tile(tex, b * ROBE_ROWS, at), f);
	nrm = mix(skirt_tile(tex, (n + a) * ROBE_ROWS, at), skirt_tile(tex, (n + b) * ROBE_ROWS, at), f);
}

void vertex() {
	if (skirt.y + skirt.w > 0.0) {
		float hgt = COLOR.b * 2.0 / skirt_size;        // (the sleeves beside it: marked 2 m up, robe_mark.py)
		float on = smoothstep(ROBE_TOP, ROBE_TOP - 0.12, hgt);
		if (on > 0.0) {
			vec2 at = vec2(COLOR.a * float(textureSize(skirt_a, 0).x) - 0.5, (ROBE_TOP - hgt) / (ROBE_TOP - ROBE_FOOT) * float(ROBE_ROWS - 1));
			vec3 o1 = vec3(0.0);
			vec3 o2 = vec3(0.0);
			vec3 n1 = NORMAL;
			vec3 n2 = NORMAL;
			if (skirt.y > 0.0) {
				skirt_at(skirt_a, skirt.x, at, o1, n1);
			}
			if (skirt.w > 0.0) {
				skirt_at(skirt_b, skirt.z, at, o2, n2);
			}
			VERTEX += (o1 * skirt.y + o2 * skirt.w) * skirt_size;
			float low = clamp((ROBE_TOP - hgt) / (ROBE_TOP - ROBE_FOOT), 0.0, 1.0);
			low *= low * on * (skirt.y + skirt.w);
			vec2 out_ = normalize(VERTEX.xz + 1e-5);
			float to = dot(skirt_sway.xy, out_);
			VERTEX.xz += ((skirt_sway.xy - out_ * min(to, 0.0) * 0.75) * skirt_size + vec2(VERTEX.z, -VERTEX.x) * skirt_sway.z) * low;     // (toward the legs only a little)
			vec3 nn = n1 * skirt.y + n2 * skirt.w;
			nn *= dot(nn, NORMAL) < 0.0 ? -1.0 : 1.0;
			if (kind == 10 && int(floor((1.0 - UV.y) / 2.0)) == 1) {
				VERTEX -= normalize(nn) * 0.014 * on * (skirt.y + skirt.w);     // (the Embroidered Robe's under skirt: kept under)
			}
			NORMAL = normalize(mix(NORMAL, normalize(nn + NORMAL * 1e-4), on * (skirt.y + skirt.w)));
		}
	}
	if (kind == 9) {
		// The breastplate: its pipes up close; from where a pipe is under four pixels high the sheet
		// (UV.x >= 2), the other one folded up.
		float px = -(MODELVIEW_MATRIX * vec4(0.0, 1.3, 0.0, 1.0)).z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		bool far = px > 0.0132 / 4.0;
		if ((UV.x >= 2.0 && !far) || (UV.x < 1.0 && far)) {
			VERTEX = vec3(0.0, 1.3, 0.0);
		}
	}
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

// The same with the height one pixel to the right and one down given: dFdx and dFdy are one value for
// two by two pixels, and a fine relief jumped as those blocks moved over it.
vec3 bump_to(vec3 n, vec3 pos, float h, float hx, float hy, float k) {
	vec3 dpdx = dFdx(pos);
	vec3 dpdy = dFdy(pos);
	vec3 r1 = cross(dpdy, n);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * ((hx - h) * r1 + (hy - h) * cross(n, dpdx));
	return normalize(abs(det) * n - k * grad);
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float edge = COLOR.r;
	float open = COLOR.g;
	vec3 c = tint.rgb;
	if (kind == 2) {
		// Hair and beards (tools/pipeline/mh_hair.py): the skin's patch in layers (COLOR.b, 0 the
		// skin, 1 the tips), COLOR.r how dense the hair grows, COLOR.a how much the outer layers
		// thin out. Each layer shows only the hairs that reach it (strand_tex.r, evenly spread, so
		// far off, blurred to its middle, the solid part stays solid): thinning out hair by hair
		// at the edge and at the outline.
		float h = COLOR.b;
		vec3 b = texture(strand_tex, UV2).rgb;
		float lock = texture(strand_tex, UV2 * vec2(0.37, 0.29) + 0.17).b;       // (broader locks: no repeat to be seen)
		float cover = smoothstep(0.0, 0.9, edge) * (1.0 - COLOR.a * pow(h, 1.4));
		if (b.r * 0.85 + lock * 0.15 < 1.0 - cover * 1.04) {
			discard;
		}
		// Dark down between the hairs, lighter at the tips; each hair its own shade, the tufts
		// apart from each other.
		c = c * 1.15 + vec3(0.010, 0.008, 0.006);
		c *= mix(0.42, 1.2, smoothstep(0.0, 0.8, h)) * (0.72 + 0.56 * b.g) * (0.82 + 0.36 * b.b) * (0.86 + 0.28 * lock) * open;
		c *= mix(vec3(1.0), vec3(1.12, 0.98, 0.86), b.g * h);
		ROUGHNESS = 0.62;
		// (Black hair shines less: it mirrored the sky and looked blue.)
		SPECULAR = (0.12 + 0.2 * h * b.g) * mix(0.3, 1.0, smoothstep(0.03, 0.12, dot(tint.rgb, vec3(0.3, 0.5, 0.2))));
		// (Each hair catches the light its own way.)
		NORMAL = normalize(n + vec3(1.0, 0.0, 0.0) * (b.g - 0.5) * 0.7 + (b.b - 0.5) * 0.3 * vec3(0.0, 1.0, 0.0));
	} else if (kind == 3) {
		// Mail: rows of rings, each row offset by half a ring; dark between them (mail_tex, its
		// mipmaps average the rings further off).
		vec2 rp = UV * vec2(170.0, 250.0);
		// With the distance (the size of a pixel there, in m) the rings blend into their mean and lose
		// their relief, and what shines gets duller: at a few metres they flickered on arms and legs.
		// Evenly over the whole body: by the rings' own size, which differs from spot to spot, they
		// stayed in patches.
		float pixel = -VERTEX.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		float near = 1.0 - smoothstep(0.0022, 0.0055, pixel);
		float r = mix(MAIL_MEAN, texture(mail_tex, rp / 4.0, MAIL_SOFTER).r, 0.1 + 0.9 * near);
		c *= 0.28 + 0.9 * r;
		float mdark = 1.0 - smoothstep(0.12, 0.4, dot(tint.rgb, vec3(0.3, 0.5, 0.2)));
		c *= mix(vec3(1.0), vec3(1.12, 1.04, 0.86), mdark);
		METALLIC = mix(0.45, 0.12, mdark);          // (dark rings dull: they mirrored the sky blue)
		SPECULAR = mix(0.5, 0.22, mdark);
		ROUGHNESS = 0.55 + 0.3 * mdark + 0.12 * (1.0 - near) * (1.0 - mdark);
		if (near > 0.0) {
			vec2 gx = dFdx(rp), gy = dFdy(rp);
			float h0 = textureGrad(mail_tex, rp / 4.0, gx * 0.5, gy * 0.5).r;
			NORMAL = bump_to(n, VERTEX, h0, textureGrad(mail_tex, (rp + gx) / 4.0, gx * 0.5, gy * 0.5).r,
				textureGrad(mail_tex, (rp + gy) / 4.0, gx * 0.5, gy * 0.5).r, 0.12 * near * keep(rp));
		} else {
			NORMAL = n;
		}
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
	} else if (kind == 6) {
		// Eagle feathers (tools/pipeline/mh_headdress.py, its UVs): white (tint) with dark tips
		// (tint2), barbs slanting up from the quill, parted here and there; red cloth round the
		// foot. Beside them the down at their feet and the ermine tails.
		vec2 fuv = vec2(UV.x, 1.0 - UV.y);                   // (glTF's v runs the other way)
		float part = floor(fuv.x);
		float x = fract(fuv.x) * 2.0 - 1.0;
		float v = fract(fuv.y);
		float num = floor(fuv.y);
		float ax = abs(x);
		if (part < 0.5) {
			float s = v * 62.0 - ax * 7.0;                     // along the barbs
			float barb = mix(0.5, vnoise(vec2(s * 2.2, num * 7.0 + sign(x) * 2.0), 1e6), keep(vec2(s * 2.2, 0.0)));
			float edge_n = vnoise(vec2(s * 0.55, num * 3.0 + sign(x)), 1e6);
			// A split in the vane or two, on one side.
			float at = 0.35 + 0.5 * hash(vec2(num, 3.0));
			float split = step(0.0, x * (hash(vec2(num, 9.0)) - 0.5)) * step(0.62, ax) * (1.0 - step(0.045 * (ax - 0.5), abs(s / 62.0 - at + 0.06)));
			if (v > 0.12 && (ax > 0.93 + 0.12 * edge_n || split > 0.5)) {
				discard;
			}
			float tip = smoothstep(0.655, 0.70, v + 0.05 * (vnoise(vec2(x * 4.0, num * 5.0), 1e6) - 0.5) - 0.05 * ax);
			c = mix(tint.rgb * (0.80 + 0.24 * barb), tint2.rgb * (0.7 + 0.6 * barb), tip);
			c *= mix(1.0, 0.80, smoothstep(0.35, 0.0, v));
			c *= mix(vec3(1.0), vec3(0.66, 0.62, 0.56), smoothstep(0.45, 1.0, ax));   // (its edge in the next one's shade)
			float quill = 1.0 - smoothstep(0.035, 0.075, ax);
			c = mix(c, mix(vec3(0.70, 0.62, 0.48), vec3(0.16, 0.10, 0.07), tip), quill * 0.8);
			float wrap = 1.0 - step(0.125, v);
			c = mix(c, vec3(0.42, 0.035, 0.03) * (0.75 + 0.35 * abs(sin(v * 260.0))), wrap);
			NORMAL = n;                                        // (no relief: a quill is under a pixel, it glittered)
		} else if (part < 1.5) {
			float f = vnoise(vec2(x * 9.0 + num * 13.0, v * 5.0), 1e6) * 0.7 + 0.3 * vnoise(vec2(x * 23.0, v * 11.0 + num), 1e6);
			if (f < 0.10 + 0.75 * max(ax * ax, v * v * 0.95)) {
				discard;
			}
			c = tint.rgb * (0.86 + 0.2 * f);
		} else {
			float fur = vnoise(vec2(x * 7.0, v * 26.0 + num * 5.0), 1e6);
			c = mix(tint.rgb * (0.78 + 0.28 * fur), vec3(0.03, 0.025, 0.02), smoothstep(0.80, 0.84, v + 0.03 * (fur - 0.5)));
			c = mix(c, vec3(0.42, 0.035, 0.03), 1.0 - step(0.07, v));
		}
		ROUGHNESS = 0.75;
		SPECULAR = 0.2;
	} else if (kind == 7) {
		// Beadwork: rows of round glass beads (UV in beads, 28 to a repeat): stepped triangles in
		// tint2 and yellow on the ground (tint), white between, a dark row at both edges.
		// The colours from bead_tex, mipmapped: picked bead by bead they flickered from a few metres on.
		vec2 f = fract(UV) - 0.5;
		float k = keep(UV);
		vec4 w = texture(bead_tex, vec2(UV.x, 1.0 - UV.y) / vec2(28.0, 14.0), SOFTER * 0.4);
		float white = mix(0.45, 1.0, keep(UV / 7.0));     // (blended with the white the colours went a pale pink)
		c = tint.rgb * max(0.0, 1.0 - w.r - w.g - w.b - w.a) + vec3(0.80, 0.77, 0.68) * w.r * white + tint2.rgb * w.g
			+ vec3(0.80, 0.50, 0.08) * w.b + vec3(0.05, 0.05, 0.07) * w.a;
		float bead = clamp(1.0 - dot(f, f) * 3.4, 0.0, 1.0);
		c *= mix(0.80, 0.35 + 0.75 * bead, k);
		ROUGHNESS = 0.32;
		SPECULAR = 0.5;
		NORMAL = bump(n, VERTEX, sqrt(bead), 0.03 * k);
	} else if (kind == 8) {
		// Buckskin (tools/pipeline/mh_tribal.py): soft smoked hide, matte, a little uneven. Its
		// fringe (UV.x >= 10, then in strands; UV.y root to tip): cut strips, each its own shade
		// and length.
		if (UV.x > 9.0) {
			float s = UV.x + 0.35 * (vnoise(vec2(UV.x * 0.45, UV.y * 2.5), 1e6) - 0.5) * UV.y * 3.0;
			float id = floor(s);
			float x = abs(fract(s) - 0.5);
			float k = keep(vec2(s, 0.0));
			if (UV.y > 1.0 - 0.22 * hash(vec2(id, 4.0)) * k || (k > 0.05 && UV.y > 0.05 && x > mix(0.5, 0.34, k))) {
				discard;
			}
			c *= mix(0.86, 0.70 + 0.42 * hash(vec2(id, 1.0)) - 0.5 * x, k);
			c *= mix(0.72, 1.04, smoothstep(0.0, 0.25, UV.y));
		} else {
			vec2 gp = UV * 300.0;
			float nap = mix(0.5, fbm(gp, 1e6), keep(gp));
			float cloud = fbm(UV * 6.0 + 2.0, 1e6);
			float fold = fbm(UV * vec2(13.0, 8.0) + 5.0, 1e6);
			c *= (0.88 + 0.20 * nap) * (0.72 + 0.50 * cloud);
			c = mix(c, c * vec3(1.10, 1.08, 1.05) + vec3(0.02), smoothstep(0.55, 0.8, fbm(UV * 17.0, 1e6)));      // worn pale here and there
			c *= mix(vec3(1.0), vec3(0.94, 0.88, 0.80), smoothstep(0.5, 0.8, fold));
			c *= mix(0.78, 1.0, smoothstep(0.0, 0.16, edge));
			NORMAL = bump(n, VERTEX, fold * 1.2 + nap * 0.06, 0.07);
		}
		ROUGHNESS = 0.95;
		SPECULAR = 0.12;
	} else if (kind == 9) {
		// Hair pipes: long beads of polished bone, darker at their bored ends; thongs with brass
		// beads between them (a row to a pipe).
		if (UV.x < 1.0) {
			float e = min(UV.x, 1.0 - UV.x);
			c = tint.rgb * (0.86 + 0.18 * vnoise(vec2(UV.x * 5.0 + floor(UV.y) * 9.0, floor(UV.y)), 1e6));
			c *= mix(vec3(0.42, 0.32, 0.22), vec3(1.0), smoothstep(0.0, 0.09, e));
			ROUGHNESS = 0.42;
			SPECULAR = 0.4;
		} else if (UV.x >= 2.0) {
			// The sheet: the same pipes painted on, round, the dark gaps between; fading to their
			// mean.
			float e = min(UV.x - 2.0, 3.0 - UV.x);
			float y = abs(fract(UV.y) - 0.5);
			float k = keep(vec2(UV.y, 0.0));
			float tone = mix(0.95, 0.86 + 0.18 * hash(vec2(floor(UV.y), 3.0)), k);
			float round_ = sqrt(max(0.0, 1.0 - y * y / 0.15));
			float gap = smoothstep(0.34, 0.42, y);
			c = tint.rgb * tone * mix(0.74, mix(0.55 + 0.5 * round_, 0.16, gap), k);
			c *= mix(vec3(0.42, 0.32, 0.22), vec3(1.0), smoothstep(0.0, 0.09, e));
			ROUGHNESS = 0.55;
			SPECULAR = 0.3;
			NORMAL = bump(n, VERTEX, round_, 0.004 * k);
		} else {
			c = tint2.rgb;
			vec2 q = vec2((UV.x - 1.5) * 1.05, fract(UV.y + 0.5) - 0.5);
			float brass = (1.0 - smoothstep(0.30, 0.36, length(q))) * step(UV.y, 99.0);
			brass = mix(0.33 * step(UV.y, 99.0), brass, keep(vec2(UV.y, 0.0)));
			c = mix(c, vec3(0.66, 0.45, 0.16) * (1.1 - 1.4 * min(length(q), 0.36)), brass);
			ROUGHNESS = mix(0.85, 0.35, brass);
			METALLIC = 0.6 * brass;
			SPECULAR = 0.3;
		}
	} else if (kind == 11) {
		// Horn and tooth: stained dark at the root (UV.y 0), polished pale at the tip, faint rings and
		// streaks along it.
		float v = UV.y;
		float streak = vnoise(vec2(UV.x * 14.0, v * 3.0), 14.0);
		float ringy = vnoise(vec2(v * 26.0, 3.0), 1e6);
		c = mix(c * vec3(0.42, 0.33, 0.24), c, smoothstep(0.05, 0.55, v + 0.18 * (streak - 0.5)));
		c *= 0.86 + 0.16 * streak + 0.10 * ringy * (1.0 - v);
		ROUGHNESS = 0.42;
		SPECULAR = 0.4;
	} else if (kind == 13) {
		// Ice: clear blue at the root, white at the tip, wet, a little light of its own.
		float v = UV.y;
		float crack = smoothstep(0.62, 0.8, vnoise(vec2(UV.x * 9.0, v * 7.0), 9.0));
		c = mix(c * vec3(0.42, 0.66, 0.86), vec3(0.90, 0.96, 1.0), clamp(v * 0.8 + 0.5 * crack, 0.0, 1.0));
		float rim = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.0);
		c = mix(c, vec3(0.95, 0.99, 1.0), 0.5 * rim);
		EMISSION = c * (0.05 + 0.12 * rim);
		ROUGHNESS = 0.08;
		SPECULAR = 0.7;
	} else if (kind == 12 || kind == 14) {
		// A raw hide: dull, uneven, darker creases, its edge torn (COLOR.r runs out there), a
		// lighter cut rim; rags (14): the same torn cloth, woven, frayed.
		vec2 q = UV * (kind == 12 ? 90.0 : 130.0);
		float torn = 0.65 * vnoise(q, 1e6) + 0.35 * vnoise(q * 2.7 + 5.0, 1e6);
		float left = edge - 0.42 * torn;
		if (left < 0.02) {
			discard;
		}
		float cloud = fbm(UV * 9.0 + 1.7, 1e6);
		float crease = fbm(UV * vec2(22.0, 34.0), 1e6);
		vec2 gp = UV * 260.0;
		float grain = mix(0.5, fbm(gp, 1e6), keep(gp));
		c *= 0.62 + 0.62 * cloud;
		c *= 1.0 - 0.30 * smoothstep(0.5, 0.75, crease);
		c *= 0.86 + 0.26 * grain;
		if (kind == 12) {
			c = mix(c * 1.35 + 0.02, c, smoothstep(0.03, 0.10, left));
		} else {
			vec2 wv = UV * 420.0;
			c *= 1.0 + 0.10 * sin(wv.x * 6.2831) * sin(wv.y * 6.2831) * keep(wv);
			c *= mix(0.6, 1.0, smoothstep(0.02, 0.16, left));
		}
		ROUGHNESS = 0.92;
		SPECULAR = 0.15;
		NORMAL = bump(n, VERTEX, crease * 0.8 + grain * 0.12, 0.06);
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
		// (The Embroidered Robe: which of its parts, and the place across it.)
		float across = 1.0 - UV.y;
		int zone = kind == 10 ? int(floor(across / 2.0)) : 0;
		across -= 2.0 * float(zone);
		if (zone > 0) {
			// Its dark cloth, borders and panels (no pattern on them), the gold thread on these.
			c *= 0.30;
		} else if (pattern == 1) {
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
		} else if (pattern == 6) {
			// A mummy's bandages: broad linen strips wound round at changing slants, no two alike, each
			// with a dark edge where the next lies over it, loose threads, old stains.
			float wob = vnoise(UV * 26.0, 1e6) * 0.9 + vnoise(UV * 9.0 + 3.0, 1e6) * 1.6;
			vec2 bp = vec2((UV.x * 0.35 + UV.y) * 46.0 + wob, 0.0);
			float id = floor(bp.x);
			float f = fract(bp.x);
			float kb = keep(bp);
			float tone = 0.74 + 0.42 * hash(vec2(id, 7.0));
			float lip = smoothstep(0.0, 0.10 + 0.08 * hash(vec2(id, 3.0)), f);
			c *= mix(0.86, tone * (0.34 + 0.66 * lip) * (0.90 + 0.14 * f), kb);
			vec2 tp = vec2(UV.x * 900.0, UV.y * 900.0);
			c *= 1.0 - 0.12 * step(0.5, fract(tp.x)) * keep(tp);
			c = mix(c, c * vec3(0.55, 0.43, 0.30), smoothstep(0.48, 0.72, fbm(UV * 7.0 + 11.0, 1e6)) * 0.85);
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
		float thread = 0.0;
		float gem = 0.0;
		if (zone == 2 || zone == 3) {
			vec3 e = texture(thread_tex, vec2(UV.x, across)).rgb;
			thread = zone == 2 ? e.r : e.g;
			c = mix(c, tint2.rgb * (0.80 + 0.45 * e.b), thread);
		} else if (zone == 4) {
			// The brooch: a stone in the cloth's colour, set in the thread's.
			gem = 1.0 - smoothstep(0.52, 0.58, across);
			thread = 1.0 - gem;
			c = mix(tint2.rgb, tint.rgb * 1.5 + vec3(0.03), gem);
		}
		ROUGHNESS = mix(mix(0.95, 0.5, thread), 0.12, gem);
		SPECULAR = mix(0.2, 0.5, max(thread, gem));
		METALLIC = 0.25 * thread;
		NORMAL = bump(n, VERTEX, wrinkle * float(zone < 4) + thread * 0.35, 0.06);
	}
	c *= mix(0.55, 1.0, open);             // shut-in spots (armpits, inner arms) darker
	if (!FRONT_FACING) {
		c *= (kind == 6 || (kind == 8 && UV.x > 9.0)) ? 0.85 : 0.5;     // the inside of a sleeve or collar (feathers and fringe: just their back)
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
