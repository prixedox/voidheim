// Plants: vertex colours, each plant a little different in shade, light through the leaves, and wind that
// sways them more the higher a vertex sits above its root (gently for tall trees).
shader_type spatial;
render_mode cull_disabled;

varying float tint;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	tint = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float h = max(VERTEX.y, 0.0);
	float gust = sin(TIME * 1.6 + root.x * 0.21 + root.z * 0.17) + 0.4 * sin(TIME * 3.1 + root.x * 0.7);
	VERTEX.xz += vec2(0.8, 0.5) * gust * 0.04 * h * h / (1.0 + h * 0.6);
}

void fragment() {
	// Some plants drier and yellower, some deeper green.
	vec3 col = COLOR.rgb * (0.82 + 0.36 * tint);
	col = mix(col, col * vec3(1.25, 1.1, 0.7), smoothstep(0.7, 1.0, tint) * 0.6);
	ALBEDO = col;
	// Low poly: each leaf face lit flat.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(n, VIEW) < 0.0 ? -n : n;
	ROUGHNESS = 0.85;
	BACKLIGHT = col * 0.45;
}
