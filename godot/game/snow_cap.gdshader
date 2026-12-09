// Snow lying on the tops of what you build on a frost world (v14 X4): laid over a piece's own look
// (material_overlay, Snowfall), white on the faces that look up, in drifts, as thick as `cover` says.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;

uniform float cover = 0.0;

varying vec3 up_normal;
varying vec3 at;

void vertex() {
	up_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	// Up to about 50 degrees from flat: it lies on bevels and ridges, not on walls.
	float up = smoothstep(0.35, 0.7, up_normal.y);
	// Drifts: thicker and thinner in hand-sized patches.
	float drift = 0.7 + 0.3 * hash(floor(at.xz * 3.0));
	ALBEDO = vec3(0.9, 0.94, 1.0);
	ROUGHNESS = 0.85;
	// Even the thin layer between storms reads as white; a blizzard fills it in.
	ALPHA = clamp(up * smoothstep(0.0, 0.6, cover) * drift, 0.0, 0.95);
}
