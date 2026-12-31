shader_type spatial;
// Landly rain: thousands of falling streaks in ONE mesh, animated entirely on the GPU.
// Every drop lives in a box that follows the camera and wraps round, so it is always raining around you
// without any per-frame script work. scripts/bq_weather.gd only sets `amount` and `wind`.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
uniform float amount = 0.0;            // 0 none .. 1 downpour (drops above amount*N are hidden)
uniform vec3 box = vec3(34.0, 22.0, 34.0);
uniform float speed = 17.0;            // m/s
uniform vec2 wind = vec2(1.5, 0.6);    // m/s drift
uniform float length_m = 0.75;
uniform float width_m = 0.018;
uniform vec4 tint : source_color = vec4(0.78, 0.84, 0.92, 0.32);
varying float v_a;
void vertex() {
	vec3 seed = COLOR.rgb;                       // 0..1 random spot in the box
	float rank = COLOR.a;                        // 0..1 drop index for the amount cut-off
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	float t = TIME * speed / box.y + seed.y;
	float fall = fract(t);
	vec3 drift = vec3(wind.x, 0.0, wind.y) * (TIME + seed.y * 3.0);
	vec3 p;
	p.xz = mod(seed.xz * box.xz + drift.xz - cam.xz + box.xz * 0.5, box.xz) + cam.xz - box.xz * 0.5;
	p.y = cam.y + box.y * 0.6 - fall * box.y;
	vec3 dir = normalize(vec3(wind.x, -speed, wind.y));
	vec3 side = normalize(cross(dir, normalize(cam - p) + vec3(0.0001)));
	p += dir * length_m * UV.y + side * width_m * (UV.x - 0.5) * 2.0;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	float dist = length(cam - p);
	v_a = step(rank, amount) * smoothstep(1.0, 3.0, dist) * (1.0 - smoothstep(box.x * 0.3, box.x * 0.5, dist));
}
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a * v_a * (1.0 - abs(UV.x - 0.5) * 1.6) * smoothstep(0.0, 0.3, UV.y);
}
