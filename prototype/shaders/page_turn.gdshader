shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 paper_color : source_color = vec4(0.95, 0.90, 0.79, 1.0);
uniform vec4 fold_color : source_color = vec4(0.76, 0.66, 0.52, 1.0);

void fragment() {
	if (progress <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		float diag = (UV.x * 0.78 + UV.y * 0.22);
		float edge = mix(-0.15, 1.15, progress);
		float mask = smoothstep(edge + 0.04, edge - 0.04, diag);
		float curl = smoothstep(0.07, 0.0, abs(diag - edge));
		vec3 col = mix(paper_color.rgb, fold_color.rgb, curl * 0.75);
		float alpha = clamp(mask + curl * 0.45, 0.0, 1.0);
		COLOR = vec4(col, alpha);
	}
}
