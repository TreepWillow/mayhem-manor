// Shared by everything in the manor that can come between the camera and the player.

// xyz: what the camera is following. w: how wide a hole to cut, 0 for none.
global uniform vec4 cut_focus;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.03 + 17.1) * 0.29 + vnoise(p * 4.1 + 5.7) * 0.16;
}

float bayer4(vec2 frag) {
	ivec2 p = ivec2(mod(frag, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[p.y * 4 + p.x]) + 0.5) / 16.0;
}

// Dissolve whatever stands between the camera and the player. A ghost drifts
// through walls, so its camera has to be able to see through them as well.
bool cut_away(vec3 wp, vec3 cam, vec2 frag) {
	if (cut_focus.w < 0.01) {
		return false;
	}
	vec3 axis = cam - cut_focus.xyz;
	float len = max(length(axis), 0.01);
	axis /= len;
	float t = dot(wp - cut_focus.xyz, axis);
	if (t < 0.95) {        // never the player themselves
		return false;
	}
	float r = length(wp - cut_focus.xyz - axis * t);
	return smoothstep(0.6, 1.0, r / cut_focus.w) < bayer4(frag);
}
