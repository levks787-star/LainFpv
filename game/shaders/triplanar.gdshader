shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform float uv_scale = 0.42;
uniform vec3 tint = vec3(1.0);
uniform vec3 dye = vec3(1.0);
uniform float dye_mix = 0.0;
uniform float rough = 0.88;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 axis = abs(world_normal);
	axis = max(axis, vec3(0.0001));
	axis /= axis.x + axis.y + axis.z;
	vec3 color = texture(albedo, world_pos.yz * uv_scale).rgb * axis.x;
	color += texture(albedo, world_pos.xz * uv_scale).rgb * axis.y;
	color += texture(albedo, world_pos.xy * uv_scale).rgb * axis.z;
	vec3 shade = COLOR.rgb;
	if (dot(shade, shade) < 0.04) {
		shade = vec3(1.0);
	}
	color = mix(color, dye, dye_mix);
	ALBEDO = color * tint * shade;
	ROUGHNESS = rough;
	SPECULAR = 0.18;
}
