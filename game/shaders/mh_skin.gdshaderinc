// The MakeHuman body's skin (Humanoid._build_mh): its texture, optionally pale (a vampire's
// pallor: the colour drained toward `pallor`, its light and shade kept). The see-through variant
// (mh_skin_fade, stealth) leaves out the ears and the inside of the mouth: tools/pipeline/
// mh_body.py marks them COLOR.r = 1 (seen through the head they showed as dark shapes).

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 pallor : source_color = vec3(0.85, 0.83, 0.85);
uniform float pale = 0.0;
uniform float rough = 0.88;
uniform float fade_alpha = 1.0;

void fragment() {
#ifdef FADE
	if (COLOR.r > 0.5 && COLOR.g < 0.5) {      // (bodies without the mask: white)
		discard;
	}
#endif
	vec3 c = texture(tex, UV).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(c, pallor * (0.45 + 0.9 * l), pale);
	ROUGHNESS = rough;
	SPECULAR = 0.2;
#ifdef FADE
	ALPHA = fade_alpha;
#endif
}
