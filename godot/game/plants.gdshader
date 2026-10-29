// Plants: vertex colours, and wind that sways them more the higher a vertex sits above its root.
shader_type spatial;
render_mode cull_disabled;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	float gust = sin(TIME * 1.6 + root.x * 0.21 + root.z * 0.17) + 0.4 * sin(TIME * 3.1 + root.x * 0.7);
	VERTEX.xz += vec2(0.8, 0.5) * gust * 0.04 * h * h;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
}
