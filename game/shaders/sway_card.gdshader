shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, diffuse_burley, shadows_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float amp = 0.02;
uniform vec3 tint = vec3(1.0);

void vertex() {
	VERTEX.x += sin(TIME * 1.25 + VERTEX.y * 4.0) * amp;
	VERTEX.z += cos(TIME * 0.9 + VERTEX.x * 3.0) * amp;
}

void fragment() {
	vec4 sample = texture(tex, UV);
	ALBEDO = sample.rgb * tint;
	ALPHA = sample.a;
	ROUGHNESS = 0.8;
}
