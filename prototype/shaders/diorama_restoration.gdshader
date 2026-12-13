shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

global uniform float restoration_radius;
global uniform vec3 restoration_origin;
global uniform vec3 ember_light_pos;
global uniform float ember_light_radius;
global uniform float restoration_wave_active;

uniform vec4 albedo_color : source_color = vec4(0.85, 0.80, 0.72, 1.0);
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength : hint_range(0.0, 4.0) = 0.0;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.86;
uniform float always_restored : hint_range(0.0, 1.0) = 0.0;

uniform sampler2D detail_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float use_detail_tex = 0.0;
uniform float tex_scale = 0.24;
uniform float tex_strength = 0.78;

varying vec3 world_pos;
varying vec3 world_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec3 sample_triplanar(vec3 p, vec3 n) {
	vec3 blend = abs(n);
	blend = blend / max(blend.x + blend.y + blend.z, 0.001);
	vec3 cx = texture(detail_tex, p.zy * tex_scale).rgb;
	vec3 cy = texture(detail_tex, p.xz * tex_scale).rgb;
	vec3 cz = texture(detail_tex, p.xy * tex_scale).rgb;
	return cx * blend.x + cy * blend.y + cz * blend.z;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float grain = noise2d(world_pos.xz * 2.4) * 0.06 - 0.03;
	float wave_wobble = noise2d(world_pos.xz * 0.45) * 2.2 - 1.1;
	float dist = length(world_pos - restoration_origin) + wave_wobble;

	float restored_mask = smoothstep(restoration_radius + 1.6, restoration_radius - 1.4, dist);
	restored_mask = max(restored_mask, always_restored);

	float ember_dist = length(world_pos - ember_light_pos);
	float ember_mask = smoothstep(ember_light_radius + 0.9, max(0.2, ember_light_radius * 0.25), ember_dist);

	// Hand-painted watercolor surface texture blended smoothly with tint
	vec3 base_col = albedo_color.rgb;
	if (use_detail_tex > 0.5) {
		vec3 tex_sample = sample_triplanar(world_pos, world_nrm);
		vec3 multiplied = tex_sample * albedo_color.rgb * 1.45;
		base_col = mix(albedo_color.rgb, clamp(multiplied, vec3(0.0), vec3(1.0)), tex_strength);
	}

	// Readable warm sepia sketchbook wash for unrestored surfaces (preserves painted texture detail!)
	float lum = dot(base_col, vec3(0.299, 0.587, 0.114));
	float cliff_shade = mix(0.76, 1.0, clamp(abs(world_nrm.y), 0.0, 1.0));
	vec3 sketch_tone = mix(vec3(0.32, 0.27, 0.22), vec3(0.72, 0.67, 0.58), lum) * cliff_shade;
	vec3 parchment = clamp(sketch_tone + vec3(grain * 0.45), vec3(0.08), vec3(0.86));

	vec3 rich_color = clamp(base_col + vec3(grain * 0.30), vec3(0.0), vec3(1.0));
	vec3 lantern_reveal = mix(parchment, rich_color * vec3(1.04, 0.98, 0.88), ember_mask * 0.78);

	float edge_band = smoothstep(1.8, 0.0, abs(dist - restoration_radius)) * (1.0 - always_restored);
	vec3 gold_ink = vec3(0.95, 0.76, 0.38);

	ALBEDO = mix(lantern_reveal, rich_color, restored_mask);
	ROUGHNESS = roughness_val;
	EMISSION = emission_color.rgb * emission_strength * restored_mask
		+ vec3(0.10, 0.07, 0.03) * ember_mask * (1.0 - restored_mask) * step(2.2, ember_light_radius)
		+ gold_ink * edge_band * restoration_wave_active * 0.55;
}
