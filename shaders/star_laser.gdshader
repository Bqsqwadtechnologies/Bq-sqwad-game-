shader_type spatial;
// Star's laser beam: bright core with energy rippling along it.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 beam_color : source_color = vec4(1.0, 0.25, 0.7, 1.0);
uniform float strength = 1.0;
uniform float length_m = 10.0;

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float ripple = 0.65 + 0.35 * sin(UV.y * length_m * 6.0 - TIME * 55.0);
	float flicker = 0.85 + 0.15 * sin(TIME * 90.0);
	ALBEDO = beam_color.rgb;
	ALPHA = clamp(pow(facing, 1.2) * ripple * flicker * strength * beam_color.a, 0.0, 1.0);
}
