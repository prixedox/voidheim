// Built things: plated metal from world-space projection (no UVs needed). Panel seams on a grid with
// rivets at the corners, each panel a slightly different tone, edges worn bright, grime settling low.
shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.75);
uniform float panel = 1.0;
uniform float metal = 0.3;
uniform float rough = 0.5;
uniform float grime = 0.35;

varying vec3 wpos;
varying vec3 wnorm;

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Seam and rivet strength on one projected plane.
vec2 plates(vec2 p) {
	vec2 g = p / panel;
	vec2 f = abs(fract(g) - 0.5);
	float seam = smoothstep(0.47, 0.495, max(f.x, f.y));
	vec2 r = abs(fract(g * 4.0) - 0.5);
	float rivet = (1.0 - smoothstep(0.06, 0.1, length(r))) * step(0.42, max(f.x, f.y));
	return vec2(seam, rivet);
}

void fragment() {
	vec3 n = abs(wnorm);
	vec3 w = n / (n.x + n.y + n.z);
	vec2 a = plates(wpos.yz) * w.x + plates(wpos.xz) * w.y + plates(wpos.xy) * w.z;
	vec3 cell = floor(wpos / panel);
	float tone = 0.9 + 0.18 * hash(cell);
	vec3 col = base_color * tone;
	col *= 1.0 - 0.45 * a.x;
	col = mix(col, col * 1.3 + 0.05, a.y);
	// Grime: darker and warmer toward the ground, streaked down the panels.
	float low = 1.0 - smoothstep(0.0, 1.6, fract(wpos.y / 2.6) * 2.6);
	float streak = hash(vec3(floor(wpos.x * 3.0), 0.0, floor(wpos.z * 3.0)));
	col = mix(col, col * vec3(0.55, 0.5, 0.45), grime * (low * 0.7 + streak * 0.25));
	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = clamp(rough + 0.25 * a.x - 0.2 * a.y, 0.05, 1.0);
}
