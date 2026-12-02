// Surfaces of living things and loose rock in the low-poly style (docs/art-direction.md): every face shaded
// flat as one facet, coloured from the base colour with a slight tone of its own so neighbouring facets
// read apart. The pattern only sets the broad character: rock and hide matte, chitin and plate glossier,
// chitin banded in two tones along the body. Baked occlusion from a model's vertex colours (red) still
// darkens its crevices; no fine noise, no bump.
shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.5);
// 0 rock, 1 chitin, 2 fabric, 3 hide, 4 plate.
uniform int pattern = 0;
uniform float scale = 1.0;
uniform float rough = 0.7;
uniform float metal = 0.0;
// Kept for callers that set it; the low-poly look has no bump.
uniform float bump = 1.0;
uniform vec3 glow_color : source_color = vec3(0.0);
uniform float glow = 0.0;
uniform float rim = 0.0;

varying vec3 local;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	// The face's own normal, in the object's space for a tone that holds still as the camera moves, and in
	// view space for the light; turned toward the camera, so it holds whichever way the screen's y runs.
	vec3 face = normalize(cross(dFdx(local), dFdy(local)));
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	float tone = hash(floor(face * 5.0 + 0.5) + 0.37);
	vec3 col = base_color * (0.9 + 0.16 * tone);
	float r = rough;
	if (pattern == 1) {
		// Chitin: broad plates along the body in two tones.
		float band = step(0.5, fract(local.z * scale * 2.5));
		col *= mix(0.82, 1.0, band);
		r = rough * 0.8;
	} else if (pattern == 3) {
		// Hide: darker along the spine.
		col *= mix(0.78, 1.0, smoothstep(0.0, 0.25, -face.y + 0.6));
	}
	// Occlusion baked into the vertex colours (white where a model has none), kept gentle.
	col *= mix(1.0, COLOR.r, 0.6);
	ALBEDO = col;
	ROUGHNESS = clamp(r, 0.35, 1.0);
	METALLIC = metal * 0.5;
	EMISSION = glow_color * glow;
	RIM = rim;
	RIM_TINT = 0.4;
	NORMAL = n;
}
