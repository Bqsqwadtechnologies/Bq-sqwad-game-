shader_type spatial;
// Hero energy flare (shared by every hero): a soft glowing core with four/eight star spikes, always facing the camera.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.3, 0.72, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.6, 0.86, 1.0);
uniform float intensity = 1.0;
uniform float spikes = 4.0;
uniform float spin = 0.6;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) + TIME * spin;
	float core = exp(-r * r * 18.0);
	float halo = exp(-r * 3.2) * 0.55;
	float star = pow(abs(cos(a * spikes * 0.5)), 28.0) * exp(-r * 2.2) * (1.0 - r);
	float v = clamp(core + halo + star * 1.4, 0.0, 4.0) * intensity * smoothstep(1.0, 0.85, r);
	vec3 c = mix(color.rgb, core_color.rgb, clamp(core * 1.5 + star * 0.4, 0.0, 1.0)) * v;
	float m = max(max(c.r, c.g), c.b);
	if (m > 1.0) { c /= m; }   // keep the hero colour: no blow-out to white under ACES
	ALBEDO = c;
	ALPHA = 1.0;
}
