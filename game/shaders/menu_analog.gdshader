shader_type canvas_item;

uniform float time = 0.0;
uniform float tear = 0.0;

void fragment() {
	vec2 uv = UV;
	float band = smoothstep(0.42, 0.48, uv.y) * smoothstep(0.64, 0.56, uv.y);
	uv.x += tear * band * 0.05;
	float grain = fract(sin(dot(floor(uv * vec2(180.0, 100.0)) + floor(time * 24.0), vec2(12.9898, 78.233))) * 43758.5453);
	uv.x += (grain - 0.5) * 0.0016;
	float shift = 0.0015 + tear * 0.005;
	float r = texture(TEXTURE, uv + vec2(shift, 0.0)).r;
	float gch = texture(TEXTURE, uv).g;
	float b = texture(TEXTURE, uv - vec2(shift, 0.0)).b;
	vec3 col = vec3(r, gch, b);
	float luma = dot(col, vec3(0.30, 0.59, 0.11));
	col = mix(vec3(luma), col, 0.84);
	float scan = 0.93 + 0.07 * sin(uv.y * 640.0);
	col *= scan;
	col = mix(col, vec3(grain), 0.04 + tear * 0.14);
	if (tear > 0.15) {
		float row = step(0.45, fract(uv.y * 36.0 + time * 6.0));
		col = mix(col, col.brg, row * tear * 0.28);
	}
	vec2 q = (uv - 0.5) * vec2(1.08, 0.96);
	float vig = smoothstep(0.92, 0.38, length(q));
	col *= mix(0.58, 1.0, vig);
	COLOR = vec4(col, 1.0);
}
