shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;

void fragment() {
	vec2 uv = SCREEN_UV;
	float shift = 0.0012;
	vec3 col = vec3(
		texture(screen_tex, uv + vec2(shift, 0.0)).r,
		texture(screen_tex, uv).g,
		texture(screen_tex, uv - vec2(shift, 0.0)).b
	);
	float scan = 0.9 + 0.1 * sin(uv.y * 620.0);
	col *= scan * 0.62;
	float grain = fract(sin(dot(floor(uv * vec2(170.0, 90.0)), vec2(12.9898, 78.233))) * 43758.5453);
	col = mix(col, vec3(grain), 0.045);
	vec2 q = (uv - 0.5) * vec2(1.05, 0.95);
	float vig = smoothstep(0.95, 0.4, length(q));
	col *= mix(0.7, 1.0, vig);
	COLOR = vec4(col, 1.0);
}
