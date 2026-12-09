// Lakes: ripples from drifting wave sets; the bed seen through the water, wavering with them and fading
// into colour with depth (from the depth buffer); a pale fringe at the shore; mirror-like at grazing
// angles. The bed is the screen copied before the grey (breath.gdshader), and the water paints over that,
// so it greys itself by the air where it lies (v14 W5): blue only where there is air or a living world.
shader_type spatial;
render_mode cull_disabled, depth_draw_always;

uniform vec3 shallow : source_color = vec3(0.24, 0.5, 0.55);
uniform vec3 deep : source_color = vec3(0.04, 0.14, 0.24);
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
#include "res://game/air.gdshaderinc"

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 wave(vec2 p, vec2 dir, float freq, float speed) {
	float ph = dot(p, dir) * freq + TIME * speed;
	return dir * cos(ph) * freq;
}

void fragment() {
	vec2 slope = wave(wpos.xz, normalize(vec2(1.0, 0.4)), 0.35, 1.3) * 0.06
		+ wave(wpos.xz, normalize(vec2(-0.6, 1.0)), 0.9, 2.1) * 0.03
		+ wave(wpos.xz, normalize(vec2(0.2, -1.0)), 2.3, 3.3) * 0.012;
	NORMAL = normalize((VIEW_MATRIX * vec4(-slope.x, 1.0, -slope.y, 0.0)).xyz);
	// How much water lies between the surface and the ground behind it.
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float ground = -behind.z / behind.w;
	float thickness = clamp(ground - (-VERTEX.z), 0.0, 40.0);
	float k = 1.0 - exp(-thickness * 0.18);
	// The bed behind, bent by the ripples (less right at the shore, where there's little water to bend it).
	vec2 bent = SCREEN_UV + slope * 0.03 * smoothstep(0.0, 2.0, thickness);
	vec3 bed = texture(screen_tex, bent).rgb;
	vec3 water = mix(shallow, deep, k);
	float shore = 1.0 - smoothstep(0.0, 0.6, thickness);
	// Seen edge-on the surface mirrors the sky; looking down you see into it.
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 seen = mix(bed * mix(vec3(1.0), shallow * 1.6, 0.5), water, k);
	float line;
	ALBEDO = air_grey(mix(seen, vec3(0.85, 0.9, 0.9), shore * 0.5) * (1.0 - fresnel * 0.6), air_alive(wpos, false, line));
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.5 + fresnel * 0.5;
}
