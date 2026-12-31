shader_type spatial;
// One shader for every solid thing. `kind` picks the surface, vertex colour
// picks the tint, UVs are in metres with U along the grain.
#include "common.gdshaderinc"

uniform int kind = 0;   // paint, wood, metal, cloth, glow, leaf, marble, wallpaper, stone

instance uniform vec4 haunt : source_color = vec4(0.0);   // rgb, a = strength
instance uniform float charge = 0.0;                      // 0..1 while winding up

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (kind == 5) {
		float sway = sin(TIME * 1.1 + wp.x * 1.7 + wp.z) * 0.03 * VERTEX.y;
		VERTEX.x += sway;
	}
}

float damask(vec2 uv) {
	// A half-drop repeat of a lobed medallion: mirrored petals on a stem.
	vec2 cell = vec2(0.62, 0.86);
	vec2 g = uv / cell;
	float col = floor(g.x);
	g.y += mod(col, 2.0) * 0.5;
	vec2 p = (fract(g) - 0.5) * cell;
	p.x = abs(p.x);
	float a = atan(p.x, p.y);
	float r = length(p);
	float petals = 0.17 + 0.075 * cos(a * 6.0) + 0.05 * cos(a * 2.0);
	float w = 0.008;
	float outer = smoothstep(petals + w, petals - w, r);
	float inner = smoothstep(petals * 0.62 + w, petals * 0.62 - w, r);
	float core = smoothstep(petals * 0.34 + w, petals * 0.34 - w, r);
	float stem = smoothstep(0.012, 0.006, abs(p.x)) * step(0.2, abs(p.y));
	return clamp(outer - inner * 0.75 + core + stem * 0.7, 0.0, 1.0);
}

void fragment() {
	// Haunted things are never cut: one of them may be you.
	if (haunt.a <= 0.0 && cut_away(wp, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) {
		discard;
	}
	vec3 c = COLOR.rgb;
	float rough = 0.8;
	float metal = 0.0;
	float spec = 0.4;
	if (kind == 0) {
		c *= 0.92 + 0.14 * fbm(UV * 5.0);
	} else if (kind == 1) {
		float wander = fbm(vec2(UV.x * 0.9, UV.y * 3.0)) * 5.0;
		float rings = 0.5 + 0.5 * sin(UV.y * 46.0 + wander * 2.4);
		float fibre = vnoise(vec2(UV.x * 3.0, UV.y * 95.0));
		c *= mix(0.66, 1.12, rings * 0.55 + fibre * 0.45);
		rough = 0.34 + 0.22 * fibre;
		spec = 0.5;
	} else if (kind == 2) {
		metal = 0.9;
		rough = 0.27 + 0.25 * fbm(UV * 9.0);
		c *= 0.9 + 0.2 * fbm(UV * 4.0);
	} else if (kind == 3) {
		float weave = sin(UV.x * 420.0) * sin(UV.y * 420.0);
		c *= 0.94 + 0.05 * weave + 0.10 * fbm(UV * 6.0);
		c += c * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.7;
		rough = 0.95;
		spec = 0.15;
	} else if (kind == 4) {
		EMISSION = c * (2.6 + 0.5 * sin(TIME * 9.0 + wp.x * 5.0) * sin(TIME * 5.3 + wp.z * 3.0));
	} else if (kind == 5) {
		c *= 0.75 + 0.5 * fbm(UV * 8.0);
		rough = 0.6;
		BACKLIGHT = c * 0.4;
	} else if (kind == 6) {
		float v = fbm(UV * 1.6 + fbm(UV * 3.0) * 1.6);
		c *= mix(1.0, 0.62, smoothstep(0.05, 0.0, abs(v - 0.5)));
		rough = 0.22;
	} else if (kind == 7) {
		float d = damask(UV);
		float stripe = smoothstep(0.48, 0.5, abs(fract(UV.x / 0.31) - 0.5));
		c = mix(c, c * 1.75 + vec3(0.018, 0.012, 0.004), d);
		c *= 1.0 - 0.18 * stripe;
		// Damp creeping down from the cornice and soot over the rail.
		c *= 0.72 + 0.4 * fbm(UV * vec2(0.9, 0.5));
		rough = mix(0.88, 0.5, d);
	} else if (kind == 8) {
		// Coursed rubble: staggered blocks, each its own shade, wet near the floor.
		vec2 cell = vec2(0.66, 0.34);
		vec2 g = UV / cell;
		float row = floor(g.y);
		g.x += mod(row, 2.0) * 0.5 + 0.17 * sin(row * 2.7);
		vec2 f = fract(g);
		vec2 e = min(f, 1.0 - f) * cell;
		float wob = 0.012 * vnoise(UV * 14.0);
		float face = smoothstep(0.006, 0.030, min(e.x, e.y) - wob);
		float shade = vnoise(floor(g) * 7.31 + 3.0);
		c *= mix(0.30, 0.72 + 0.55 * shade, face) * (0.78 + 0.36 * fbm(UV * 4.0));
		rough = 0.92 - 0.35 * smoothstep(1.1, 0.0, wp.y) * face;
	}
	if (haunt.a > 0.0) {
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		float throb = 0.75 + 0.25 * sin(TIME * 5.0);
		EMISSION += haunt.rgb * haunt.a * (rim * 1.7 + 0.05) * throb;
	}
	EMISSION += vec3(1.0, 0.62, 0.25) * charge * 0.55;
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
}
