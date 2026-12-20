shader_type spatial;
// Ground shockwave ring: a bright thin band with a soft inner wash and sparkle noise; fades with `life`.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.3, 0.72, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.6, 0.86, 1.0);
uniform float life = 1.0;
uniform float width = 0.08;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float band = smoothstep(width, 0.0, abs(r - (1.0 - width))) ;
	float wash = smoothstep(1.0, 0.2, r) * 0.18;
	float a = atan(p.y, p.x);
	float sparkle = step(0.93, h(floor(vec2(a * 40.0, r * 30.0)) + floor(TIME * 12.0))) * band;
	float v = (band * 1.6 + wash + sparkle * 2.0) * life * step(r, 1.0);
	vec3 c = mix(color.rgb, core_color.rgb, clamp(band * 0.5 + sparkle, 0.0, 1.0)) * v;
	float m = max(max(c.r, c.g), c.b);
	if (m > 1.0) { c /= m; }
	ALBEDO = c;
	ALPHA = 1.0;
}
