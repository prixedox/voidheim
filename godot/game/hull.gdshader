// Built things: plated metal from world-space projection (no UVs needed), in the low-poly style: flat
// faces, panel seams on a grid as plain dark lines, each panel one of two tones, a dark band at the foot.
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
	// Low poly (docs/art-direction.md): each face flat, each panel one tone, seams as plain dark lines.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	vec3 an = abs(wnorm);
	vec3 w = an / (an.x + an.y + an.z);
	vec2 a = plates(wpos.yz) * w.x + plates(wpos.xz) * w.y + plates(wpos.xy) * w.z;
	vec3 cell = floor(wpos / panel);
	vec3 col = base_color * (0.9 + 0.14 * step(0.5, hash(cell)));
	col *= 1.0 - 0.35 * step(0.5, a.x);
	// Grime only as one darker band at the foot.
	col *= mix(1.0, 0.82, grime * (1.0 - step(0.35, fract(wpos.y / 2.6) * 2.6)));
	ALBEDO = col;
	METALLIC = metal * 0.5;
	ROUGHNESS = clamp(rough + 0.2, 0.35, 1.0);
	NORMAL = n;
}
