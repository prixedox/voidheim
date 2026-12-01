// The faint shimmer of held air across a doorway into a pressurised room: the view through it wavers a
// little and a thin cold sheen drifts up it. Laid on a quad filling the opening (Base._shimmer).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 1.0;

void fragment() {
	vec2 wave = vec2(sin(UV.y * 22.0 + TIME * 2.1), cos(UV.x * 17.0 - TIME * 1.7)) * 0.0035 * strength;
	vec3 seen = texture(screen, SCREEN_UV + wave).rgb;
	float sheen = smoothstep(0.92, 1.0, sin(UV.y * 9.0 - TIME * 1.3 + UV.x * 2.0)) * 0.08;
	// Fade at the opening's edges so it has no hard frame.
	float edge = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x) * smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.9, UV.y);
	ALBEDO = seen + vec3(0.55, 0.85, 1.0) * sheen;
	ALPHA = edge * 0.9 * strength;
}
