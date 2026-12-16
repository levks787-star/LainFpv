shader_type spatial;
render_mode cull_disabled, diffuse_burley;

global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float wind_time;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float columns = 5.0;

varying float v_kind;
varying float v_dry;
varying float v_tip;

void vertex() {
	vec4 world = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float tip = clamp(1.0 - UV.y, 0.0, 1.0);
	v_tip = tip;
	float height = max(world.y - MODEL_MATRIX[3].y, 0.0);
	float along = dot(world.xz, wind_dir);
	float across = dot(world.xz, vec2(-wind_dir.y, wind_dir.x));
	v_kind = INSTANCE_CUSTOM.x;
	v_dry = INSTANCE_CUSTOM.w;
	float wave = sin(along * 0.23 - wind_time * 1.55 + INSTANCE_CUSTOM.z * 6.2831853);
	float gust = sin(across * 0.07 - wind_time * 0.52);
	float bend = wind_strength * height * tip * tip;
	bend *= (0.45 + 0.55 * INSTANCE_CUSTOM.y);
	bend *= (0.62 + 0.38 * wave) * (0.78 + 0.22 * gust);
	world.x += wind_dir.x * bend;
	world.z += wind_dir.y * bend;
	VERTEX = (inverse(MODEL_MATRIX) * world).xyz;
}

void fragment() {
	float col = clamp(floor(v_kind + 0.5), 0.0, columns - 1.0);
	vec2 uv = vec2((UV.x + col) / columns, UV.y);
	vec4 sample = texture(atlas, uv);
	ALPHA = sample.a;
	ALPHA_SCISSOR_THRESHOLD = 0.28;
	vec3 tint = COLOR.rgb;
	if (dot(tint, tint) < 0.02) {
		tint = vec3(1.0);
	}
	vec3 dry = vec3(0.62, 0.52, 0.22);
	vec3 colr = mix(sample.rgb, dry, v_dry * v_tip * 0.65);
	ALBEDO = colr * tint;
	ROUGHNESS = 0.92;
}
