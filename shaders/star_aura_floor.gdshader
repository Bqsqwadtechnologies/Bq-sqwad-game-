shader_type spatial;
// Star's aura: rings of light that pulse out from her feet to a club-like beat, with spinning rays.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 main_color : source_color = vec4(1.0, 0.3, 0.72, 1.0);
uniform vec4 accent_color : source_color = vec4(1.0, 0.82, 0.95, 1.0);
uniform float intensity = 1.0;
uniform float hue_cycle = 0.0;
uniform float swirl = 0.0;
uniform float bpm = 118.0;

vec3 hue_rotate(vec3 c, float h) {
	const vec3 k = vec3(0.57735);
	float ca = cos(h * 6.28318);
	return c * ca + cross(k, c) * sin(h * 6.28318) + k * dot(k, c) * (1.0 - ca);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float t = TIME;
	float beat_phase = fract(t * bpm / 60.0);
	float beat = exp(-beat_phase * 5.0);
	float rings = 0.0;
	for (int i = 0; i < 3; i++) {
		float rr = fract(t * 0.42 + float(i) / 3.0);
		rings += smoothstep(0.055, 0.0, abs(r - rr)) * (1.0 - rr);
	}
	float base = smoothstep(1.0, 0.0, r) * (0.18 + 0.22 * beat);
	float rays = pow(0.5 + 0.5 * sin(a * 7.0 + t * 1.6 + r * swirl * 9.0), 10.0) * smoothstep(1.0, 0.15, r) * 0.4;
	float edge = smoothstep(0.035, 0.0, abs(r - 0.9)) * (0.45 + 0.55 * beat);
	float sparkle = step(0.985, fract(sin(dot(floor(p * 22.0), vec2(12.9898, 78.233)) + floor(t * 6.0)) * 43758.5453)) * smoothstep(1.0, 0.3, r);
	vec3 col = mix(main_color.rgb, accent_color.rgb, clamp(rings + sparkle, 0.0, 1.0));
	if (hue_cycle > 0.0) {
		col = hue_rotate(col, t * 0.2 * hue_cycle + r * 0.3);
	}
	float alpha = (base + rings * 0.9 + rays + edge + sparkle) * intensity * step(r, 1.0);
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
