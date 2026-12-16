shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float amount = 0.0;

void fragment() {
	float a = clamp(amount, 0.0, 1.0);
	vec2 uv = SCREEN_UV;
	float band = step(0.5, fract(uv.y * 11.0 + a * 5.0));
	vec2 off = vec2((band > 0.5 ? 0.014 : -0.01) * a, 0.0);
	vec3 right = texture(screen_tex, uv + off).rgb;
	vec3 mid = texture(screen_tex, uv).rgb;
	vec3 left = texture(screen_tex, uv - off).rgb;
	vec3 col = vec3(right.r, mid.g, left.b);
	COLOR = vec4(mix(mid, col, a), a * 0.9);
}
