// Colour is air (sim/breath.gd): where the air is and how a colour drains to grey away from it. Shared by
// the screen-wide grey (breath.gdshader) and the see-through things that read the screen copied before it
// and paint over it, the water and the air shimmer (v14 W5): BreathFx sets these on all of them alike.
uniform vec4 spots[24];
uniform int spot_count = 0;
uniform vec3 suit = vec3(0.0);
uniform float suit_radius = 4.0;
uniform float world = 0.0;
uniform float dead_colour = 0.12;

float air_falloff(float d, float r) {
	return 1.0 - smoothstep(r * 0.65, r, d);
}

// How alive the colour is at world point `at` (0 grey … 1 full); `line` is the air's edge mark there.
float air_alive(vec3 at, bool sky, out float line) {
	float alive = world;
	line = 0.0;
	if (!sky) {
		alive = max(alive, air_falloff(distance(at, suit), suit_radius));
		for (int i = 0; i < spot_count; i++) {
			float d = distance(at.xz, spots[i].xy);
			alive = max(alive, air_falloff(d, spots[i].z));
			// Wider for a wide spot (the finale's flood, v13 X3), so its front reads from far off.
			line = max(line, 1.0 - smoothstep(0.0, max(0.12, spots[i].z * 0.008), abs(d - spots[i].z)));
		}
	}
	return alive;
}

// `col` drained to the dead world's grey as far as `alive` says; accents (strongly saturated and bright)
// keep their colour.
vec3 air_grey(vec3 col, float alive) {
	float hi = max(col.r, max(col.g, col.b));
	float sat = (hi - min(col.r, min(col.g, col.b))) / max(hi, 0.0001);
	float accent = smoothstep(0.55, 0.8, sat) * smoothstep(0.3, 0.55, hi);
	float keep = max(mix(dead_colour, 1.0, alive), accent);
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	// The dead world: grey, a touch cool and flat.
	return mix(vec3(luma) * vec3(0.95, 0.98, 1.03), col, keep);
}
