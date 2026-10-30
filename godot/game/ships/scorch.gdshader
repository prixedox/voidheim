// Damage over a ship block: patches of soot and bare scratched metal that spread as `amount` rises.
shader_type spatial;
render_mode blend_mix, depth_draw_never;

uniform float amount = 0.5;

varying vec3 world;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = noise(world * 1.7) * 0.65 + noise(world * 6.0) * 0.35;
	float soot = smoothstep(1.0 - amount, 1.05 - amount, n);
	// Scratches: thin bright streaks where the soot is thinnest.
	float streak = step(0.93, fract((world.x + world.z) * 9.0 + noise(world * 3.0) * 2.0)) * amount;
	ALBEDO = mix(vec3(0.05, 0.035, 0.03), vec3(0.6, 0.58, 0.55), streak * (1.0 - soot));
	ALPHA = clamp(soot * 0.9 + streak * 0.6, 0.0, 1.0);
	ROUGHNESS = 1.0;
}
