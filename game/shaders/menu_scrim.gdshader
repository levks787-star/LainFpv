shader_type canvas_item;

void fragment() {
	float shade = smoothstep(0.82, 0.2, UV.x);
	COLOR = vec4(0.03, 0.034, 0.04, shade * 0.84);
}
