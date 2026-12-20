shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// One shared material for every overhead life bar; each bar sets its own values.
instance uniform float fill = 1.0;
instance uniform float ghost = 1.0;
instance uniform vec4 bar_color : source_color = vec4(0.2, 0.9, 0.35, 1.0);

void vertex() {
	// face the camera, keep a constant world size
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = UV;
	float border = step(uv.x, 0.025) + step(0.975, uv.x) + step(uv.y, 0.14) + step(0.86, uv.y);
	vec3 col = vec3(0.05, 0.06, 0.08);
	if (uv.x < ghost) col = vec3(0.95, 0.85, 0.55);
	if (uv.x < fill) col = bar_color.rgb * (0.85 + 0.3 * (1.0 - uv.y));
	if (border > 0.0) col = vec3(0.0);
	ALBEDO = col;
	ALPHA = 0.92;
}
