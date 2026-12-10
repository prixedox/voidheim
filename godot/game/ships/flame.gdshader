// A thruster's flame: a white-hot core at the nozzle cooling to the drive's colour and fading at the tip,
// with streaks running down it and a flicker. A cut-out drawn with the solid world (v14 V3), not a blend:
// blended or added, it never showed (the transparent pass is lost under the frame's post effects), so the
// streaks and flicker now move its ragged edge instead of its brightness.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.55, 0.2);
// How far UV.y runs nozzle to tip: 1 on a ship's flame, 2 on a cylinder's side (the jump jet, Effects.flame).
uniform float reach = 1.0;

void fragment() {
	// UV.y runs from the nozzle (0) to the tip (1) on the cone's side.
	float along = UV.y * reach;
	float streak = 0.75 + 0.25 * sin(UV.x * 40.0 + TIME * 30.0 + along * 12.0);
	float flicker = 0.85 + 0.15 * sin(TIME * 47.0) * sin(TIME * 31.0 + 1.3);
	vec3 hot = mix(vec3(1.0, 0.95, 0.85), tint * 1.2, smoothstep(0.0, 0.22, along));
	float fade = (1.0 - smoothstep(0.2, 1.0, along)) * streak * flicker;
	ALBEDO = hot * 1.3;
	ALPHA = fade;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
}
