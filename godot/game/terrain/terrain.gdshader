// The bare moon's ground: region tint from the vertices, grit and pebbles from world-space noise at two
// scales, darker rock on steep slopes and dust settled on the flats.
shader_type spatial;
render_mode cull_back;

uniform sampler2D grit : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float near = texture(grain, world_pos.xz / 4.3).r;
	float mid = texture(grain, world_pos.xz / 23.0).r;
	float far = texture(grain, world_pos.xz / 170.0).r;
	float slope = 1.0 - smoothstep(0.65, 0.85, world_normal.y);
	vec3 dust = COLOR.rgb * (0.82 + 0.35 * mid) * (0.9 + 0.2 * far);
	vec3 rock = COLOR.rgb * vec3(0.55, 0.52, 0.55) * (0.7 + 0.5 * texture(grain, world_pos.xy / 5.0 + world_pos.zy / 7.0).r);
	vec3 col = mix(dust, rock, slope);
	col *= mix(1.0, 0.75 + 0.5 * near, 1.0 - smoothstep(10.0, 60.0, length(VERTEX)));
	// Two grit scales at odd ratios, so neither one's repeat reads as a grid.
	col *= (texture(grit, world_pos.xz / 6.7).rgb + texture(grit, world_pos.xz / 2.9 + 0.37).rgb) * 0.3 + 0.6;
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
