// The bare moon's ground: region tint from the vertices, grit and pebbles from world-space noise at two
// scales, layered rock on steep slopes and dust settled on the flats; the noise also bumps the surface so
// a low sun rakes across it.
shader_type spatial;
render_mode cull_back;

uniform sampler2D grit : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
// 1 on a dead moon: the frozen highlands are white ice; it melts away toward bare rock as heat rises.
uniform float ice = 1.0;
// 1 on a world whose ground is split by molten fissures; 1 on one whose ground glitters with frost.
uniform float lava = 0.0;
uniform float frost = 0.0;
// 1 on a world grown over with fungus: its moss and grass violet and teal, dotted with glowing spore caps.
uniform float spore = 0.0;
// 0 … 1: how wet the ground is as terraforming soaks it (and in rain): darker, and glossy in the hollows.
uniform float wet = 0.0;
// Each body's ground has its own cast (Cinder's ochre, Rime's blue).
uniform vec3 palette = vec3(1.0);
// Life: up to 32 sources (x, z, reach), life everywhere (0 … 1), and which layers can grow.
uniform vec4 life_sources[32];
uniform int life_count = 0;
uniform float life_everywhere = 0.0;
uniform float moss_open = 0.0;
uniform float grass_open = 0.0;
// 0 on Low: skips the close-up layers (pebbles, lichen, frost glints, bump), the costliest fetches on a
// weak GPU and the least visible at Low's render scale.
uniform float detail = 1.0;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Height of the small relief at a point: ripples and lumps of the regolith.
float relief(vec2 p) {
	return texture(grain, p / 3.1 + 0.21).r;
}

