shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform float uv_scale = 0.42;
uniform vec3 tint = vec3(1.0);
uniform vec3 dye = vec3(1.0);
uniform float dye_mix = 0.0;
uniform float sway = 0.0;
uniform float rough = 0.88;

global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float wind_time;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	vec3 bent = VERTEX;
	if (sway > 0.001) {
		vec4 world = MODEL_MATRIX * vec4(VERTEX, 1.0);
		float h = clamp(VERTEX.y * 0.22, 0.0, 1.0);
		float along = dot(world.xz, wind_dir);
		float wave = sin(along * 0.15 - wind_time * 1.1);
		float gust = sin(along * 0.045 - wind_time * 0.4);
		float bend = sway * wind_strength * h * (0.6 + 0.4 * wave) * (0.75 + 0.25 * gust);
		world.x += wind_dir.x * bend;
		world.z += wind_dir.y * bend;
		bent = (inverse(MODEL_MATRIX) * world).xyz;
	}
	VERTEX = bent;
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
