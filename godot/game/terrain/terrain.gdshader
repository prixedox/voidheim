// The bare moon's ground: region tint from the vertices, grit and pebbles from world-space noise at two
// scales, darker rock on steep slopes and dust settled on the flats.
shader_type spatial;
render_mode cull_back;

uniform sampler2D grit : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
// 1 on a dead moon: the frozen highlands are white ice; it melts away toward bare rock as heat rises.
uniform float ice = 1.0;
// Each body's ground has its own cast (Cinder's ochre, Rime's blue).
uniform vec3 palette = vec3(1.0);
// Life: up to 32 sources (x, z, reach), life everywhere (0 … 1), and which layers can grow.
uniform vec4 life_sources[32];
uniform int life_count = 0;
uniform float life_everywhere = 0.0;
uniform float moss_open = 0.0;
uniform float grass_open = 0.0;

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
	vec3 col = mix(dust, rock, slope) * palette;
	// Ice shows as the pale blue-white of the highlands' vertex tint; thawed, the same ground is wet dark rock.
	float icy = smoothstep(0.7, 0.8, COLOR.b) * (1.0 - slope);
	col = mix(col, vec3(0.32, 0.31, 0.33) * (0.8 + 0.3 * mid), icy * (1.0 - ice));
	col *= mix(1.0, 0.75 + 0.5 * near, 1.0 - smoothstep(10.0, 60.0, length(VERTEX)));
	// Two grit scales at odd ratios, so neither one's repeat reads as a grid.
	col *= (texture(grit, world_pos.xz / 6.7).rgb + texture(grit, world_pos.xz / 2.9 + 0.37).rgb) * 0.3 + 0.6;
	// Living ground: dark moss first, then grass green, patchy at the edges of each source's reach.
	float life = life_everywhere;
	for (int i = 0; i < life_count; i++) {
		vec4 src = life_sources[i];
		float d = distance(world_pos.xz, src.xy);
		life = max(life, 1.0 - smoothstep(src.z * 0.55, src.z, d));
	}
	life *= moss_open * (1.0 - slope * 0.8);
	float patch = smoothstep(0.35, 0.65, mid + life * 0.6 - 0.3);
	vec3 moss = vec3(0.16, 0.26, 0.12) * (0.8 + 0.4 * near);
	vec3 grass = vec3(0.22, 0.42, 0.14) * (0.85 + 0.3 * near);
	vec3 green = mix(moss, grass, grass_open * smoothstep(0.4, 0.9, life));
	col = mix(col, green, life * patch);
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
