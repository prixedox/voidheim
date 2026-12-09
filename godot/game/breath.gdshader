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
uniform vec4 spots[24];
uniform int spot_count = 0;
uniform vec3 suit = vec3(0.0);
uniform float suit_radius = 4.0;
uniform float world = 0.0;
uniform float dead_colour = 0.12;
uniform vec3 air_line : source_color = vec3(0.45, 1.0, 0.82);
// 0 … 1: at home (v13 W3): the view warmer and a touch brighter.
uniform float home = 0.0;
// 1 on Cinder (BreathFx.configure_haze): its heat haze, the view low over the ground bent by rising ripples.
uniform float haze = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

float falloff(float d, float r) {
	return 1.0 - smoothstep(r * 0.65, r, d);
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
	float alive = world;
	float line = 0.0;
	if (!sky) {
		alive = max(alive, falloff(distance(at, suit), suit_radius));
		for (int i = 0; i < spot_count; i++) {
			float d = distance(at.xz, spots[i].xy);
			alive = max(alive, falloff(d, spots[i].z));
			// Wider for a wide spot (the finale's flood, v13 X3), so its front reads from far off.
			line = max(line, 1.0 - smoothstep(0.0, max(0.12, spots[i].z * 0.008), abs(d - spots[i].z)));
		}
	}
	// Accents keep their colour: strongly saturated and bright.
	float hi = max(col.r, max(col.g, col.b));
	float sat = (hi - min(col.r, min(col.g, col.b))) / max(hi, 0.0001);
	float accent = smoothstep(0.55, 0.8, sat) * smoothstep(0.3, 0.55, hi);
	float keep = max(mix(dead_colour, 1.0, alive), accent);
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	// The dead world: grey, a touch cool and flat.
	vec3 grey = vec3(luma) * vec3(0.95, 0.98, 1.03);
	vec3 out_col = mix(grey, col, keep);
	// The air's edge, faint, on the ground only, and gone once the whole world breathes.
	out_col = mix(out_col, air_line, line * 0.45 * (1.0 - world) * (1.0 - home));
	out_col *= mix(vec3(1.0), vec3(1.1, 1.02, 0.86), home);
	ALBEDO = out_col;
}