void fragment() {
	float near = texture(grain, world_pos.xz / 4.3).r;
	float mid = texture(grain, world_pos.xz / 23.0).r;
	float far = texture(grain, world_pos.xz / 170.0).r;
	float slope = 1.0 - smoothstep(0.65, 0.85, world_normal.y);
	vec3 dust = COLOR.rgb * (0.82 + 0.35 * mid) * (0.9 + 0.2 * far);
	// Cliffs show their layers: bands in height, broken by noise so they don't run ruler-straight.
	float side = texture(grain, world_pos.xy / 5.0 + world_pos.zy / 7.0).r;
	float strata = 0.82 + 0.18 * sin(world_pos.y * 2.3 + side * 4.0) + 0.1 * sin(world_pos.y * 7.1 + side * 9.0);
	vec3 rock = COLOR.rgb * vec3(0.55, 0.52, 0.55) * (0.65 + 0.5 * side) * strata;
	vec3 col = mix(dust, rock, slope) * palette;
	// Ice shows as the pale blue-white of the highlands' vertex tint; thawed, the same ground is wet dark rock.
	float icy = smoothstep(0.7, 0.8, COLOR.b) * (1.0 - slope);
	col = mix(col, vec3(0.32, 0.31, 0.33) * (0.8 + 0.3 * mid), icy * (1.0 - ice));
	col *= mix(1.0, 0.75 + 0.5 * near, 1.0 - smoothstep(10.0, 60.0, length(VERTEX)));
	// Two grit scales at odd ratios, so neither one's repeat reads as a grid.
	col *= (texture(grit, world_pos.xz / 6.7).rgb + texture(grit, world_pos.xz / 2.9 + 0.37).rgb) * 0.3 + 0.6;
	// Broad patches of darker and paler ground, so the plain isn't one even grey to the horizon.
	float broad = texture(grain, world_pos.xz / 410.0 + 0.5).r;
	col *= 0.78 + 0.44 * smoothstep(0.25, 0.75, broad) * (0.7 + 0.6 * far);
	// Pebbles up close: scattered dark and pale specks.
	if (detail > 0.5) {
		float speck = texture(grain, world_pos.xz / 0.9 + 0.63).r;
		float fade = 1.0 - smoothstep(8.0, 30.0, length(VERTEX));
		col *= 1.0 - fade * (smoothstep(0.72, 0.8, speck) * 0.35 - smoothstep(0.25, 0.18, speck) * 0.2);
	}
	// Living ground: dark moss first, then grass green, patchy at the edges of each source's reach.
	float life = life_everywhere;
	for (int i = 0; i < life_count; i++) {
		vec4 src = life_sources[i];
		float d = distance(world_pos.xz, src.xy);
		life = max(life, 1.0 - smoothstep(src.z * 0.55, src.z, d));
	}
	life *= moss_open * (1.0 - slope * 0.8);
	float patch = smoothstep(0.35, 0.65, mid + life * 0.6 - 0.3);
	// Moss grows in cushions: dark in the hollows, with pale lichen rosettes dotted over it.
	vec3 moss = vec3(0.1, 0.18, 0.07) * (0.55 + 0.8 * smoothstep(0.3, 0.8, near));
	if (detail > 0.5 && life > 0.0) {
		float lichen = smoothstep(0.78, 0.86, texture(grain, world_pos.xz / 1.3 + 0.41).r);
		moss = mix(moss, vec3(0.42, 0.45, 0.22), lichen * 0.6);
	}
	vec3 grass = vec3(0.14, 0.3, 0.07) * (0.8 + 0.4 * near) * (0.85 + 0.3 * mid);
	moss = mix(moss, vec3(0.16, 0.08, 0.18) * (0.6 + 0.8 * near), spore);
	grass = mix(grass, vec3(0.1, 0.2, 0.18) * (0.8 + 0.4 * near) * (0.85 + 0.3 * mid), spore);
	vec3 green = mix(moss, grass, grass_open * smoothstep(0.4, 0.9, life));
	col = mix(col, green, life * patch);
	// Molten fissures: thin winding cracks, charred at the lips, glowing and slowly pulsing in the low ground.
	float vein = 1.0 - smoothstep(0.0, 0.035, abs(texture(grain, world_pos.xz / 37.0 + 0.13).r - 0.5));
	vein *= lava * (1.0 - slope * 0.7) * smoothstep(0.35, 0.6, 1.0 - mid);
	col *= 1.0 - smoothstep(0.0, 0.4, vein) * 0.92;
	EMISSION = vec3(1.0, 0.2, 0.02) * smoothstep(0.45, 1.0, vein) * (1.3 + 0.35 * sin(TIME * 0.8 + world_pos.x * 0.05));
	// Frost: pale crystals scattered over the flats, catching the light.
	float glint = 0.0;
	if (detail > 0.5 && frost > 0.0) {
		glint = smoothstep(0.86, 0.95, texture(grain, world_pos.xz / 0.6 + 0.77).r) * frost * (1.0 - slope);
	}
	col = mix(col, vec3(0.9, 0.95, 1.0), frost * 0.15 * (1.0 - slope));
	col += vec3(0.6, 0.7, 0.8) * glint * 0.5;
	if (detail > 0.5 && spore > 0.0) {
		float cap = smoothstep(0.9, 0.95, texture(grain, world_pos.xz / 2.1 + 0.29).r) * spore * life * (1.0 - slope);
		col = mix(col, vec3(0.4, 0.9, 0.7), cap * 0.6);
		EMISSION += vec3(0.1, 0.5, 0.35) * cap * 0.8;
	}
	// Wet ground soaks dark; the low patches hold a sheen of water that catches the sky.
	float damp = wet * (1.0 - slope * 0.6);
	float sheen = damp * smoothstep(0.6, 0.35, mid);
	col *= 1.0 - 0.42 * damp - 0.12 * sheen;
	ALBEDO = col;
	ROUGHNESS = mix(mix(mix(0.92, 0.75, icy * ice), 0.25, glint), 0.12, max(sheen, damp * 0.45));
	SPECULAR = 0.25 + glint * 0.6 + sheen * 0.5;
	// Bump: the relief's slope in world space tilts the normal; it fades out with distance, where it would
	// only shimmer.
	vec3 n = world_normal;
	if (detail > 0.5) {
		float e = 0.25;
		vec2 p = world_pos.xz;
		float h = relief(p);
		vec2 grad = vec2(relief(p + vec2(e, 0.0)) - h, relief(p + vec2(0.0, e)) - h) / e;
		// Gentle, and fading where the ground is seen edge-on: a strong bump under a low sun turns to blotches.
		float facing = dot(world_normal, normalize(CAMERA_POSITION_WORLD - world_pos));
		float bump = 0.06 * smoothstep(0.08, 0.45, facing) * (1.0 - smoothstep(25.0, 90.0, length(VERTEX))) * (1.0 - life * patch * 0.6);
		n = normalize(world_normal - vec3(grad.x, 0.0, grad.y) * bump);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
