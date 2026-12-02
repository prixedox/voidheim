// The bare moon's ground in the low-poly style (docs/art-direction.md): each triangle shaded flat as one
// facet, region colour from the vertices, a slight tone per facet, rock on the steep faces and colour bands
// in height, all with hard edges. The worlds' own grounds (Cinder's basalt and lava, Rime's snow and ice,
// Verdance's moss, the Belt's dust) are broad flat patches; no grit, pebbles or bump.
shader_type spatial;
render_mode cull_back;

// Kept for the code that sets it; the low-poly ground uses only `grain`, at broad scales.
uniform sampler2D grit : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
// 1 on a dead moon: the frozen highlands are white ice; it melts away toward bare rock as heat rises.
uniform float ice = 1.0;
// 1 on a world whose ground is split by molten fissures; 1 on one whose ground glitters with frost.
uniform float lava = 0.0;
uniform float frost = 0.0;
// 1 on a world grown over with fungus: its moss and grass violet and teal, dotted with glowing spore caps.
uniform float spore = 0.0;
// 1 on the Belt's shards: pale fine dust settled on the flats, dark stone where it blows off.
uniform float shard = 0.0;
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
// 0 on Low: skips the spore caps.
uniform float detail = 1.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Smooth value noise (0 … 1), computed here rather than read from `grain`: the same on every renderer.
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(vec3(i, 0.0));
	float b = hash(vec3(i + vec2(1.0, 0.0), 0.0));
	float c = hash(vec3(i + vec2(0.0, 1.0), 0.0));
	float d = hash(vec3(i + vec2(1.0, 1.0), 0.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Broad noise (0 … 1) with features about `scale` metres across; `offset` picks another field.
float broad(vec2 p, float scale, float offset) {
	vec2 q = p / scale + offset * 37.0;
	return vnoise(q) * 0.65 + vnoise(q * 2.3 + 5.1) * 0.35;
}

void fragment() {
	// The facet's normal in world space (for slope and tone) and view space (for light), turned to face up
	// and the camera, so it holds whichever way the screen's y runs.
	vec3 face = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
	if (face.y < 0.0) {
		face = -face;
	}
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	float tone = hash(floor(face * 9.0 + 0.5) + floor(world_pos * 0.25));
	float mid = broad(world_pos.xz, 23.0, 0.0);
	float far = broad(world_pos.xz, 170.0, 0.0);
	float steep = step(0.8, 1.0 - face.y + 0.05 * tone);

	vec3 dust = COLOR.rgb * (0.92 + 0.1 * tone);
	vec3 rock = COLOR.rgb * vec3(0.58, 0.55, 0.58) * (0.9 + 0.15 * tone);
	vec3 col = mix(dust, rock, steep) * palette;
	// Height bands: the high ground a step paler, the low ground a step darker.
	col *= 0.9 + 0.08 * floor(clamp((world_pos.y + 10.0) / 18.0, 0.0, 3.0));
	// Broad patches of darker ground, so the plain isn't one colour to the horizon.
	col *= mix(1.0, 0.86, step(0.6, broad(world_pos.xz, 410.0, 0.5)));

	// Cinder: black basalt with drifts of grey ash; the warmth comes from the fissures' light.
	vec3 basalt = vec3(0.12, 0.1, 0.095) * (0.9 + 0.2 * tone);
	vec3 ash = vec3(0.36, 0.33, 0.31) * (0.92 + 0.1 * tone);
	vec3 cinder_ground = mix(basalt, ash, step(0.6, broad(world_pos.xz, 90.0, 0.71)) * (1.0 - steep));
	col = mix(col, cinder_ground * vec3(1.15, 0.95, 0.85), lava * 0.85);
	// Ice shows as the pale blue-white of the highlands' vertex tint; thawed, the same ground is dark rock.
	float icy = step(0.75, COLOR.b) * (1.0 - steep);
	col = mix(col, vec3(0.32, 0.31, 0.33) * (0.9 + 0.15 * tone), icy * (1.0 - ice));

	// Living ground: moss first, then grass, in patches at the edges of each source's reach.
	float life = life_everywhere;
	for (int i = 0; i < life_count; i++) {
		vec4 src = life_sources[i];
		float d = distance(world_pos.xz, src.xy);
		life = max(life, 1.0 - smoothstep(src.z * 0.55, src.z, d));
	}
	life *= moss_open * (1.0 - steep * 0.8);
	float patch = step(0.5, mid + life * 0.6 - 0.3);
	vec3 moss = mix(vec3(0.14, 0.22, 0.09), vec3(0.2, 0.12, 0.24), spore) * (0.9 + 0.15 * tone);
	vec3 grass = mix(vec3(0.2, 0.38, 0.1), vec3(0.12, 0.3, 0.26), spore) * (0.9 + 0.15 * tone);
	vec3 green = mix(moss, grass, grass_open * step(0.65, life));
	col = mix(col, green, step(0.01, life) * patch);

	// Molten fissures: winding cracks, glowing and slowly pulsing in the low ground; pools in the hollows.
	float n1 = abs(broad(world_pos.xz, 37.0, 0.13) - 0.5);
	float n2 = abs(broad(world_pos.xz, 13.0, 0.57) - 0.5);
	float low_ground = step(0.45, 1.0 - mid);
	// Thin lines alias to speckle far off: they widen with distance, the fine network fades, and the whole
	// fades into the haze.
	float dist = length(VERTEX);
	float widen = 1.0 + dist / 50.0;
	float fine = 1.0 - smoothstep(60.0, 140.0, dist);
	float near_vein = 1.0 - smoothstep(250.0, 450.0, dist);
	float vein = max(step(n1, 0.007 * widen), step(n2, 0.004) * 0.8 * fine) * lava * (1.0 - steep) * low_ground * near_vein;
	float pulse = 1.3 + 0.35 * sin(TIME * 0.8 + world_pos.x * 0.05) + 0.15 * sin(TIME * 2.3 + world_pos.z * 0.11);
	col = mix(col, vec3(0.05, 0.03, 0.03), vein);
	EMISSION = vec3(1.0, 0.28, 0.04) * vein * pulse * 2.2;
	float pool = lava * step(0.9, 1.0 - mid) * (1.0 - steep);
	float skin = step(0.5, broad(world_pos.xz, 3.3, 0.19));
	col = mix(col, vec3(0.05, 0.03, 0.03), pool * skin);
	EMISSION = mix(EMISSION, vec3(1.0, 0.32, 0.05) * 2.6 * pulse, pool * (1.0 - skin));

	// Rime: snow on the flats, rock on the slopes, a sheet of blue ice in the lowest ground.
	float snow = frost * step(0.82, face.y) * step(0.4, mid + 0.25 * far);
	col = mix(col, mix(vec3(0.7, 0.8, 0.92), vec3(0.93, 0.95, 0.99), step(0.5, tone)), snow);
	float ice_sheet = frost * step(0.78, 1.0 - mid) * (1.0 - steep);
	col = mix(col, vec3(0.42, 0.6, 0.76), ice_sheet * 0.85);

	// The Belt: pale dust on the flats over darker stone.
	float fines = shard * step(0.88, face.y) * step(0.52, mid);
	col = mix(col, vec3(0.62, 0.6, 0.58) * (0.92 + 0.1 * tone), fines * 0.8);

	// Verdance: glowing spore caps dotted over the living ground.
	if (detail > 0.5 && spore > 0.0) {
		float cap = step(0.93, broad(world_pos.xz, 2.1, 0.29)) * spore * step(0.01, life) * (1.0 - steep);
		col = mix(col, vec3(0.4, 0.9, 0.7), cap * 0.7);
		EMISSION += vec3(0.1, 0.5, 0.35) * cap * 0.8;
	}

	// Wet ground soaks dark; the low patches hold a sheen of water.
	float damp = wet * (1.0 - steep * 0.6);
	float sheen = damp * step(0.55, 1.0 - mid);
	col *= 1.0 - 0.4 * damp - 0.12 * sheen;
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.95, 0.2, max(sheen, ice_sheet)), 0.7, snow * 0.5);
	SPECULAR = 0.2 + sheen * 0.4 + ice_sheet * 0.4;
	NORMAL = n;
}
