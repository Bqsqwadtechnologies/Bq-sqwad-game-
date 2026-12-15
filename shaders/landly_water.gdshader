shader_type spatial;
// LANDLY WATER — sea, harbour, fountains and pools (scripts/water_look.gd puts it on every water mesh).
// Moving waves from layered sine swells (no textures, runs on the Compatibility renderer), deep/shallow
// colour by viewing angle, sky reflection (Fresnel) and a sharp sun glint. Waves fade with distance so
// the far sea doesn't shimmer.
render_mode blend_mix, cull_disabled, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.01, 0.07, 0.12, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.03, 0.20, 0.27, 1.0);
uniform vec4 sky_color : source_color = vec4(0.55, 0.72, 0.92, 1.0);
uniform float wave_scale = 0.35;
uniform float wave_strength = 0.3;
uniform float speed = 0.8;
uniform float reflection = 0.35;
uniform float night = 0.0;

varying vec3 world_pos;

float swell(vec2 p, float t) {
	float h = 0.0;
	h += sin(dot(p, vec2(0.83, 0.55)) * 1.0 + t * 1.10) * 0.50;
	h += sin(dot(p, vec2(-0.42, 0.91)) * 1.7 - t * 1.45) * 0.28;
	h += sin(dot(p, vec2(0.97, -0.25)) * 3.1 + t * 2.30) * 0.13;
	h += sin(dot(p, vec2(-0.71, -0.70)) * 5.3 + t * 3.10) * 0.07;
	h += sin(dot(p, vec2(0.25, 0.97)) * 8.9 - t * 4.20) * 0.035;
	return h;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * speed;
	vec2 p = world_pos.xz * wave_scale;
	float e = 0.08;
	float h0 = swell(p, t);
	float hx = swell(p + vec2(e, 0.0), t);
	float hz = swell(p + vec2(0.0, e), t);
	float dist = length(world_pos - (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	float fade = wave_strength / (1.0 + dist * 0.025);
	vec3 n_world = normalize(vec3(-(hx - h0) / e * fade, 1.0, -(hz - h0) / e * fade));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - facing, 5.0);
	vec3 water = mix(shallow_color.rgb, deep_color.rgb, clamp(facing * 1.2, 0.0, 1.0));
	water += (h0 * 0.5 + 0.5) * 0.025;            // crests a touch lighter
	vec3 sky = sky_color.rgb * mix(1.0, 0.18, night);
	ALBEDO = mix(water, sky, fres * reflection) * mix(1.0, 0.55, night);
	ROUGHNESS = 0.14;
	METALLIC = 0.0;
	SPECULAR = 0.4;
}
