shader_type spatial;
render_mode cull_back, blend_mix, depth_draw_opaque;

global uniform float restoration_radius;
global uniform vec3 restoration_origin;

uniform vec4 shallow_color : source_color = vec4(0.26, 0.66, 0.73, 0.93);
uniform vec4 deep_color : source_color = vec4(0.12, 0.35, 0.52, 0.97);
uniform vec4 pale_color : source_color = vec4(0.32, 0.45, 0.53, 0.94);

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	v += noise2d(p) * 0.6;
	v += noise2d(p * 2.15 + vec2(3.7, 1.2)) * 0.4;
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(world_pos.x * 0.55 + TIME * 1.45) * 0.048 + cos(world_pos.z * 0.48 + TIME * 1.15) * 0.036;
}

void fragment() {
	vec2 uv1 = world_pos.xz * 0.34 + vec2(TIME * 0.045, TIME * 0.025);
	vec2 uv2 = world_pos.xz * 0.52 - vec2(TIME * 0.032, TIME * 0.040);
	float n1 = fbm(uv1 * 2.2);
	float n2 = fbm(uv2 * 2.4);
	float ripple = n1 * 0.5 + n2 * 0.5;

	// Approximate shoreline proximity to village / tide pools / lighthouse crag for organic foam rings
	float d_village = length(max(abs(world_pos.xz - vec2(-4.0, 5.5)) - vec2(11.0, 7.0), vec2(0.0)));
	float d_pools = length(max(abs(world_pos.xz - vec2(10.5, -0.85)) - vec2(5.6, 7.6), vec2(0.0)));
	float d_crag = max(0.0, length(world_pos.xz - vec2(0.0, -28.0)) - 6.6);
	float shore_dist = min(d_village, min(d_pools, d_crag));

	float depth_mix = smoothstep(0.5, 16.0, shore_dist);
	vec3 water_col = mix(shallow_color.rgb, deep_color.rgb, depth_mix);

	// Subsurface painterly caustics near shallow water
	float caustic = smoothstep(0.62, 0.78, n1) * (1.0 - depth_mix * 0.8);
	water_col += vec3(0.14, 0.22, 0.20) * caustic;

	// Animated shoreline foam collar + gentle open-sea wave crests
	float shore_wave = sin(shore_dist * 4.5 - TIME * 2.4 + n1 * 3.0) * 0.5 + 0.5;
	float shore_foam = smoothstep(2.2, 0.1, shore_dist) * smoothstep(0.45, 0.82, shore_wave);
	float crest_foam = smoothstep(0.71, 0.83, ripple) * 0.35;
	float total_foam = clamp(shore_foam * 0.72 + crest_foam, 0.0, 1.0);
	water_col = mix(water_col, vec3(0.94, 0.97, 0.98), total_foam);

	float dist = length(world_pos - restoration_origin);
	float restored = smoothstep(restoration_radius + 1.0, restoration_radius - 1.5, dist);

	vec3 sketch_wave = pale_color.rgb + vec3(total_foam * 0.18) - vec3(smoothstep(0.16, 0.22, abs(ripple - 0.5)) * 0.06);
	vec3 final_col = mix(sketch_wave, water_col, restored);
	float sparkle = smoothstep(0.85, 0.94, noise2d(world_pos.xz * 2.1 + vec2(TIME * 0.22, -TIME * 0.16)));

	ALBEDO = final_col;
	ROUGHNESS = 0.26;
	SPECULAR = 0.55;
	ALPHA = 0.95;
	EMISSION = vec3(1.0, 0.93, 0.72) * sparkle * restored * 0.42;
}
