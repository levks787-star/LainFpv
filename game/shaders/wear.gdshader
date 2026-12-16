shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform float metallic = 0.0;
instance uniform vec4 wear = vec4(0.4, 0.0, 0.0, 0.0);
instance uniform vec3 tint = vec3(1.0);
instance uniform float uv_scale = 0.45;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec2 project(vec3 p, vec3 n, float scale, out vec3 tangent, out vec3 bitangent) {
	vec3 an = abs(n);
	if (an.y >= an.x && an.y >= an.z) {
		tangent = vec3(sign(n.y), 0.0, 0.0);
		bitangent = vec3(0.0, 0.0, 1.0);
		return p.xz * scale;
	}
	if (an.x >= an.z) {
		tangent = vec3(0.0, 0.0, sign(n.x));
		bitangent = vec3(0.0, 1.0, 0.0);
		return p.zy * scale;
	}
	tangent = vec3(sign(n.z), 0.0, 0.0);
	bitangent = vec3(0.0, 1.0, 0.0);
	return p.xy * scale;
}

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 n = normalize(wnorm);
	vec3 tangent;
	vec3 bitangent;
	vec2 uv = project(wpos, n, uv_scale, tangent, bitangent);
	vec3 albedo = texture(albedo_tex, uv).rgb;
	float rough = texture(rough_tex, uv).r;
	vec3 ntex = texture(normal_tex, uv).rgb;
	vec3 geom = normalize(tangent * ntex.x + bitangent * ntex.y + n * ntex.z);
	vec3 detail = texture(detail_tex, uv * 2.4).rgb;
	vec2 gv = wpos.xz * 0.72 + vec2(wpos.y * 0.17, wpos.y * 0.05);
	vec2 cell_id = floor(gv);
	vec2 cell_f = fract(gv);
	cell_f = cell_f * cell_f * (3.0 - 2.0 * cell_f);
	float cell = mix(
		mix(hash12(cell_id), hash12(cell_id + vec2(1.0, 0.0)), cell_f.x),
		mix(hash12(cell_id + vec2(0.0, 1.0)), hash12(cell_id + vec2(1.0, 1.0)), cell_f.x),
		cell_f.y);
	albedo *= mix(0.9, 1.05, cell);
	albedo *= tint;
	albedo = mix(albedo, albedo * vec3(0.62, 0.58, 0.5), wear.x * detail.r);
	float moss = smoothstep(0.42, 0.8, detail.r) * smoothstep(0.35, 0.95, n.y);
	albedo = mix(albedo, vec3(0.24, 0.34, 0.16), wear.y * moss);
	float streak = smoothstep(0.55, 0.92, texture(detail_tex, vec2(wpos.x * 1.6, wpos.y * 0.28)).b);
	albedo = mix(albedo, vec3(0.38, 0.18, 0.08), wear.z * streak);
	float pud = smoothstep(0.58, 0.86, texture(detail_tex, uv * 0.45).g) * smoothstep(0.55, 1.0, n.y);
	albedo = mix(albedo, albedo * vec3(0.55, 0.58, 0.6), wear.w * pud);
	rough = mix(rough, 0.06, wear.w * pud);
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	METALLIC = metallic * (1.0 - wear.w * pud);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(geom), 0.0)).xyz);
}
