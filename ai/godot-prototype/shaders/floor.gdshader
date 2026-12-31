shader_type spatial;
#include "common.gdshaderinc"

uniform int pattern = 0;    // boards, checker, marble lozenge, parquet, flagstone
uniform vec3 tint_a : source_color = vec3(0.3, 0.2, 0.12);
uniform vec3 tint_b : source_color = vec3(0.2, 0.13, 0.08);
uniform float gloss = 0.5;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// distance-to-seam mask that stays one pixel wide instead of shimmering
float seam(vec2 f, vec2 size, float w) {
	vec2 d = min(f, 1.0 - f) * size;
	float px = max(fwidth(wp.x), fwidth(wp.z));
	return smoothstep(w, w + px + 0.002, min(d.x, d.y));
}

vec3 plank(vec2 p, vec2 size, out float gap) {
	float row = floor(p.y / size.y);
	p.x += hash21(vec2(row, 3.7)) * size.x;
	vec2 g = p / size;
	vec2 id = vec2(floor(g.x), row);
	gap = seam(vec2(fract(g.x), fract(g.y)), size, 0.004);
	float tone = hash21(id + 1.3);
	float grain = fbm(vec2(p.x * 1.6 + tone * 40.0, p.y * 34.0));
	return mix(tint_b, tint_a, tone * 0.6 + grain * 0.5) * (0.78 + 0.4 * grain);
}

void fragment() {
	vec2 p = wp.xz;
	float gap = 1.0;
	vec3 c;
	float rough = 0.42;
	if (pattern == 0) {
		c = plank(p, vec2(2.1, 0.19), gap);
	} else if (pattern == 1 || pattern == 2) {
		vec2 q = pattern == 2 ? mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * p : p;
		float s = pattern == 2 ? 1.05 : 0.6;
		vec2 g = q / s;
		vec2 id = floor(g);
		gap = seam(fract(g), vec2(s), 0.006);
		float v = fbm(q * 1.5 + hash21(id) * 30.0 + fbm(q * 3.0) * 1.5);
		float vein = smoothstep(0.045, 0.0, abs(v - 0.5));
		c = mod(id.x + id.y, 2.0) < 0.5 ? tint_a * (1.0 - 0.3 * vein) : tint_b * (1.0 + 1.1 * vein);
		c *= 0.9 + 0.2 * hash21(id + 9.0);
		rough = 0.2;
	} else if (pattern == 3) {
		float s = 0.72;
		vec2 id = floor(p / s);
		vec2 f = mod(p, s);
		if (mod(id.x + id.y, 2.0) < 0.5) { f = f.yx; }
		vec2 g = vec2(f.x / s, f.y / (s / 5.0));
		gap = seam(vec2(g.x, fract(g.y)), vec2(s, s / 5.0), 0.003);
		float tone = hash21(id * 7.0 + floor(g.y));
		float grain = fbm(vec2(f.x * 2.0 + tone * 30.0, f.y * 40.0));
		c = mix(tint_b, tint_a, tone * 0.5 + grain * 0.5) * (0.8 + 0.35 * grain);
	} else {
		vec2 s = vec2(1.1, 0.75);
		float row = floor(p.y / s.y);
		vec2 g = vec2(p.x / s.x + 0.5 * mod(row, 2.0), p.y / s.y);
		vec2 id = floor(g);
		gap = seam(fract(g), s, 0.014);
		float n = fbm(p * 4.0 + hash21(id) * 20.0);
		c = mix(tint_b, tint_a, hash21(id) * 0.6 + n * 0.4);
		// moss in the joints
		c = mix(vec3(0.05, 0.09, 0.03), c, mix(1.0, gap, 0.8));
		rough = 0.75;
	}
	// Scuffs, and a century of dust drifting into the corners.
	float wear = fbm(p * 0.7);
	c *= 0.82 + 0.3 * wear;
	ALBEDO = c * mix(0.28, 1.0, gap);
	ROUGHNESS = clamp(rough + (1.0 - gloss) * 0.4 + 0.18 * (wear - 0.5) + (1.0 - gap) * 0.4, 0.08, 1.0);
	SPECULAR = 0.5;
}
