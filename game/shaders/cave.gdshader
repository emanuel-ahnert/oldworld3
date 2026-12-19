shader_type spatial;
// The rock of a dungeon (Dungeon: design/dungeons.md): packed dirt and stone, projected from
// three sides in world space (the meshes have no UVs). part: 0 floor (trodden dirt, stones),
// 1 walls (rock with bands and patches of earth), 2 vault (rock, darker).

uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int part = 1;
uniform bool crypt = false;           // a built crypt (the Mausoleum): cut stone blocks, flagstones
uniform bool tomb = false;            // the pyramid's tomb: sandstone blocks, sand on the flagstones,
                                      // a blue ceiling with golden stars
uniform bool painted = true;          // (tomb) the walls' painted band of hieroglyphs (not outside)
uniform sampler2D frieze_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_frieze = false;
uniform bool necro = false;           // the Necropolis: black basalt in big blocks, runes glowing faintly
                                      // green cut in some, bone dust on the flagstones
uniform bool ice = false;             // the Frozen Halls: glacier ice, snow on the floor
uniform bool palace = false;          // the Sunken Palace: zellige tiles, carved plaster, marble
uniform sampler2D tiles_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_tiles = false;
uniform bool maze = false;            // the Labyrinth: plaster painted with frescoes over limestone,
                                      // flaking off further in; gypsum slabs; a beamed ceiling
uniform sampler2D fresco_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D fresco2_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_fresco = false;
uniform vec3 origin = vec3(0.0);      // the dungeon's (its entrance): the paint flakes off with distance
uniform float floor_y = -800.0;       // the dungeon's floor (Dungeon.DEPTH): moss grows low on the walls
uniform float scale = 0.45;           // tiles per metre

varying vec3 w_pos;
varying vec3 w_nrm;

vec3 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy).rgb * w.x + texture(t, p.xz).rgb * w.y + texture(t, p.xy).rgb * w.z;
}

// Mortar between blocks laid in courses (h m high, l m long, every other course half over):
// 0 in a joint, 1 on a block's face.
float courses(vec2 q, float l, float h) {
	float row = floor(q.y / h);
	float x = q.x / l + 0.5 * mod(row, 2.0);
	vec2 f = vec2(fract(x) * l, fract(q.y / h) * h);
	float e = min(min(f.x, l - f.x), min(f.y, h - f.y));
	return smoothstep(0.012, 0.035, e);
}

