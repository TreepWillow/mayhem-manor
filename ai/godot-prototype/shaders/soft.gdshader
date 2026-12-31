shader_type spatial;
// Soft round billboard: dust, sparks, candle haloes, motes.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;

uniform bool puff = false;
instance uniform vec4 tone : source_color = vec4(1.0);

void vertex() {
	mat4 m = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]),
		normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	m = m * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = puff ? smoothstep(1.0, 0.2, r) : pow(max(1.0 - r, 0.0), 2.2);
	ALBEDO = tone.rgb * COLOR.rgb;
	ALPHA = a * tone.a * COLOR.a;
}
