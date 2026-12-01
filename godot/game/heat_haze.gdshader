// Cinder's heat haze: the view shimmers low over the ground, the lower half of the screen bent by slowly
// rising ripples. Drawn on a quad just in front of the camera, reading what is already on screen.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 0.004;

void vertex() {
	// Cover the whole screen whatever the camera.
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	// Strongest at the bottom of the view (the near ground), none above the horizon line.
	float low = smoothstep(0.45, 1.0, uv.y);
	vec2 wobble = vec2(sin(uv.y * 90.0 - TIME * 3.1 + sin(uv.x * 17.0 + TIME)), cos(uv.x * 70.0 + TIME * 2.3 + uv.y * 30.0));
	ALBEDO = texture(screen, uv + wobble * strength * low).rgb;
}
