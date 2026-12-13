shader_type spatial;
// A soft glowing outline around Star's body with light flowing upwards.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 main_color : source_color = vec4(1.0, 0.3, 0.72, 1.0);
uniform vec4 accent_color : source_color = vec4(1.0, 0.82, 0.95, 1.0);
uniform float intensity = 1.0;
uniform float hue_cycle = 0.0;

vec3 hue_rotate(vec3 c, float h) {
	const vec3 k = vec3(0.57735);
	float ca = cos(h * 6.28318);
	return c * ca + cross(k, c) * sin(h * 6.28318) + k * dot(k, c) * (1.0 - ca);
}

void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	float flow = 0.5 + 0.5 * sin(UV.y * 28.0 + TIME * 5.0 + sin(UV.x * 18.85 + TIME * 1.3) * 1.6);
	float fade = smoothstep(1.0, 0.75, UV.y) * smoothstep(0.0, 0.2, UV.y);
	vec3 col = mix(main_color.rgb, accent_color.rgb, flow * 0.6);
	if (hue_cycle > 0.0) {
		col = hue_rotate(col, TIME * 0.2 * hue_cycle + UV.y);
	}
	ALBEDO = col;
	ALPHA = clamp(fres * (0.45 + 0.55 * flow) * fade * intensity, 0.0, 1.0);
}
