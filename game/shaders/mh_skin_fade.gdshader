// The MakeHuman body's skin, see-through (stealth): shaders/mh_skin.gdshaderinc without the ears
// and the inside of the mouth. Outer sides only (drawn from both, the face showed through the
// back of the head).
shader_type spatial;
render_mode cull_back;   // (see-through by dithering: Humanoid.set_fade)

#define FADE
#include "res://shaders/mh_skin.gdshaderinc"
