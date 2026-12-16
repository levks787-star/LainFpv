shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.07, 0.16, 0.17);
uniform vec3 shallow : source_color = vec3(0.28, 0.4, 0.36);

void fragment() {
	vec2 uv = UV * 6.0;
	float n = sin(uv.x * 5.0 + TIME * 0.35) * sin(uv.y * 4.0 - TIME * 0.28);
	float n2 = sin((uv.x + uv.y) * 9.0 + TIME * 0.5);
	ALBEDO = mix(deep, shallow, 0.45 + 0.35 * n + 0.1 * n2);
	ROUGHNESS = clamp(0.06 + 0.12 * (1.0 - n), 0.04, 0.4);
	METALLIC = 0.0;
	SPECULAR = 0.5;
	ALPHA = 0.86;
}
