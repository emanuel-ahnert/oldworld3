#[compute]
#version 450
// Broken pixels (no number at all, or far brighter than anything in the game) set to their
// neighbour's colour, before the glow is made: one of them came out as a white ball on the screen
// (scripts/world/sound_pixels.gd).
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform image2D color;

// (by the bits: a compiler may take it that nothing is ever not a number)
bool broken(vec4 c) {
	uvec3 b = floatBitsToUint(c.rgb) & 0x7fffffffu;
	return any(greaterThan(b, uvec3(0x42200000u)));          // over 40.0, infinite, or no number
}

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = imageSize(color);
	if (p.x >= size.x || p.y >= size.y) {
		return;
	}
	vec4 c = imageLoad(color, p);
	if (!broken(c)) {
		return;
	}
	for (int i = 0; i < 8; i++) {
		ivec2 o = ivec2[8](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1), ivec2(2, 2), ivec2(-2, 2), ivec2(2, -2), ivec2(-2, -2))[i];
		vec4 q = imageLoad(color, clamp(p + o, ivec2(0), size - 1));
		if (!broken(q)) {
			imageStore(color, p, vec4(q.rgb, 1.0));
			return;
		}
	}
	// (all round it too: a bright patch, the sun's or a spell's, only kept within bounds)
	uvec3 b = floatBitsToUint(c.rgb) & 0x7fffffffu;
	imageStore(color, p, any(greaterThanEqual(b, uvec3(0x7f800000u))) ? vec4(0.5, 0.5, 0.5, 1.0) : vec4(min(c.rgb, vec3(40.0)), 1.0));
}
