// The wind (world/wind.gd sets these globals): trees and bushes (shaders/leaf, bark), the grass.
global uniform vec2 wind_dir;        // the way it blows (unit, x z)
global uniform float wind_speed;     // m/s
global uniform float wind_gust;      // 0..1, the gusts now
global uniform vec2 wind_shift;      // m the air has moved (wrapped at 1000 m)
// The swaying's clock (s): runs faster in a strong wind (Wind integrates it). Every wave here
// runs on it at a fixed frequency: a frequency that changed with the wind or the gusts
// (sin(TIME * (a + b * gust))) jumped the phase by TIME times the change, and the leaves flapped
// madly in any real wind.
global uniform float wind_time;

// How hard it pushes: 0 still .. about 0.7 in a gale (Wind.force).
float wind_force() {
	return wind_speed * wind_speed / (wind_speed * wind_speed + 120.0);
}

// The gusts at a spot (0..1): cells of stronger wind carried along with the air. Waves on a
// 1000 m lattice (whole turns over the wrap of wind_shift: no jump when it wraps).
float wind_gust_at(vec2 xz) {
	vec2 q = (xz - wind_shift) * (6.2831853 / 1000.0);
	float g = sin(dot(q, vec2(11.0, 7.0)) + 0.3) * 0.35
		+ sin(dot(q, vec2(-9.0, 16.0)) + 1.7) * 0.3
		+ sin(dot(q, vec2(23.0, -19.0)) + 4.1) * 0.2
		+ sin(dot(q, vec2(-31.0, -27.0)) + 2.6) * 0.15;
	return clamp(0.5 + g, 0.0, 1.0) * (0.55 + 0.45 * wind_gust);
}

// A tree's (or bush's) bend at a point h (0 foot .. 1 top) of a tree `height` m tall rooted at
// `root` (world): leaning with the wind, swaying in it (taller trees slower), harder in the
// gusts; the trunk stiff at its foot. World-space offset; the point drops a little as it bends
// (the tree doesn't stretch).
vec3 wind_bend(vec3 root, float h, float height, float time) {
	float f = wind_force();
	float g = wind_gust_at(root.xz);
	float ph = dot(root.xz, vec2(0.37, 0.71));
	float freq = 1.5 / sqrt(max(height, 0.8) / 8.0);
	float sw = sin(time * freq + ph) * 0.65 + sin(time * freq * 2.3 + ph * 1.7) * 0.25;
	float lean = f * (0.45 + 0.9 * g);
	float osc = sw * (0.06 + 0.5 * f * g);
	float bend = h * h;
	vec2 side = vec2(-wind_dir.y, wind_dir.x);
	vec2 o = (wind_dir * (lean + osc) + side * sw * (0.03 + 0.12 * f)) * bend * height * 0.08;
	float drop = dot(o, o) / max(2.0 * height * max(h, 0.1), 0.1);
	return vec3(o.x, -drop, o.y);
}

// The limbs bobbing on their own, more the farther out from the trunk (r) and the harder it
// blows: slow waves running through the crown. World-space offset of a point `p` (world).
vec3 wind_branch(vec3 p, vec3 root, float height, float time) {
	float f = wind_force();
	float g = wind_gust_at(root.xz);
	float r = length(p.xz - root.xz);
	float a = (0.006 + 0.05 * f * (0.3 + g)) * r;
	float s = sin(time * 2.0 + dot(p, vec3(0.45, 0.3, 0.55)));
	return vec3(wind_dir.x * 0.5, 1.0, wind_dir.y * 0.5) * s * a;
}

// Leaves fluttering (a quick shiver, more in the gusts), world-space offset of a leaf vertex at
// `p` (world) on a tree of `height` m, h up it.
vec3 wind_flutter(vec3 p, vec3 root, float h, float height, float time) {
	float f = wind_force();
	float g = wind_gust_at(root.xz);
	float a = (0.015 + 0.09 * f * (0.4 + g)) * min(height / 10.0 + 0.3, 1.0) * clamp(h * 1.6, 0.0, 1.0);
	// (still where a leaf meets the trunk: a palm frond's foot stays in the crown)
	a *= clamp(length(p.xz - root.xz) / max(height * 0.12, 0.05), 0.0, 1.0);
	float s = sin(time * 4.2 + dot(p, vec3(2.1, 1.7, 2.9)));
	float c = cos(time * 3.4 + dot(p, vec3(1.3, 2.3, 0.9)));
	return vec3(wind_dir.x * s + c * 0.4, (s - c) * 0.5, wind_dir.y * s - c * 0.4) * a;
}

// A world-space offset into the model's own space (MultiMesh instances: turned and scaled
// alike on every axis: the rotation's transpose over the scale squared).
vec3 wind_to_model(mat4 model, vec3 off) {
	float sc2 = max(dot(model[0].xyz, model[0].xyz), 1e-6);
	return transpose(mat3(model)) * off / sc2;
}
