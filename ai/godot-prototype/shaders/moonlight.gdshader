shader_type spatial;
// The patch a tall window throws on the floor, panes and all.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform vec3 tone : source_color = vec3(0.35, 0.5, 0.95);

void fragment() {
	vec2 g = UV * vec2(2.0, 4.0);
	vec2 f = abs(fract(g) - 0.5);
	float pane = smoothstep(0.49, 0.42, f.x) * smoothstep(0.49, 0.42, f.y);
	float soft = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	ALBEDO = tone;
	ALPHA = pane * soft * mix(0.42, 0.06, UV.y);
}
