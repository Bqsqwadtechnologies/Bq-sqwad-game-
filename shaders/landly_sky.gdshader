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
uniform float storm = 0.0;         // 0 clear .. 1 thunderstorm (scripts/bq_weather.gd): grey sky, dark heavy clouds
uniform float flash = 0.0;         // lightning flash 0..1
uniform vec3 flash_dir = vec3(0.0, 0.3, -1.0);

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
	col = mix(col, horizon_color * 1.08, exp(-abs(up) * 18.0) * 0.6);          // bright haze band on the horizon
	if (up < 0.0) { col = mix(horizon_color, ground_color, clamp(-up * 4.0, 0.0, 1.0)); }
	// sun
	if (LIGHT0_ENABLED) {
		float sd = dot(d, LIGHT0_DIRECTION);
		float disk = smoothstep(0.9993, 0.9997, sd);
		float glow = pow(max(sd, 0.0), 24.0) * 0.55 + pow(max(sd, 0.0), 4.0) * 0.12;
		col += sun_tint * (disk * 6.0 + glow) * (1.0 - night) * (1.0 - storm * 0.95);
	}
	// clouds (only above the horizon): big cumulus with sun-lit edges and grey bellies, thin cirrus above
	if (up > 0.0) {
		vec2 uv = d.xz / (up + 0.12) * 1.25 + vec2(TIME * 0.005, TIME * 0.0018);
		float base = fbm(uv);
		float c = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover * 0.35, base);
		// light: sample the cloud a step towards the sun - thinner there means a bright rim
		vec3 sun_dir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
		float toward = fbm(uv + normalize(sun_dir.xz + vec2(0.0001)) * 0.12);
		float lit = clamp(0.55 + (base - toward) * 4.0, 0.0, 1.0);
		vec3 belly = mix(vec3(0.58, 0.62, 0.70), vec3(0.08, 0.09, 0.14), night);
		vec3 bright = mix(vec3(1.0, 0.99, 0.97), vec3(0.20, 0.22, 0.30), night);
		belly = mix(belly, belly * vec3(0.38, 0.40, 0.45), storm);
		bright = mix(bright, bright * vec3(0.62, 0.64, 0.68), storm);
		vec3 cloud_col = mix(belly, bright, lit);
		float sd2 = LIGHT0_ENABLED ? max(dot(d, LIGHT0_DIRECTION), 0.0) : 0.0;
		cloud_col += sun_tint * pow(sd2, 6.0) * 0.6 * (1.0 - night) * (1.0 - c * 0.5);     // silver lining near the sun
		cloud_col = mix(cloud_col, horizon_color, 0.45 * (1.0 - smoothstep(0.0, 0.35, up)));  // far clouds fade into haze
		float cirrus = smoothstep(0.55, 0.9, fbm(d.xz / (up + 0.3) * vec2(0.6, 3.0) + vec2(TIME * 0.003, 0.0))) * 0.35;
		col = mix(col, mix(vec3(1.0), horizon_color, 0.3) * mix(1.0, 0.2, night), cirrus * smoothstep(0.1, 0.4, up));
		col = mix(col, cloud_col, c * 0.92 * smoothstep(0.0, 0.08, up));
		// stars
		vec2 sp = floor(d.xz / (up + 0.25) * 140.0);
		float s = step(0.9965, hash(sp)) * (0.55 + 0.45 * sin(TIME * 2.0 + hash(sp + 3.1) * 40.0));
		col += vec3(s) * night * (1.0 - c) * smoothstep(0.05, 0.3, up);
		// moon
		float md = dot(d, normalize(moon_dir));
		col += vec3(0.92, 0.94, 1.0) * (smoothstep(0.9990, 0.9994, md) * 2.5 + pow(max(md, 0.0), 60.0) * 0.25) * night;
	}
	// storm: the whole dome turns a heavy blue-grey; lightning lights the clouds from inside
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(col, vec3(lum) * vec3(0.62, 0.66, 0.72), storm * 0.85);
	float fd = max(dot(d, normalize(flash_dir)), 0.0);
	col += vec3(0.75, 0.8, 1.0) * flash * (0.35 + pow(fd, 6.0) * 2.5) * smoothstep(-0.05, 0.1, up);
	COLOR = col;
}