// A five-pointed star of radius r at the origin (inigo quilez's sdStar5): < 0 inside.
float star5(vec2 p, float r, float rf) {
	const vec2 k1 = vec2(0.809016994375, -0.587785252292);
	const vec2 k2 = vec2(-k1.x, k1.y);
	p.x = abs(p.x);
	p -= 2.0 * max(dot(k1, p), 0.0) * k1;
	p -= 2.0 * max(dot(k2, p), 0.0) * k2;
	p.x = abs(p.x);
	p.y -= r;
	vec2 ba = rf * vec2(-k1.y, k1.x) - vec2(0, 1);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

float hash2(vec2 c) {
	return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
}

// The painted band (hieroglyphs in columns) where there is no frieze picture: dark glyph blobs
// in cells, coloured now and then. u along the wall, v up the band (0..1). Returns rgb, a = ink.
vec4 glyphs(float u, float v) {
	vec2 cell = vec2(floor(u / 0.16), floor(v * 7.0));
	vec2 f = vec2(fract(u / 0.16), fract(v * 7.0)) - 0.5;
	float h = hash2(cell);
	float h2 = hash2(cell + 17.3);
	float d;
	if (h < 0.3) d = length(f * vec2(1.0, 1.6)) - 0.28;                 // a mouth, a loaf
	else if (h < 0.55) d = max(abs(f.x) - 0.32, abs(f.y) - 0.08);       // a bar
	else if (h < 0.75) d = abs(length(f) - 0.26) - 0.06;                // a ring (the sun)
	else if (h < 0.9) d = max(abs(f.x) - 0.08, abs(f.y) - 0.36);        // a reed
	else d = length(f - vec2(0.0, 0.12)) - 0.14;                        // a bird's head
	float ink = 1.0 - smoothstep(-0.02, 0.03, d);
	vec3 col = h2 < 0.55 ? vec3(0.12, 0.1, 0.08) : (h2 < 0.75 ? vec3(0.1, 0.42, 0.45) : (h2 < 0.9 ? vec3(0.55, 0.16, 0.08) : vec3(0.72, 0.55, 0.15)));
	return vec4(col, ink);
}

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 w = pow(abs(w_nrm), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = w_pos * scale;
	vec3 rock = tri(rock_tex, p, w);
	vec3 dirt = tri(dirt_tex, p * 1.3, w);
	// Large, slow patches deciding where earth shows through the rock.
	float patch = tri(dirt_tex, p * 0.13 + vec3(0.37), w).r;
	vec3 c;
	// Grey-brown stone and dark packed earth (the textures alone read as sunny sandstone).
	float lr = dot(rock, vec3(0.3, 0.5, 0.2));
	vec3 stone = mix(vec3(lr), rock, 0.35) * vec3(0.62, 0.56, 0.5);
	float ld = dot(dirt, vec3(0.3, 0.5, 0.2));
	vec3 earth_c = mix(vec3(ld), dirt, 0.55) * vec3(0.5, 0.4, 0.3);
	if (part == 0) {
		c = mix(earth_c, stone * 0.85, smoothstep(0.55, 0.75, patch) * 0.6);
	} else if (part == 1) {
		float band = 0.5 + 0.5 * sin(w_pos.y * 2.3 + patch * 6.0);
		float earth = clamp(smoothstep(0.35, 0.6, patch) * 0.8 + band * 0.25, 0.0, 1.0);
		c = mix(stone, earth_c, earth);
	} else {
		c = stone * 0.75;
	}
	if (crypt) {
		// Cool grey stone, damp green low down; the joints dark.
		vec3 grey = vec3(lr) * vec3(0.5, 0.53, 0.56);
		float joint;
		if (part == 0) {
			vec2 q = w_pos.xz;
			vec2 cell = floor(q / 1.1);
			float h = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
			vec2 f = fract(q / 1.1) * 1.1;
			float e = min(min(f.x, 1.1 - f.x), min(f.y, 1.1 - f.y));
			joint = smoothstep(0.015, 0.045, e);
			grey *= 0.85 + 0.2 * h;
		} else {
			// Blocks on whichever side the wall faces (blended like the textures).
			float jx = courses(vec2(w_pos.z, w_pos.y), 0.9, 0.42);
			float jz = courses(vec2(w_pos.x, w_pos.y), 0.9, 0.42);
			joint = mix(jz, jx, w.x / max(w.x + w.z, 0.001));
			if (part == 2) joint = mix(joint, 1.0, 0.6);
		}
		float moss = smoothstep(0.55, 0.8, patch) * (1.0 - smoothstep(0.3, 1.6, w_pos.y - floor_y));
		c = mix(grey, grey * vec3(0.55, 0.75, 0.45), moss * 0.6) * mix(0.35, 1.0, joint);
		if (part == 2) c *= 0.8;
	}
	if (tomb) {
		// Warm sandstone in big blocks; on the walls a painted band at eye height between
		// coloured block borders, a dark red dado below; the floor's flagstones under drifts
		// of sand; the ceiling night blue with golden stars.
		// (The cliff texture only as a faint grain: its strata read as raw rock.)
		float grain = tri(dirt_tex, p * 2.1, w).r;
		vec3 sand_stone = vec3(0.62, 0.48, 0.32) * (0.8 + 0.25 * lr + 0.15 * grain);
		float hy = w_pos.y - floor_y;
		if (part == 0) {
			vec2 q = w_pos.xz;
			vec2 cell = floor(q / 1.3);
			vec2 f = fract(q / 1.3) * 1.3;
			float e = min(min(f.x, 1.3 - f.x), min(f.y, 1.3 - f.y));
			float joint = smoothstep(0.012, 0.04, e);
			c = sand_stone * (0.8 + 0.25 * hash2(cell)) * mix(0.45, 1.0, joint);
			float drift = smoothstep(0.5, 0.75, patch);
			c = mix(c, vec3(0.78, 0.64, 0.42) * (0.85 + 0.3 * ld), drift * 0.85);
		} else if (part == 1) {
			float along = mix(w_pos.x, w_pos.z, w.x / max(w.x + w.z, 0.001));
			float jx = courses(vec2(w_pos.z, w_pos.y), 1.4, 0.62);
			float jz = courses(vec2(w_pos.x, w_pos.y), 1.4, 0.62);
			float joint = mix(jz, jx, w.x / max(w.x + w.z, 0.001));
			vec2 bc2 = floor(vec2(along / 1.4 + 0.5 * mod(floor(w_pos.y / 0.62), 2.0), w_pos.y / 0.62));
			c = sand_stone * (0.86 + 0.2 * hash2(bc2)) * mix(0.42, 1.0, joint);
			if (painted) {
				// The band 1.05 - 2.45 m: plaster painted over the blocks.
				float b0 = 1.05;
				float b1 = 2.45;
				if (hy > b0 && hy < b1) {
					float v = (hy - b0) / (b1 - b0);
					vec3 plaster = vec3(0.66, 0.56, 0.4) * (0.92 + 0.1 * grain);
					vec3 paint;
					if (has_frieze) {
						float u = along / (b1 - b0);
						u = abs(fract(u * 0.5) * 2.0 - 1.0);          // mirrored: no seam
						paint = texture(frieze_tex, vec2(u, 1.0 - v)).rgb;
						paint = mix(plaster, paint, 0.85);
					} else {
						vec4 g = glyphs(along, v);
						paint = mix(plaster, g.rgb, g.a);
					}
					c = paint * mix(0.75, 1.0, joint);
				}
				// Block borders over and under it: blue, red, gold, green in turn.
				for (int k = 0; k < 2; k++) {
					float y0 = k == 0 ? b0 - 0.1 : b1;
					if (hy > y0 && hy < y0 + 0.1) {
						float i = mod(floor(along / 0.11), 4.0);
						vec3 bc = i < 1.0 ? vec3(0.1, 0.3, 0.55) : (i < 2.0 ? vec3(0.6, 0.15, 0.08) : (i < 3.0 ? vec3(0.8, 0.62, 0.2) : vec3(0.15, 0.42, 0.3)));
						float edge = smoothstep(0.0, 0.006, fract(along / 0.11) * 0.11) * smoothstep(0.0, 0.006, min(hy - y0, y0 + 0.1 - hy));
						c = mix(vec3(0.12, 0.09, 0.06), bc, edge);
					}
				}
				if (hy < 0.5) c = mix(c, vec3(0.32, 0.1, 0.06) * (0.7 + 0.4 * lr), 0.85);   // the dado
			} else {
				c *= vec3(0.9, 0.72, 0.52);           // in the sun outside: warmer, like the pyramid
			}
		} else {
			// Night blue, golden stars in rows (every other row shifted).
			vec2 q = w_pos.xz / 0.55;
			q.x += 0.5 * mod(floor(q.y), 2.0);
			vec2 f = fract(q) - 0.5;
			float s = star5(vec2(f.x, -f.y), 0.17, 0.42);
			float st = 1.0 - smoothstep(-0.01, 0.015, s);
			c = mix(vec3(0.03, 0.05, 0.14) * (0.85 + 0.3 * grain), vec3(0.72, 0.55, 0.22), st);
			// The side the corbel steps show: the stone.
			c = mix(c, sand_stone * 0.8, smoothstep(0.6, 0.9, abs(w_nrm.y) < 0.7 ? 1.0 : 0.0));
		}
	}
	float rough = 0.93;
	float spec = 0.25;
	vec3 glow = vec3(0.0);
	if (necro) {
		// The Undead King's residence: dressed black basalt, polished. The floor in big slabs with
		// pale inlaid borders and a ring in each; the walls on a pale plinth, big drafted blocks,
		// a frieze of carved skulls (their eyes glowing faintly green) at 4 m and a bigger one at
		// 11 m; a coffered ceiling.
		float grain = tri(dirt_tex, p * 2.4, w).r;
		vec3 basalt = vec3(0.07, 0.075, 0.075) * (0.8 + 0.35 * lr + 0.15 * grain);
		vec3 pale = vec3(0.36, 0.35, 0.31) * (0.85 + 0.25 * grain);
		float hy = w_pos.y - floor_y;
		rough = 0.85;
		spec = 0.3;
		if (part == 0) {
			vec2 q = w_pos.xz;
			const float S = 2.4;
			vec2 cell = mod(floor(q / S), 89.0);
			vec2 f = fract(q / S) * S - 0.5 * S;            // m from the slab's middle
			float e = 0.5 * S - max(abs(f.x), abs(f.y));    // m to its edge
			float fw = max(fwidth(e), 0.002);
			float band = 1.0 - smoothstep(0.16 - fw, 0.16 + fw, e);           // the pale border
			float seam = 1.0 - smoothstep(0.0, fw * 1.5 + 0.008, abs(e - 0.16));
			float ring = 1.0 - smoothstep(0.035 - fw, 0.035 + fw, abs(length(f) - 0.62));
			float dot_ = 1.0 - smoothstep(0.1 - fw, 0.1 + fw, length(f));
			c = basalt * (0.85 + 0.3 * hash2(cell));
			c = mix(c, pale * 0.6, max(band, ring * 0.55));
			c = mix(c, vec3(0.32, 0.25, 0.1), dot_ * 0.8);                   // bronze in the middle
			c *= 1.0 - 0.6 * seam;
			// A little bone dust in the corners of the halls (patches), the slabs otherwise polished.
			float dust = smoothstep(0.62, 0.85, patch) * (0.6 + 0.4 * grain);
			c = mix(c, vec3(0.4, 0.38, 0.32), dust * 0.35);
			rough = mix(0.32, 0.7, max(band, dust));
			spec = 0.6;
		} else if (part == 1) {
			float side = w.x / max(w.x + w.z, 0.001);
			float along = mix(w_pos.x, w_pos.z, side);
			if (hy < 0.62) {
				// The plinth: pale, a moulding along its top.
				c = pale * (hy > 0.5 ? 1.15 : 0.9);
				c *= 1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.02, abs(hy - 0.5)));
			} else if ((hy > 4.05 && hy < 4.85) || (hy > 10.1 && hy < 11.7)) {
				// The friezes: skulls carved in relief every 0.9 m on a pale band, a fillet
				// above and below; their eyes glowing. A second, twice as big, under the cornice.
				float k = hy > 8.0 ? 2.0 : 1.0;
				float base = hy > 8.0 ? 10.9 : 4.45;
				vec2 f = vec2((fract(along / (0.9 * k)) - 0.5) * 0.9, (hy - base) / k);
				float d = length(f - vec2(0.0, 0.05)) - 0.19;
				d = min(d, max(abs(f.x) - 0.11, abs(f.y + 0.16) - 0.08));     // the jaw
				float eyes = length(vec2(abs(f.x) - 0.08, f.y - 0.01)) - 0.05;
				float fw = max(fwidth(d), 0.002);
				float skull = 1.0 - smoothstep(-fw, fw, d);
				float eye = 1.0 - smoothstep(-fw, fw, eyes);
				c = pale * 0.55;
				c = mix(c, pale * 0.95, skull);
				c = mix(c, vec3(0.02), eye);
				vec3 g = vec3(0.55, 1.0, 0.3);
				glow = g * eye * 0.22 * (0.75 + 0.25 * sin(TIME * 1.1 + floor(along / (0.9 * k)) * 1.7));
				float fil = 1.0 - smoothstep(0.0, 0.03, min(abs(f.y + 0.37), abs(f.y - 0.37)));
				c = mix(c, pale * 1.25, fil);
			} else {
				// Big drafted blocks: a darker margin round each face.
				float h = 1.0;
				float l = 2.0;
				float row = floor((hy - 0.62) / h);
				float bx = along / l + 0.5 * mod(row, 2.0);
				vec2 bc = mod(vec2(floor(bx), row), 89.0);
				vec2 f = vec2(fract(bx) * l, fract((hy - 0.62) / h) * h);
				float e = min(min(f.x, l - f.x), min(f.y, h - f.y));
				float joint = smoothstep(0.008, 0.025, e);
				float draft = smoothstep(0.06, 0.1, e);
				c = basalt * (0.8 + 0.3 * hash2(bc)) * mix(0.72, 1.0, draft) * mix(0.3, 1.0, joint);
			}
			rough = 0.6;
			spec = 0.45;
		} else {
			// Coffers 2.4 m square: pale ribs, the panels sunk dark.
			vec2 f = fract(w_pos.xz / 2.4) * 2.4;
			float e = min(min(f.x, 2.4 - f.x), min(f.y, 2.4 - f.y));
			float rib = 1.0 - smoothstep(0.14, 0.2, e);
			float lip = 1.0 - smoothstep(0.0, 0.03, abs(e - 0.34));
			c = mix(basalt * 0.55, pale * 0.55, rib);
			c = mix(c, pale * 0.4, lip);
		}
	}
	if (ice) {
		// Glacier ice: deep blue where it is thick, pale where the light catches it, white
		// cracks; glossy, a faint cold glow of its own (the light inside the ice). Snow below.
		float grain = tri(dirt_tex, p * 1.7, w).r;
		float streak = tri(rock_tex, vec3(p.x * 0.6, p.y * 0.15, p.z * 0.6), w).r;
		vec3 deep = vec3(0.05, 0.16, 0.3);
		vec3 pale = vec3(0.42, 0.6, 0.75);
		float k = clamp(smoothstep(0.3, 0.75, patch) * 0.6 + streak * 0.5, 0.0, 1.0);
		c = mix(deep, pale, k);
		float crack = smoothstep(0.78, 0.86, tri(rock_tex, p * 1.9, w).g);
		c = mix(c, vec3(0.75, 0.85, 0.95), crack * 0.6);
		rough = 0.28;
		spec = 0.35;
		glow = deep * 0.05 * (1.0 - k);
		if (part == 0) {
			c = vec3(0.6, 0.66, 0.74) * (0.82 + 0.18 * grain);
			rough = 0.85;
			spec = 0.3;
			glow = vec3(0.0);
		} else if (part == 2) {
			c *= 0.75;
		}
	}
	if (palace) {
		float grain = tri(dirt_tex, p * 2.1, w).r;
		float hy = w_pos.y - floor_y;
		float along = mix(w_pos.x, w_pos.z, w.x / max(w.x + w.z, 0.001));
		if (part == 0) {
			// Marble in a diagonal check, white and grey-green, under drifts of sand.
			vec2 q = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * w_pos.xz / 0.7;
			float chk = mod(floor(q.x) + floor(q.y), 2.0);
			vec2 f = fract(q);
			float e = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
			c = mix(vec3(0.82, 0.8, 0.74), vec3(0.3, 0.36, 0.33), chk) * (0.9 + 0.12 * grain) * mix(0.6, 1.0, smoothstep(0.0, 0.03, e));
			rough = 0.35;
			spec = 0.5;
			float drift = smoothstep(0.38, 0.7, patch);
			c = mix(c, vec3(0.8, 0.66, 0.44) * (0.85 + 0.3 * ld), drift);
			rough = mix(rough, 0.95, drift);
		} else if (part == 1) {
			if (painted && hy < 1.6) {
				// Zellige up to 1.6 m: glazed tiles, glossy.
				vec3 tc;
				if (has_tiles) {
					vec2 tq = vec2(along, hy) / 1.1;
					tq = abs(fract(tq * 0.5) * 2.0 - 1.0);           // mirrored: no seams
					tc = texture(tiles_tex, tq).rgb * vec3(0.92, 0.9, 0.95);
				} else {
					vec2 q = vec2(along, hy) / 0.3;
					vec2 f = fract(q) - 0.5;
					float st = max(abs(f.x) + abs(f.y), max(abs(f.x), abs(f.y)) * 1.41);
					tc = mix(vec3(0.1, 0.25, 0.55), vec3(0.85, 0.85, 0.8), smoothstep(0.5, 0.52, st));
					tc = mix(tc, vec3(0.1, 0.5, 0.48), step(0.5, hash2(floor(q))) * (1.0 - smoothstep(0.3, 0.32, st)));
				}
				c = tc;
				rough = 0.25;
				spec = 0.6;
			} else if (painted && hy < 1.78) {
				c = vec3(0.07, 0.12, 0.3);                              // a dark blue band
				if (abs(hy - 1.69) < 0.015) c = vec3(0.78, 0.6, 0.25);   // a gold line in it
			} else {
				// Carved plaster: a lattice of stars in low relief, cream.
				vec2 q = vec2(along, hy) / 0.25;
				vec2 f = fract(q) - 0.5;
				float lat = smoothstep(0.025, 0.0, abs(abs(f.x) + abs(f.y) - 0.42));
				c = vec3(0.72, 0.63, 0.5) * (0.88 + 0.12 * grain) * (1.0 - 0.18 * lat);
				if (!painted) c = vec3(0.76, 0.64, 0.46) * (0.8 + 0.2 * grain) * (1.0 - 0.2 * lat);
			}
		} else {
			// The vault: dark cedar with a gold lattice.
			vec2 q = w_pos.xz / 0.6;
			vec2 f = fract(q) - 0.5;
			float lat = smoothstep(0.035, 0.0, abs(abs(f.x) + abs(f.y) - 0.35));
			c = mix(vec3(0.22, 0.12, 0.06) * (0.8 + 0.3 * grain), vec3(0.72, 0.55, 0.22), lat);
		}
	}
	if (maze) {
		float grain = tri(dirt_tex, p * 2.1, w).r;
		float hy = w_pos.y - floor_y;
		// Along the wall: x or z, whichever it runs along more (blended, a round room's wall
		// smeared the pictures into streaks).
		float along = abs(w_nrm.x) > abs(w_nrm.z) ? w_pos.z : w_pos.x;
		// Pale limestone in courses (under the plaster, and outside).
		float jx = courses(vec2(w_pos.z, w_pos.y), 1.2, 0.5);
		float jz = courses(vec2(w_pos.x, w_pos.y), 1.2, 0.5);
		float joint = mix(jz, jx, w.x / max(w.x + w.z, 0.001));
		vec2 bc2 = floor(vec2(along / 1.2 + 0.5 * mod(floor(w_pos.y / 0.5), 2.0), w_pos.y / 0.5));
		vec3 lime0 = vec3(0.5, 0.46, 0.39) * (0.84 + 0.2 * hash2(bc2) + 0.12 * grain);
		vec3 lime = lime0 * mix(0.45, 1.0, joint);
		float deep = smoothstep(14.0, 70.0, length(w_pos.xz - origin.xz));
		if (part == 0) {
			// Gypsum slabs, long and short in rows; dust in the corners.
			vec2 q = w_pos.xz;
			float row = floor(q.y / 0.9);
			float l = 0.9 + 0.6 * hash2(vec2(row, 3.1));
			float x = q.x / l + hash2(vec2(row, 7.7));
			vec2 cell = vec2(floor(x), row);
			vec2 f = vec2(fract(x) * l, fract(q.y / 0.9) * 0.9);
			float e = min(min(f.x, l - f.x), min(f.y, 0.9 - f.y));
			c = vec3(0.5, 0.47, 0.42) * (0.82 + 0.22 * hash2(cell) + 0.1 * grain) * mix(0.5, 1.0, smoothstep(0.01, 0.035, e));
			c = mix(c, vec3(0.42, 0.36, 0.28) * (0.8 + 0.3 * ld), smoothstep(0.5, 0.8, patch) * 0.6);
			rough = 0.7;
			spec = 0.35;
		} else if (part == 1) {
			c = lime;
			if (painted) {
				// Plaster painted in bands: a red dado, a black and white line, the frescoes, a
				// band of running spirals, ochre above. It has fallen away in patches, more of
				// it the deeper in.
				vec3 pc;
				if (hy < 0.85) {
					float vein = tri(rock_tex, vec3(p.x * 2.0, p.y * 0.7, p.z * 2.0), w).r;
					pc = vec3(0.45, 0.1, 0.06) * (0.8 + 0.35 * vein);
				} else if (hy < 0.95) {
					pc = abs(hy - 0.9) < 0.012 ? vec3(0.85, 0.8, 0.7) : vec3(0.05, 0.04, 0.04);
				} else if (hy < 2.25) {
					float v = (hy - 0.95) / 1.3;
					vec3 plaster = vec3(0.6, 0.53, 0.41) * (0.92 + 0.1 * grain);
					if (has_fresco) {
						// (Each picture as wide as it is drawn: the dolphins' a crop 0.76 as wide as
						// high, the bull's square.)
						float which = hash2(vec2(floor(along / 13.0), 1.7));
						float u = along / (which < 0.5 ? 0.99 : 1.3);
						u = abs(fract(u * 0.5) * 2.0 - 1.0);
						vec3 fc = which < 0.5 ? texture(fresco_tex, vec2(u, 1.0 - v)).rgb : texture(fresco2_tex, vec2(u, 1.0 - v)).rgb;
						pc = mix(plaster, fc, 0.9);
					} else {
						pc = plaster;
					}
				} else if (hy < 2.5) {
					// Running spirals: blue rings linked on a white ground.
					vec2 q = vec2(along / 0.25, (hy - 2.375) / 0.125);
					vec2 f = vec2(fract(q.x) - 0.5, q.y * 0.5);
					float ring = abs(length(f) - 0.3);
					pc = mix(vec3(0.62, 0.58, 0.5), vec3(0.1, 0.2, 0.42), smoothstep(0.08, 0.04, ring));
					if (abs(hy - 2.25) < 0.02 || abs(hy - 2.5) < 0.02) pc = vec3(0.05, 0.04, 0.04);
				} else {
					pc = vec3(0.55, 0.42, 0.26) * (0.88 + 0.14 * grain);
				}
				// (The noise: the cliff's grain, about 0.4 +- 0.14, with large slow patches.)
				float flake = tri(rock_tex, p * 1.3 + vec3(4.1), w).r * 0.6 + patch * 0.4;
				float t = mix(0.62, 0.3, deep);
				float keep = 1.0 - smoothstep(t - 0.025, t + 0.025, flake);
				keep = min(keep, smoothstep(0.0, 0.08, hy));             // scuffed off at the foot
				c = mix(lime * 0.9, pc * (1.0 - 0.15 * patch * deep), keep);
				rough = mix(0.9, 0.8, keep);
			} else {
				// In the sun outside: weathered, streaked dark with rain and lichen.
				c = lime0 * mix(0.66, 1.0, joint) * vec3(0.95, 0.9, 0.8) * mix(1.0, 0.6, smoothstep(0.42, 0.75, patch));
				c = mix(c, vec3(0.32, 0.34, 0.22), smoothstep(0.7, 0.85, patch) * 0.5);
			}
		} else {
			// Dark beams across, plaster between; the light wells' shafts are stone.
			float b = fract(w_pos.x / 0.7);
			float beam = smoothstep(0.02, 0.06, b) * smoothstep(0.62, 0.58, b);
			c = mix(vec3(0.26, 0.21, 0.16) * (0.85 + 0.2 * grain), vec3(0.13, 0.075, 0.04) * (0.8 + 0.4 * grain), beam);
			if (abs(w_nrm.y) < 0.6) c = lime * 0.85;
		}
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = glow;
}
