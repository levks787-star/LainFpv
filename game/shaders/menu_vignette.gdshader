shader_type canvas_item;

void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	float vig = smoothstep(0.72, 1.25, length(p * vec2(0.92, 1.05)));
	COLOR = vec4(0.0, 0.0, 0.0, vig * 0.45);
}
