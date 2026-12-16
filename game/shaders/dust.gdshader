shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	float motes = 0.65 + 0.35 * sin(UV.y * 22.0 + TIME * 0.35 + UV.x * 8.0);
	ALBEDO = vec3(1.0, 0.9, 0.72);
	ALPHA = 0.05 * across * motes * UV.y;
}
