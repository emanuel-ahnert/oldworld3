// The same, see-through (a rogue in stealth: Humanoid.set_fade). Its own shader: the instance
// transparency of the plain one left the trousers and boots out altogether.
shader_type spatial;
render_mode cull_back;   // (see-through by dithering: Humanoid.set_fade)   // outer sides only: the beard and the hair's inside showed through a faded head

#define FADE
#include "res://shaders/cloth.gdshaderinc"
