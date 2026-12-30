// The vegetation's end of view (scatter.gd): each tree goes by its own distance, over the last
// FAR_FADE m of the view range (own_end: the land's own, where it is shorter; 0: never), as a
// screen-door dither. Godot's own fade took a whole chunk of trees at once, and draws what fades
// see-through and without depth: trunks and boughs showed through the needles from one step to the next.
global uniform float trees_end;
uniform float own_end = 0.0;

const float FAR_FADE = 12.0;

float far_seen(vec3 tree, vec3 eye) {
	float end = min(trees_end, own_end);
	return own_end <= 0.0 ? 1.0 : 1.0 - smoothstep(end - FAR_FADE, end, distance(eye, tree));
}
