shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Ultra only. Two full PBR variants, height-blended, with a capped
// parallax march (deep parallax). Low/Medium/High stay on wear.gdshader.
uniform sampler2D albedo_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D albedo_b : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_b : filter_linear_mipmap, repeat_enable;
uniform sampler2D height_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D height_b : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform float metallic = 0.0;
instance uniform vec4 wear = vec4(0.4, 0.0, 0.0, 0.0);
instance uniform vec3 tint = vec3(1.0);
instance uniform float uv_scale = 0.45;
instance uniform float relief = 0.05;
instance uniform float displace = 0.0;

varying vec3 wpos;
varying vec3 wnorm;

float data01(float c) {
	float s = c <= 0.0031308 ? c * 12.92 : 1.055 * pow(max(c, 0.0), 0.4166667) - 0.055;
	return clamp(s, 0.0, 1.0);
}

void vertex() {
	if (displace > 0.5) {
		vec3 base = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float h = data01(texture(height_a, base.xz * uv_scale * 0.12).r);
		VERTEX.y += (h - 0.5) * 0.055;
	}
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

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec2 rot2(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

float height_at(vec2 uva, vec2 uvb) {
	return max(data01(textureLod(height_a, uva, 2.0).r), data01(textureLod(height_b, uvb, 2.0).r));
}

void fragment() {
	vec3 n = normalize(wnorm);
	vec3 tangent;
	vec3 bitangent;
	vec2 uv0 = project(wpos, n, uv_scale, tangent, bitangent);
	float spin = vnoise(wpos.xz * 0.013) * 0.6;
	vec2 uva = rot2(uv0, spin);
	vec2 uvb = rot2(uv0, spin + 0.9) * 1.37 + vec2(0.17, 0.41);

	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - wpos);
	float facing = clamp(dot(to_cam, n), 0.0, 1.0);
	float vz = max(facing, 0.14);
	vec2 step_uv = vec2(dot(to_cam, tangent), dot(to_cam, bitangent)) / vz;
	step_uv *= relief * 0.22 * smoothstep(0.2, 0.48, facing);
	vec2 duva = step_uv / 8.0;
	vec2 duvb = rot2(step_uv, 0.9) * 1.37 / 8.0;
	float depth = 0.0;
	for (int i = 0; i < 8; i++) {
		float h = height_at(uva, uvb);
		float go = step(depth, h);
		uva -= duva * go;
		uvb -= duvb * go;
		depth += 0.125 * go;
	}

	float ha = data01(texture(height_a, uva).r);
	float hb = data01(texture(height_b, uvb).r);
	float patch = vnoise(wpos.xz * 0.037 + vec2(4.2, wpos.y));
	float fine = vnoise(wpos.xz * 0.12 + 11.0);
	float w = smoothstep(0.64, 0.9, patch + (hb - ha) * 0.2 + (fine - 0.5) * 0.1);
	vec3 albedo = mix(texture(albedo_a, uva).rgb, texture(albedo_b, uvb).rgb, w);
	float rough = mix(data01(texture(rough_a, uva).r), data01(texture(rough_b, uvb).r), w);
	vec3 na = texture(normal_a, uva).rgb;
	vec3 nb = texture(normal_b, uvb).rgb;
	vec3 ntex = mix(na, nb, w);
	vec3 micro = texture(normal_a, uva * 4.2).rgb;
	ntex = normalize(mix(ntex, micro, 0.32));
	vec3 geom = normalize(tangent * ntex.x + bitangent * ntex.y + n * ntex.z);

	float macro = vnoise(wpos.xz * 0.023 + vec2(wpos.y, 2.0));
	float mid = vnoise(wpos.xz * 0.11 + 8.4);
	albedo *= mix(0.9, 1.06, macro) * mix(0.96, 1.04, mid);
	albedo = mix(albedo, albedo.bgr, (macro - 0.5) * 0.05);
	albedo *= tint;

	float cavity = smoothstep(0.58, 0.16, mix(ha, hb, w));
	albedo = mix(albedo, albedo * vec3(0.46, 0.42, 0.36), cavity * 0.38);
	vec3 detail = texture(detail_tex, uva * 2.2).rgb;
	float grime = wear.x * (detail.r * 0.6 + cavity * 0.4) * mix(0.65, 1.0, vnoise(wpos.xz * 0.33 + 3.1));
	albedo = mix(albedo, albedo * vec3(0.55, 0.5, 0.42), grime);
	float moss_n = vnoise(wpos.xz * 0.21 + 11.0);
	float moss = wear.y * moss_n * smoothstep(0.45, 0.92, n.y) * smoothstep(0.35, 0.8, cavity + detail.r);
	albedo = mix(albedo, vec3(0.22, 0.32, 0.14), moss);
	float rust = wear.z * vnoise(vec2(wpos.x * 0.37, wpos.y * 0.16)) * (1.0 - smoothstep(0.2, 0.85, n.y));
	albedo = mix(albedo, vec3(0.4, 0.18, 0.07), rust * 0.85);
	float curve = clamp(fwidth(n.x) + fwidth(n.y) + fwidth(n.z), 0.0, 1.0);
	float chip = smoothstep(0.012, 0.1, curve);
	albedo = mix(albedo, albedo * vec3(0.7, 0.68, 0.64), chip);
	rough = mix(rough, min(rough + 0.28, 1.0), chip);
	float pud = smoothstep(0.55, 0.86, texture(detail_tex, uva * 0.42).g) * smoothstep(0.5, 1.0, n.y);
	pud *= wear.w;
	albedo = mix(albedo, albedo * vec3(0.5, 0.54, 0.58), pud);
	rough = mix(rough, 0.035, pud);

	ALBEDO = albedo;
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	METALLIC = metallic * (1.0 - pud) * (1.0 - moss);
	SPECULAR = mix(0.32, 0.88, pud);
	AO = mix(1.0, 0.5, cavity);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(geom), 0.0)).xyz);
}
