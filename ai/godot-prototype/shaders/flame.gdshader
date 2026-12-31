shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
#include "common.gdshaderinc"

uniform float wide = 1.0;

void vertex() {
	// Upright billboard: turns to face the camera but never lies down.
	vec3 fwd = normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0001, INV_VIEW_MATRIX[2].z));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
	mat4 m = mat4(vec4(side * length(MODEL_MATRIX[0].xyz), 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(fwd, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);
	float t = TIME * 2.4 + NODE_POSITION_WORLD.x * 7.0 + NODE_POSITION_WORLD.z * 3.0;
	p.x += (vnoise(vec2(p.y * 3.0 * wide - t * 1.6, t * 0.3)) - 0.5) * 0.7 * p.y;
	float body = 1.0 - abs(p.x) / max((1.0 - p.y) * 0.62 * smoothstep(-0.05, 0.22, p.y) + 0.001, 0.001);
	if (wide > 1.5) {
		body = 1.0 - abs(p.x) - p.y * 0.9;
		body *= 0.55 + 0.9 * fbm(vec2(p.x * 4.0, p.y * 2.5 - t * 1.4));
		body = body * 1.9 - 0.35;
	}
	float a = smoothstep(0.0, 0.5, body) * smoothstep(1.0, 0.75, p.y);
	ALBEDO = mix(vec3(1.0, 0.28, 0.05), vec3(1.0, 0.82, 0.45), smoothstep(0.1, 0.9, body)) * 2.4;
	ALPHA = a;
}
