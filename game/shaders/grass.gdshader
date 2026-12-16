shader_type spatial;
render_mode cull_disabled, diffuse_burley, shadows_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 dry : source_color = vec3(0.55, 0.46, 0.18);

varying vec3 tint;

void vertex() {
	tint = COLOR.rgb;
	if (dot(tint, tint) < 0.02) {
		tint = vec3(1.0);
	}
	float tip = UV.y;
	VERTEX.x += sin(TIME * 1.5 + VERTEX.z * 0.8) * 0.05 * tip;
	VERTEX.z += cos(TIME * 1.2 + VERTEX.x * 0.7) * 0.04 * tip;
}

void fragment() {
	vec4 sample = texture(tex, UV);
	ALPHA = sample.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	vec3 col = sample.rgb * tint;
	col = mix(col, dry, smoothstep(0.55, 1.0, UV.y) * 0.7);
	ALBEDO = col;
	ROUGHNESS = 0.9;
}
