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
uniform float fade_alpha = 1.0;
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
	vec3 c = texture(tex, UV).rgb;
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
	c *= 1.0 - (0.16 * d.r + 0.06 * d.g) * fine - (0.14 * g.r + 0.08 * g.g) * coarse;
	c *= mix(vec3(0.96, 1.0, 1.03), vec3(1.05, 0.965, 0.945), blot);      // a little redder here and there
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(c, pallor * (0.45 + 0.9 * l), pale);
	ROUGHNESS = clamp(rough + (0.16 * d.r + 0.08 * d.g) * fine + 0.1 * g.r * coarse - 0.06 * (blot - 0.5), 0.0, 1.0);
	SPECULAR = 0.3;
	vec3 n = normalize(NORMAL);
	{
		float h = -(d.r * 0.7 + d.g * 0.3) * fine - (g.r * 0.8 + g.g * 0.4) * coarse;
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 r1 = cross(dpdy, n);
		vec3 r2 = cross(n, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
		NORMAL = normalize(abs(det) * n - 0.0006 * grad);      // (tilt about 0.0006 x the height change per m)
	}
	SSS_STRENGTH = 0.35 * (1.0 - pale);
	if (detail_debug) {
		ALBEDO = vec3(d.r, d.g, fine);
	}
#ifdef FADE
	ALPHA = fade_alpha;
#endif
}
