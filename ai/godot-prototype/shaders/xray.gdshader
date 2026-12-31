shader_type spatial;
// Drawn over a character as an overlay, only where something solid hides it:
// anyone the whole map can see glows through the walls.
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// Its own slot: an overlay shares per-instance storage with the material under it,
// and slots are otherwise handed out from 0 in both.
instance uniform vec4 xray : source_color, instance_index(6) = vec4(0.4, 0.8, 1.0, 1.0);

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float scene_z = v.z / v.w;
	// Tolerance keeps an arm behind a chest from counting as hidden.
	float hidden = smoothstep(0.5, 0.8, scene_z - VERTEX.z);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.3);
	ALBEDO = xray.rgb * (0.55 + 2.2 * rim) * (0.85 + 0.15 * sin(TIME * 3.0));
	ALPHA = hidden * xray.a;
}
