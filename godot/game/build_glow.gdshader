// The light a piece gives off as it goes up or comes down (Base.rise, Base.crumble), laid over its own
// paint (material_overlay): a band of light climbing from its foot to its top as `progress` runs 0 to 1,
// and a rim glow fading out behind it. `fade` scales it all.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_add;

uniform float progress = 0.0;
uniform float fade = 1.0;
uniform vec3 colour : source_color = vec3(0.35, 0.95, 1.0);
uniform float top = 2.6;

varying float local_y;

void vertex() {
	local_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - MODEL_MATRIX[3].y;
}

void fragment() {
	float h = clamp(local_y / top, 0.0, 1.0);
	float band = smoothstep(0.12, 0.0, abs(h - progress));
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0) * (1.0 - progress);
	ALBEDO = colour * (band * 2.0 + rim * 0.8) * fade;
}
