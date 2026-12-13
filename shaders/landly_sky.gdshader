shader_type sky;
// Landly City sky: gradient, sun disk + glow, drifting clouds, stars and moon at night.
// Uniforms are driven by scripts/landly_day_night.gd from the player's device clock.
uniform vec3 top_color : source_color = vec3(0.22, 0.45, 0.85);
uniform vec3 horizon_color : source_color = vec3(0.75, 0.86, 0.97);
uniform vec3 ground_color : source_color = vec3(0.32, 0.30, 0.28);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.95, 0.85);
uniform float night = 0.0;          // 0 day .. 1 full night
uniform float cloud_cover = 0.45;
uniform vec3 moon_dir = vec3(0.3, 0.6, -0.7);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, -1.0, 1.0);
	vec3 col = mix(horizon_color, top_color, pow(clamp(up, 0.0, 1.0), 0.55));
	if (up < 0.0) { col = mix(horizon_color, ground_color, clamp(-up * 4.0, 0.0, 1.0)); }
	// sun
	if (LIGHT0_ENABLED) {
		float sd = dot(d, LIGHT0_DIRECTION);
		float disk = smoothstep(0.9993, 0.9997, sd);
		float glow = pow(max(sd, 0.0), 24.0) * 0.55 + pow(max(sd, 0.0), 4.0) * 0.12;
		col += sun_tint * (disk * 6.0 + glow) * (1.0 - night);
	}
	// clouds (only above the horizon)
	if (up > 0.0) {
		vec2 uv = d.xz / (up + 0.18) * 1.6 + vec2(TIME * 0.006, TIME * 0.002);
		float c = smoothstep(1.0 - cloud_cover, 1.0, fbm(uv));
		vec3 cloud_col = mix(vec3(1.0, 0.98, 0.95), vec3(0.16, 0.18, 0.26), night);
		cloud_col = mix(cloud_col, sun_tint, 0.25 * (1.0 - night));
		col = mix(col, cloud_col, c * 0.8 * smoothstep(0.0, 0.12, up));
		// stars
		vec2 sp = floor(d.xz / (up + 0.25) * 140.0);
		float s = step(0.9965, hash(sp)) * (0.55 + 0.45 * sin(TIME * 2.0 + hash(sp + 3.1) * 40.0));
		col += vec3(s) * night * (1.0 - c) * smoothstep(0.05, 0.3, up);
		// moon
		float md = dot(d, normalize(moon_dir));
		col += vec3(0.92, 0.94, 1.0) * (smoothstep(0.9990, 0.9994, md) * 2.5 + pow(max(md, 0.0), 60.0) * 0.25) * night;
	}
	COLOR = col;
}
