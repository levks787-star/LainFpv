shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float skew = 0.0;
uniform float noise_amt = 0.0;
uniform float analog = 0.0;
uniform float time_s = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	uv.x += skew * (uv.y - 0.5);
	uv = clamp(uv, vec2(0.001), vec2(0.999));
	vec3 col = texture(screen_texture, uv).rgb;
	if (analog > 0.5) {
		vec2 shift = vec2(0.0024, 0.0);
		float r = texture(screen_texture, clamp(uv + shift, vec2(0.001), vec2(0.999))).r;
		float b = texture(screen_texture, clamp(uv - shift, vec2(0.001), vec2(0.999))).b;
		col.r = mix(col.r, r, 0.7);
		col.b = mix(col.b, b, 0.7);
		col *= 0.78 + 0.22 * sin(uv.y * 640.0);
		float band = step(0.986, hash(vec2(floor(uv.y * 240.0), floor(time_s * 11.0))));
		col += vec3(band) * 0.18;
		float n = hash(uv * vec2(640.0, 360.0) + vec2(time_s * 19.0, time_s * 7.0));
		col += (n - 0.5) * 0.20;
	} else if (noise_amt > 0.001) {
		float n = hash(uv * vec2(900.0, 500.0) + vec2(time_s * 17.0, time_s * 9.0));
		col += (n - 0.5) * noise_amt;
	}
	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
