shader_type spatial;
// A hole in a painting: colour going down a drain.
render_mode unshaded, cull_disabled, shadows_disabled;
#include "common.gdshaderinc"
uniform vec3 tone : source_color = vec3(0.6, 0.25, 1.0);
uniform bool both = true;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.7, 2.0);
	float r = length(p);
	float a = atan(p.y, p.x) + 5.0 / (r + 0.35) + TIME * 2.6;
	float arms = 0.5 + 0.5 * sin(a * 3.0 + fbm(p * 3.0 + TIME * 0.4) * 4.0);
	vec3 c = mix(tone * 0.10, tone * 1.9, arms * smoothstep(0.0, 0.7, r));
	c += tone * 1.6 * smoothstep(0.75, 1.15, r) * (0.7 + 0.3 * sin(TIME * 9.0));
	ALBEDO = c * smoothstep(0.02, 0.25, r);
}
