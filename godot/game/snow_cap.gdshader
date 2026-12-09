// Snow lying on the tops of what you build on a frost world (v14 X4): laid over a piece's own look
// (material_overlay, Snowfall), white on the faces that look up. v14 Z4: in drifts with the surface showing
// between them, `share` of it hidden (VoidWeather.snow_share), so a pale roof reads as snowed on.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;

uniform float share = 0.0;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Smooth value noise, 0 … 1.
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	// Up to about 50 degrees from flat: it lies on bevels and ridges, not on walls. By the face as drawn,
	// turned toward the eye (v14 Z4): a roof's trim and ribs are wound inside out in the model, so the face
	// you see of them is its bottom, its normal pointing down, and the snow skipped them. A face seen from
	// above takes snow, one seen from below (a ceiling) never does.
	vec3 face = normalize(cross(dFdx(at), dFdy(at)));
	face *= sign(dot(face, CAMERA_POSITION_WORLD - at) + 0.0001);
	float up = smoothstep(0.35, 0.7, face.y);
	// Drifts a metre or so across, ragged at the edge; `share` of the top lies under them.
	float n = noise(at.xz * 0.9) * 0.65 + noise(at.xz * 2.7 + 17.0) * 0.35;
	float edge = 1.0 - share;
	float lie = share >= 0.999 ? 1.0 : smoothstep(edge - 0.03, edge + 0.03, n);
	// The drift's rim falls away in a cool blue shade, so its outline reads on a pale panel.
	float rim = share >= 0.999 ? 0.0 : 1.0 - smoothstep(edge + 0.02, edge + 0.12, n);
	ALBEDO = mix(vec3(0.97, 0.98, 1.0), vec3(0.62, 0.7, 0.85), rim * 0.8);
	// A little light of its own, so it stays whiter than pale paint in shade.
	EMISSION = vec3(0.06, 0.07, 0.09);
	ROUGHNESS = 0.85;
	ALPHA = up * lie * 0.97;
}
