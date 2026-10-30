// The title screen's backdrop: a dusk sky over Outhold — stars overhead, Cinder hanging lit on one side,
// three ridges of dunes going darker toward you, and the last light glowing in the dust at the horizon.
shader_type canvas_item;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float ridge(float x, float seed, float height, float rough) {
	return height + (noise(vec2(x * 3.0 + seed, seed)) - 0.5) * rough + (noise(vec2(x * 11.0 + seed * 2.0, seed)) - 0.5) * rough * 0.25;
}

void fragment() {
	vec2 uv = UV;
	float aspect = 1.0 / SCREEN_PIXEL_SIZE.x * SCREEN_PIXEL_SIZE.y;
	float y = 1.0 - uv.y;
	// Sky: deep blue-black overhead, warming to dusty amber at the horizon.
	vec3 col = mix(vec3(0.62, 0.36, 0.2), vec3(0.03, 0.03, 0.07), smoothstep(0.25, 0.85, y));
	col += vec3(0.5, 0.25, 0.1) * exp(-pow((y - 0.3) * 6.0, 2.0)) * 0.6;
	// Stars, fading out toward the glow.
	vec2 cell = floor(FRAGCOORD.xy / 2.5);
	float h = hash(cell);
	float star = smoothstep(0.9988, 1.0, h) * (0.6 + 0.4 * sin(TIME * (1.0 + h * 4.0) + h * 30.0));
	col += vec3(1.0, 0.95, 0.9) * star * smoothstep(0.55, 0.85, y) * 2.0;
	// Cinder: a disc lit from the lower right.
	vec2 c = vec2(0.78, 0.26);
	vec2 d = (uv - c) * vec2(1.0 / aspect, 1.0) * vec2(aspect, 1.0);
	d.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float r = length(d) / 0.075;
	if (r < 1.0) {
		vec3 n = vec3(d / 0.075, sqrt(1.0 - r * r));
		float lit = clamp(dot(n, normalize(vec3(0.7, 0.5, 0.4))) * 1.4 + 0.05, 0.0, 1.0);
		float bands = 0.85 + 0.15 * noise(vec2(n.x * 6.0, n.y * 18.0));
		col = mix(col, vec3(0.95, 0.5, 0.28) * lit * bands, smoothstep(1.0, 0.96, r));
	}
	col += vec3(0.9, 0.45, 0.25) * exp(-r * 2.2) * 0.08;
	// Three ridges of dunes, each nearer one darker; the dust between them glows.
	float x = uv.x * aspect * 0.4 + TIME * 0.004;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float top = ridge(x * (1.0 + fi * 0.6), 13.0 + fi * 7.0, 0.3 - fi * 0.08, 0.12 + fi * 0.05);
		vec3 shade = mix(vec3(0.3, 0.18, 0.12), vec3(0.04, 0.03, 0.04), fi / 2.0);
		float edge = smoothstep(top + 0.003, top - 0.003, y);
		col = mix(col, shade + vec3(0.25, 0.12, 0.05) * exp(-(top - y) * 18.0) * (1.0 - fi / 3.0), edge);
	}
	COLOR = vec4(col, 1.0);
}
