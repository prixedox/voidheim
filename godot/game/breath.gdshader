// Colour is air (sim/breath.gd): what is on screen, drained to grey wherever there is no air. Each pixel's
// ground point comes back from the depth buffer; colour lives within reach of the air spots and of the
// pilot's own bubble, and everywhere as far as terraforming has gone. Strong accent colours (oxygen mint,
// signal orange, lava, glowing ore) keep theirs, and a thin mint line marks where an air spot's reach ends.
// Drawn on a quad parented to the camera, first of the see-through pass (BreathFx), so smoke, glows and
// ghosts draw over it.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, filter_nearest;
#include "res://game/air.gdshaderinc"
uniform vec3 air_line : source_color = vec3(0.45, 1.0, 0.82);
// 0 … 1: at home (v13 W3): the view warmer and a touch brighter.
uniform float home = 0.0;
// 1 on Cinder (BreathFx.configure_haze): its heat haze, the view low over the ground bent by rising ripples.
uniform float haze = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

void fragment() {
	// The heat haze: strongest at the bottom of the view (the near ground), none above the horizon line.
	vec2 uv = SCREEN_UV;
	float low = smoothstep(0.45, 1.0, uv.y) * haze;
	vec2 wobble = vec2(sin(uv.y * 90.0 - TIME * 3.1 + sin(uv.x * 17.0 + TIME)), cos(uv.x * 70.0 + TIME * 2.3 + uv.y * 30.0));
	vec3 col = texture(screen, uv + wobble * 0.004 * low).rgb;
	float z = texture(depth, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, z) * 2.0 - 1.0;
	bool sky = z >= 0.99999;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, z);
	bool sky = z <= 0.00001;
#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 at = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	float line;
	float alive = air_alive(at, sky, line);
	vec3 out_col = air_grey(col, alive);
	// The air's edge, faint, on the ground only, and gone once the whole world breathes.
	out_col = mix(out_col, air_line, line * 0.45 * (1.0 - world) * (1.0 - home));
	out_col *= mix(vec3(1.0), vec3(1.1, 1.02, 0.86), home);
	ALBEDO = out_col;
}
