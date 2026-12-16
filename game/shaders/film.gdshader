shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_always, unshaded;

uniform float flutter = 0.0;
uniform float wind = 0.3;
uniform vec3 cloth_color : source_color = vec3(0.78, 0.93, 0.86);
uniform vec3 edge_color : source_color = vec3(0.25, 0.48, 0.4);

void vertex() {
	float wave = sin(VERTEX.x * 8.0 + TIME * 2.6) * sin(VERTEX.z * 6.0 + TIME * 1.8);
	VERTEX.y += wave * (0.12 * wind + flutter);
}

void fragment() {
	float stripe = 0.86 + 0.14 * sin(UV.y * 48.0);
	float border = step(0.035, UV.x) * step(UV.x, 0.965) * step(0.035, UV.y) * step(UV.y, 0.965);
	vec3 plastic = cloth_color * stripe;
	ALBEDO = mix(edge_color, plastic, border);
	ALPHA = mix(0.92, 0.7, border);
}
