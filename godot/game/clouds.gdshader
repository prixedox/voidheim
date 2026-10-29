// Clouds from layered value noise in world space, drifting; the sheet drops with distance so far clouds
// sit low on the horizon, and fades out at its rim.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float cover = 0.0;
uniform float daylight = 1.0;
uniform vec3 tint : source_color = vec3(0.8);

varying vec2 world_xz;
varying float dist;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.7, 289.3))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	dist = length(VERTEX.xz);
	// The dome: a parabola dropping 1 m per 10 km² of distance.
	VERTEX.y -= dist * dist / 10400.0;
	world_xz = w.xz;
}

void fragment() {
	vec2 p = (world_xz + vec2(TIME * 6.0, TIME * 2.0)) / 420.0;
	float n = noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.28 + noise(p * 4.3 - 1.9) * 0.17;
	float d = smoothstep(1.0 - cover, 1.0 - cover + 0.22, n);
	float rim = 1.0 - smoothstep(2200.0, 4300.0, dist);
	vec3 lit = mix(vec3(1.0), tint, 0.25) * (0.15 + 0.85 * daylight);
	ALBEDO = mix(lit, lit * 0.62, smoothstep(0.3, 1.0, d));
	ALPHA = d * 0.92 * rim;
}
