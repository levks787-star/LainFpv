shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform float dust = 0.45;
uniform float broken = 0.0;

void fragment() {
	float speckle = fract(sin(dot(UV * vec2(90.0, 70.0), vec2(12.9, 78.2))) * 43758.0);
	float finger = smoothstep(0.55, 0.95, sin(UV.x * 46.0) * sin(UV.y * 31.0));
	float hole = step(0.86, speckle) * broken;
	if (hole > 0.5) {
		discard;
	}
	ALBEDO = mix(vec3(0.62, 0.7, 0.72), vec3(0.42, 0.4, 0.36), dust * (0.35 + finger));
	ROUGHNESS = mix(0.05, 0.8, dust * (0.45 + 0.55 * finger));
	SPECULAR = 0.45;
	ALPHA = mix(0.16, 0.5, dust) ;
}
