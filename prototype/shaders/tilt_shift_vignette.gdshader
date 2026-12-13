shader_type canvas_item;

uniform float vignette_strength : hint_range(0.0, 1.0) = 0.28;
uniform vec4 vignette_color : source_color = vec4(0.24, 0.17, 0.10, 1.0);

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered * vec2(1.0, 1.15));
	float vig = smoothstep(0.42, 0.82, dist) * vignette_strength;
	COLOR = vec4(vignette_color.rgb, vig);
}
