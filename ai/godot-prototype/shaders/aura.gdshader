shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
// The Clock's time field: a turning dial drawn on the floor.

uniform vec3 tone : source_color = vec3(0.45, 0.6, 1.0);
instance uniform float strength = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.x, -p.y);
	float edge = smoothstep(0.03, 0.0, abs(r - 0.965));
	float ticks = smoothstep(0.45, 0.5, abs(fract(a / 6.28318 * 12.0) - 0.5)) * step(0.84, r) * step(r, 0.94);
	float small = smoothstep(0.42, 0.5, abs(fract(a / 6.28318 * 60.0) - 0.5)) * step(0.90, r) * step(r, 0.94);
	float hand = 0.0;
	for (int i = 0; i < 2; i++) {
		float w = TIME * (i == 0 ? 1.4 : 0.35);
		vec2 q = vec2(p.x * cos(w) + p.y * sin(w), -p.x * sin(w) + p.y * cos(w));
		hand += smoothstep(0.022, 0.008, abs(q.x)) * step(0.0, q.y) * step(q.y, i == 0 ? 0.80 : 0.52);
	}
	float ripple = 0.5 + 0.5 * sin(r * 26.0 - TIME * 2.2);
	float v = edge * 1.3 + (ticks + small * 0.5) * 0.9 + hand * 0.55 + 0.10 + ripple * 0.07;
	ALBEDO = tone * 1.6;
	ALPHA = v * step(r, 1.0) * strength;
}
