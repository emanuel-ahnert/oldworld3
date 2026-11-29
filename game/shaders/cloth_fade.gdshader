// The same, see-through (a rogue in stealth: Humanoid.set_fade). Its own shader: the instance
// transparency of the plain one left the trousers and boots out altogether.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

#define FADE
#include "res://shaders/cloth.gdshaderinc"
