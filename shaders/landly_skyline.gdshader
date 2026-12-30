shader_type spatial;
// Far-away skyline of Landly City (BQHorizon): simple boxes in facade colours, and at night a grid of
// lit office windows (about 40% on, per window hash) so the city glows across the bay.
render_mode cull_back, specular_schlick_ggx;
uniform float night = 0.0;
varying vec3 vcol;
varying vec2 face_uv;     // x = metres along the face, y = metres up
varying float is_top;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	vcol = COLOR.rgb;
	face_uv = UV;
	is_top = COLOR.a < 0.5 ? 1.0 : 0.0;
}

void fragment() {
	vec2 cell = floor(face_uv / vec2(2.6, 3.6));
	vec2 f = fract(face_uv / vec2(2.6, 3.6));
	float win = step(0.18, f.x) * step(f.x, 0.82) * step(0.3, f.y) * step(f.y, 0.85) * (1.0 - is_top);
	ALBEDO = mix(vcol, vcol * 0.55, win * 0.6);
	ROUGHNESS = mix(0.8, 0.25, win);
	float on = step(0.6, hash(cell + vec2(floor(face_uv.x / 400.0), 7.0)));
	vec3 warm = mix(vec3(1.0, 0.78, 0.45), vec3(0.75, 0.88, 1.0), hash(cell + 3.3));
	EMISSION = warm * win * on * night * 2.2;
}
