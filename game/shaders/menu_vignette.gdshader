shader_type canvas_item;

void fragment() {
	vec2 uv = UV;
	vec2 p = abs(uv - 0.5) * 2.0;
	float vig = smoothstep(0.42, 1.22, length(p * vec2(0.9, 1.08)));
	vec2 c = min(uv, vec2(1.0) - uv);
	float tick_x = step(c.x, 0.058) * step(0.01, c.y) * step(c.y, 0.016);
	float tick_y = step(c.y, 0.058) * step(0.01, c.x) * step(c.x, 0.016);
	float corner = (tick_x + tick_y) * step(c.x, 0.075) * step(c.y, 0.075);
	float rule = 0.0;
	if (uv.x > 0.64 && uv.x < 0.96) {
		rule = step(0.992, fract(uv.y * 14.0)) * smoothstep(0.64, 0.72, uv.x);
	}
	vec3 ink = vec3(0.015, 0.016, 0.02);
	vec3 line = vec3(0.9, 0.84, 0.7);
	COLOR = vec4(ink, vig * 0.8);
	COLOR.rgb = mix(COLOR.rgb, line, clamp(corner + rule, 0.0, 1.0));
	COLOR.a = max(COLOR.a, corner * 0.5 + rule * 0.18);
}
