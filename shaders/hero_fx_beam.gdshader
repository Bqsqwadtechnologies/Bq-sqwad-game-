shader_type spatial;
// Shared hero beam / lightning segment: a quad stretched along its local Y axis that turns to face the
// camera around that axis. Hot core in a lighter tint of the hero colour (never pure white), soft glow
// in the hero colour, a quick crackle flicker. Brightness is capped so ACES tonemapping keeps the hue.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 color : source_color = vec4(0.25, 0.65, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.55, 0.8, 1.0, 1.0);
uniform float life = 1.0;
uniform float flicker = 1.0;
uniform float seed = 0.0;
void vertex() {
	vec3 axis = MODEL_MATRIX[1].xyz;
	float len = length(axis);
	axis /= max(len, 0.0001);
	float wid = length(MODEL_MATRIX[0].xyz);
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - centre);
	vec3 side = cross(axis, to_cam);
	side = length(side) < 0.001 ? vec3(1.0, 0.0, 0.0) : normalize(side);
	vec3 world = centre + axis * VERTEX.y * len + side * VERTEX.x * wid;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}
float h(float x) { return fract(sin(x * 91.17 + seed) * 43758.5453); }
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float core = exp(-x * x * 40.0);
	float glow = exp(-x * 3.5) * 0.55;
	float f = mix(1.0, 0.6 + 0.4 * h(floor(TIME * 32.0)), flicker);
	vec3 c = mix(color.rgb * glow, core_color.rgb, core) * f * life;
	float m = max(max(c.r, c.g), c.b);
	if (m > 1.0) { c /= m; }
	ALBEDO = c;
	ALPHA = 1.0;
}
