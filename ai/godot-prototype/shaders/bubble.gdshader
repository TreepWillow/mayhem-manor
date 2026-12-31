shader_type spatial;
// The half second in which nothing can touch the body.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float sweep = smoothstep(0.92, 1.0, sin(VERTEX.y * 9.0 - TIME * 16.0));
	ALBEDO = vec3(0.65, 0.88, 1.0);
	ALPHA = rim * 0.55 + sweep * rim * 0.5;
}
