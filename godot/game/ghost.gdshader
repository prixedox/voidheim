// A building preview as a hologram: see-through cyan, brighter at its silhouette, a fine grid of light
// over every face, and a band of light sweeping up through it.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	vec3 g = abs(fract(wpos * 2.0) - 0.5);
	float grid = smoothstep(0.44, 0.5, max(max(g.x, g.y), g.z));
	float sweep = smoothstep(0.85, 1.0, sin(wpos.y * 3.0 + wpos.x * 0.5 - TIME * 2.5));
	float pulse = 0.85 + 0.15 * sin(TIME * 4.0);
	ALBEDO = vec3(0.3, 0.85, 1.0);
	ALPHA = clamp((0.22 + rim * 0.5 + grid * 0.45 + sweep * 0.3) * pulse, 0.0, 0.9);
}
