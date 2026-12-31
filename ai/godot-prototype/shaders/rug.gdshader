shader_type spatial;
#include "common.gdshaderinc"

uniform vec2 size = vec2(4.0, 2.0);
uniform vec3 field : source_color = vec3(0.35, 0.05, 0.08);
uniform vec3 trim : source_color = vec3(0.75, 0.55, 0.25);
uniform vec3 dark : source_color = vec3(0.07, 0.05, 0.13);

void fragment() {
	vec2 p = (UV - 0.5) * size;
	vec2 edge = size * 0.5 - abs(p);
	float e = min(edge.x, edge.y);
	vec3 c = field;
	// repeating lozenges in the field
	vec2 g = p / 0.46;
	vec2 f = abs(fract(g) - 0.5);
	float loz = f.x + f.y;
	c = mix(c, field * 1.7, smoothstep(0.30, 0.27, loz));
	c = mix(c, trim, smoothstep(0.12, 0.09, loz));
	// centre medallion
	float a = atan(p.y, p.x);
	float r = length(p) / min(size.x, size.y);
	float m = r - 0.29 - 0.035 * cos(a * 8.0);
	c = mix(c, dark, smoothstep(0.01, -0.01, m));
	c = mix(c, trim, smoothstep(0.018, 0.006, abs(m)));
	c = mix(c, field * 1.5, smoothstep(0.01, -0.01, r - 0.15 - 0.04 * cos(a * 6.0)));
	c = mix(c, trim, smoothstep(0.01, -0.01, r - 0.06));
	// borders
	float along = edge.x < edge.y ? p.y : p.x;
	if (e < 0.34) { c = dark; c = mix(c, trim, smoothstep(0.10, 0.07, abs(e - 0.19) + abs(fract(along / 0.3) - 0.5) * 0.14)); }
	if (abs(e - 0.35) < 0.02 || abs(e - 0.045) < 0.02) { c = trim; }
	c *= 0.72 + 0.35 * vnoise(p * 60.0) + 0.12 * fbm(p * 2.0);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
