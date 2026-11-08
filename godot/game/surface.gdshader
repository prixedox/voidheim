// Surfaces of living things and loose rock, drawn from noise in the object's own space so the pattern
// moves with it: rock (cracked, lumpy), chitin (glossy plates with dark seams and speckle), fabric (a
// suit's weave, seams and scuffs), hide (streaky, matte) and plate (chitin whose plates are modelled).
// A bump from the same pattern, taken in screen space, gives it relief without extra textures.
shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.5);
// 0 rock, 1 chitin, 2 fabric, 3 hide, 4 plate.
uniform int pattern = 0;
uniform float scale = 1.0;
uniform float rough = 0.7;
uniform float metal = 0.0;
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

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.3 + noise(p * 4.3 + 7.1) * 0.15;
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 p = local * scale;
	vec3 col = base_color;
	float h = 0.0;
	float r = rough;
	if (pattern == 0) {
		// Rock: lumps, and thin dark cracks where the noise folds.
		float n = fbm(p * 3.0);
		float crack = 1.0 - smoothstep(0.0, 0.05, abs(noise(p * 6.0) - 0.5));
		col *= 0.72 + 0.5 * n;
		col *= 1.0 - crack * 0.55;
		h = n - crack * 0.4;
	} else if (pattern == 1) {
		// Chitin: plates banded along the body, dark seams between them, a fine speckle; glossy.
		float band = fract(p.z * 4.0 + noise(p * 2.0) * 0.6);
		float seam = smoothstep(0.88, 1.0, band) + smoothstep(0.06, 0.0, band);
		float speck = smoothstep(0.75, 0.85, noise(p * 22.0));
		col *= 0.85 + 0.3 * noise(p * 3.0);
		col = mix(col, col * 0.35, seam);
		col = mix(col, col * 1.35 + 0.04, speck * 0.5);
		h = -seam * 0.8 + noise(p * 8.0) * 0.3;
		r = rough * (0.7 + 0.6 * seam);
	} else if (pattern == 2) {
		// Fabric: a fine weave, a few stitched seams, and scuffs of dust.
		float weave = sin(p.x * 140.0) * sin(p.y * 140.0) * 0.5 + 0.5;
		float seam = 1.0 - smoothstep(0.0, 0.012, abs(fract(p.y * 3.0 + noise(p * 1.5) * 0.15) - 0.5));
		float scuff = smoothstep(0.55, 0.8, fbm(p * 5.0));
		col *= 0.92 + 0.12 * weave;
		col = mix(col, col * 0.6, seam * 0.7);
		col = mix(col, vec3(0.42, 0.36, 0.3), scuff * 0.35);
		h = weave * 0.15 - seam * 0.5;
		r = rough + scuff * 0.2;
	} else if (pattern == 3) {
		// Hide: long streaks along the body, darker down the spine.
		float streak = noise(vec3(p.x * 18.0, p.y * 3.0, p.z * 3.0));
		col *= 0.75 + 0.45 * streak;
		col *= 0.85 + 0.25 * fbm(p * 2.0);
		h = streak * 0.5;
	} else {
		// Plate: the plates and their seams are in the model, so only a mottle and a fine speckle are painted.
		float speck = smoothstep(0.75, 0.85, noise(p * 22.0));
		col *= 0.88 + 0.24 * noise(p * 3.0);
		col = mix(col, col * 1.3 + 0.03, speck * 0.15);
		h = noise(p * 8.0) * 0.3 + speck * 0.2;
	}
	// Wear baked into a model's vertex colours (white where it has none): red is the light reaching a
	// point, so grime darkens its crevices; where green drops, dust scuffs its edges pale and dull.
	float scuff = 1.0 - COLOR.g;
	col *= COLOR.r;
	col = mix(col, vec3(0.36, 0.32, 0.28), scuff * 0.6);
	r = mix(r, 0.9, scuff);
	ALBEDO = col;
	ROUGHNESS = clamp(r, 0.04, 1.0);
	METALLIC = metal;
	EMISSION = glow_color * glow;
	RIM = rim;
	RIM_TINT = 0.4;
	// Bump from the pattern's height, by its change across the screen.
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhdx = dFdx(h);
	float dhdy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhdx * r1 + dhdy * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * bump * 0.02 * scale);
}
