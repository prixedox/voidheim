// A thruster's flame: a white-hot core at the nozzle cooling to the drive's colour and fading at the tip,
// with streaks running down it and a flicker.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform vec3 tint : source_color = vec3(1.0, 0.55, 0.2);

void fragment() {
	// UV.y runs from the nozzle (0) to the tip (1) on the cone's side.
	float along = UV.y;
	float streak = 0.75 + 0.25 * sin(UV.x * 40.0 + TIME * 30.0 + along * 12.0);
	float flicker = 0.85 + 0.15 * sin(TIME * 47.0) * sin(TIME * 31.0 + 1.3);
	vec3 hot = mix(vec3(1.0, 0.95, 0.85), tint * 1.2, smoothstep(0.0, 0.22, along));
	float fade = (1.0 - smoothstep(0.2, 1.0, along)) * streak * flicker;
	// Brightest where you look straight through the cone's middle.
	float core = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.6);
	ALBEDO = hot * fade * core * 2.2;
}
