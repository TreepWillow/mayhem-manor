shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, shadows_disabled;

instance uniform vec4 tint : source_color = vec4(0.4, 0.8, 1.0, 1.0);
instance uniform vec3 drag = vec3(0.0);     // which way the sheet trails, local space

void vertex() {
	// Zero at the shoulders, one at the hem: the lower it is, the more it moves.
	float low = clamp((0.62 - VERTEX.y) / 1.05, 0.0, 1.0);
	float a = atan(VERTEX.x, VERTEX.z);
	VERTEX.y += sin(a * 5.0 + TIME * 4.0) * 0.07 * low * low;
	VERTEX.xz *= 1.0 + sin(a * 5.0 + TIME * 4.0) * 0.10 * low;
	VERTEX += drag * low * low;
	VERTEX.x += sin(TIME * 2.6 + VERTEX.y * 5.0) * 0.05 * low;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	ALBEDO = mix(tint.rgb, vec3(1.0), 0.35);
	EMISSION = tint.rgb * (0.22 + 1.05 * rim);
	ALPHA = clamp(0.62 + 0.38 * rim, 0.0, 1.0) * tint.a;
	ROUGHNESS = 0.6;
}
