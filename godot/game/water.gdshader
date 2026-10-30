// Lakes: ripples from two drifting wave sets, colour deepening with the water's depth (from the depth
// buffer), a pale fringe where it meets the shore, and the sky's sheen at grazing angles.
shader_type spatial;
render_mode cull_disabled, depth_draw_always;

uniform vec3 shallow : source_color = vec3(0.24, 0.5, 0.55);
uniform vec3 deep : source_color = vec3(0.04, 0.14, 0.24);
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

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
	ALBEDO = mix(shallow, deep, k);
	float shore = 1.0 - smoothstep(0.0, 0.6, thickness);
	ALBEDO = mix(ALBEDO, vec3(0.85, 0.9, 0.9), shore * 0.6);
	ALPHA = clamp(0.35 + k * 0.6, 0.0, 0.95);
	ROUGHNESS = 0.06;
	METALLIC = 0.1;
	SPECULAR = 0.7;
}
