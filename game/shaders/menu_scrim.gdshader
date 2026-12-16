shader_type canvas_item;

void fragment() {
	float panel = 1.0 - smoothstep(0.30, 0.46, UV.x);
	float fade = smoothstep(0.0, 0.06, UV.y) * (1.0 - smoothstep(0.92, 1.0, UV.y));
	COLOR = vec4(0.012, 0.02, 0.014, panel * 0.78 * fade);
}
