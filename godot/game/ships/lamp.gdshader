// v12: a ship's hazard lamp (connectors, landing gear) and cockpit switch lights: an amber lens that blinks
// on a slow beat, each lamp offset by where it sits so a row of them ripples instead of flashing as one.
shader_type spatial;
render_mode unshaded;

uniform vec3 tint : source_color = vec3(1.0, 0.6, 0.15);
uniform float rate = 1.4;

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = fract(TIME * rate + dot(world, vec3(0.13, 0.07, 0.11)));
	float on = smoothstep(0.0, 0.05, phase) * (1.0 - smoothstep(0.45, 0.5, phase));
	ALBEDO = tint * mix(0.25, 2.4, on);
}
