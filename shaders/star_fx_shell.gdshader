shader_type spatial;
// Star Nova blast shell: a fresnel energy sphere with flowing bands; `life` fades it out.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.3, 0.72, 1.0);
uniform vec4 accent : source_color = vec4(1.0, 0.85, 0.4, 1.0);
uniform float life = 1.0;
void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.6);
	float bands = 0.5 + 0.5 * sin(UV.y * 40.0 - TIME * 14.0 + sin(UV.x * 31.4) * 2.0);
	vec3 c = mix(color.rgb, accent.rgb, bands * 0.5);
	vec3 o = c * (fres * 1.8 + bands * 0.15) * life;
	float m = max(max(o.r, o.g), o.b);
	if (m > 1.0) { o /= m; }
	ALBEDO = o;
	ALPHA = 1.0;
}
