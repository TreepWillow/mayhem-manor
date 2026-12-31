shader_type spatial;
// Old silvered glass, tinted by which mirror it leads to. `sick` is the tell:
// a ghost is inside and the way through no longer goes where it should.
render_mode shadows_disabled;
#include "common.gdshaderinc"
uniform vec3 tone : source_color = vec3(1.0, 0.2, 0.2);
instance uniform float sick = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.04, 2.04);
	float ripple = fbm(p * 2.2 + vec2(TIME * 0.12, -TIME * 0.09));
	float sheen = smoothstep(0.10, 0.0, abs(fract((p.x + p.y * 0.6) * 0.8 + ripple * 0.35 - TIME * 0.05) - 0.5) - 0.02);
	vec3 calm = tone * (0.015 + 0.10 * ripple * ripple) + vec3(0.012, 0.016, 0.022) + (tone * 0.5 + 0.12) * sheen * 0.22;
	float r = length(p * vec2(1.0, 0.6));
	float a = atan(p.y, p.x) - 4.0 / (r + 0.3) - TIME * 4.0;
	float arms = 0.5 + 0.5 * sin(a * 4.0 + fbm(p * 4.0 - TIME) * 5.0);
	vec3 ill = mix(vec3(0.02, 0.05, 0.01), vec3(0.45, 1.0, 0.12), arms);
	float cracks = smoothstep(0.03, 0.0, abs(fbm(p * 3.3 + 9.0) - 0.5));
	ill = mix(ill, vec3(0.0), cracks * 0.8);
	ALBEDO = mix(vec3(0.05, 0.06, 0.075), vec3(0.02), sick);
	METALLIC = 0.6;
	ROUGHNESS = 0.12;
	EMISSION = mix(calm, ill * 0.8, sick);
}
