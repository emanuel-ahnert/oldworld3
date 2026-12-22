// The MakeHuman body's skin (Humanoid._build_mh): its texture, optionally pale (a vampire's
// pallor: the colour drained toward `pallor`, its light and shade kept). The see-through variant
// (mh_skin_fade, stealth) leaves out the ears and the inside of the mouth: tools/pipeline/
// mh_body.py marks them COLOR.r = 1 (seen through the head they showed as dark shapes).

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
// Skin detail (tools/pipeline/detail_textures.py skin_detail.png, mipmapped): R pores, G fine
// creases, B blotches. Pores and creases a little darker and rougher, bumped in; the colour a
// little uneven; light scattered under the surface (SSS). Flat and evenly matte, the skin
// looked like plastic.
uniform sampler2D detail : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_scale = 16.0;
uniform bool detail_debug = false;          // test (--skin-debug): the detail itself (R pores, G creases, B the fade)
uniform vec3 pallor : source_color = vec3(0.85, 0.83, 0.85);
uniform float pale = 0.0;
uniform float rough = 0.74;
uniform float scatter = 0.35;               // light under the skin; darker skin less (a pale line along the jaw)
uniform float fade_alpha = 1.0;
// A spirit's own light (the djinn: Enemy._djinn_body): the skin glowing in its colour.
uniform float glow = 0.0;
// A top worn (Humanoid.set_dress): the torso's skin under it (COLOR.b, mh_body.py) isn't drawn,
// so none clips through (at the waist, between a robe and its sash).
uniform bool covered = false;
// Close headgear on (the leather mask: a hull of the head without the ears): the ears (COLOR.r,
// with the inside of the mouth, under it too) aren't drawn, or they poked through at its sides.
uniform bool hooded = false;

void fragment() {
#ifndef FADE
	if (covered && COLOR.b > 0.5 && COLOR.g < 0.5) {      // (bodies without the mask: white)
		discard;
	}
	if (hooded && COLOR.r > 0.5 && COLOR.g < 0.5) {
		discard;
	}
#endif
#ifdef FADE
	if (COLOR.r > 0.5 && COLOR.g < 0.5) {      // (bodies without the mask: white)
		discard;
	}
#endif
	// (Alpha: the oil on the skin, tools/pipeline/skin_bake.py; 1 on a body without it.)
	vec4 t4 = texture(tex, UV);
	vec3 c = t4.rgb;
	float gloss = t4.a > 0.98 ? 0.38 : t4.a;
	vec2 du = UV * detail_scale;
	vec3 d = texture(detail, du).rgb;
	float blot = texture(detail, du * 0.11 + 0.37).b;
	// Fades out where a pore (8 texels apart) gets smaller than a couple of pixels.
	float fine = 1.0 - smoothstep(0.25, 0.6, max(fwidth(du.x), fwidth(du.y)) * 512.0 / 8.0);
	// The pores themselves are under a pixel at any game distance: a coarser copy of them (2.5x)
	// as the skin's grain that does show, fading out the same way.
	vec2 dc = du * 0.4 + 0.53;
	vec3 g = texture(detail, dc).rgb;
	float coarse = 1.0 - smoothstep(0.25, 0.6, max(fwidth(dc.x), fwidth(dc.y)) * 512.0 / 8.0);
	c *= 1.0 - (0.12 * d.r + 0.06 * d.g) * fine - (0.05 * g.r + 0.07 * g.g) * coarse;
	c *= mix(vec3(0.95, 1.0, 1.04), vec3(1.06, 0.955, 0.935), blot);      // a little redder here and there
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(c, pallor * (0.45 + 0.9 * l), pale);
	ROUGHNESS = clamp(rough + 0.2 - 0.52 * gloss + (0.16 * d.r + 0.08 * d.g) * fine + 0.1 * g.r * coarse - 0.08 * (blot - 0.5), 0.0, 1.0);
	SPECULAR = 0.24 + 0.34 * gloss;
	{
		// The dents as a normal map, the slope read from the texture itself a texel either side
		// (screen-space derivatives gave every 2x2 pixels one slope: the pores a grid of squares).
		const float TX = 1.0 / 512.0;
		vec2 hf = vec2(
			(texture(detail, du + vec2(TX, 0)).r * 0.7 + texture(detail, du + vec2(TX, 0)).g * 0.3) - (texture(detail, du - vec2(TX, 0)).r * 0.7 + texture(detail, du - vec2(TX, 0)).g * 0.3),
			(texture(detail, du + vec2(0, TX)).r * 0.7 + texture(detail, du + vec2(0, TX)).g * 0.3) - (texture(detail, du - vec2(0, TX)).r * 0.7 + texture(detail, du - vec2(0, TX)).g * 0.3)) * fine;
		vec2 hg = vec2(
			(texture(detail, dc + vec2(TX, 0)).r * 0.8 + texture(detail, dc + vec2(TX, 0)).g * 0.4) - (texture(detail, dc - vec2(TX, 0)).r * 0.8 + texture(detail, dc - vec2(TX, 0)).g * 0.4),
			(texture(detail, dc + vec2(0, TX)).r * 0.8 + texture(detail, dc + vec2(0, TX)).g * 0.4) - (texture(detail, dc - vec2(0, TX)).r * 0.8 + texture(detail, dc - vec2(0, TX)).g * 0.4)) * coarse;
		vec2 slope = hf * 0.8 + hg * 0.5;          // (dents: down into the skin)
		// The baked lines, pores and blotches as relief too: dark is deep. (Green: the redness
		// shows least in the red.) Mipmaps smooth it away with the distance.
		vec2 tx = 1.0 / vec2(textureSize(tex, 0));
		vec2 hb = vec2(
			texture(tex, UV - vec2(tx.x, 0)).g - texture(tex, UV + vec2(tx.x, 0)).g,
			texture(tex, UV - vec2(0, tx.y)).g - texture(tex, UV + vec2(0, tx.y)).g);
		slope += clamp(hb * 3.0, vec2(-0.35), vec2(0.35));
		NORMAL_MAP = normalize(vec3(slope, 1.0)) * 0.5 + 0.5;
		NORMAL_MAP_DEPTH = 1.0;
	}
	SSS_STRENGTH = scatter * (1.0 - pale);
	EMISSION = ALBEDO * glow;
	if (detail_debug) {
		ALBEDO = vec3(d.r, d.g, fine);
	}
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
