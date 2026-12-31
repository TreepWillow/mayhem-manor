shader_type canvas_item;

uniform float danger = 0.0;      // your own Sanity running out
uniform float spectral = 0.0;    // seen through a ghost's eyes

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p * vec2(1.0, 0.85)) * 1.5;
	float v = smoothstep(0.55, 1.25, r);
	float beat = 0.65 + 0.35 * sin(TIME * (4.0 + danger * 5.0));
	vec3 c = mix(vec3(0.0), vec3(0.02, 0.10, 0.16), spectral);
	c = mix(c, vec3(0.45, 0.0, 0.02), danger * beat);
	COLOR = vec4(c, v * mix(0.62, 0.92, danger));
}
