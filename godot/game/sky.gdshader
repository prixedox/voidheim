// The sky: a gradient from horizon to zenith in the air's colours, the sun with a halo, stars once it's
// dark, and the system's other worlds hanging in it, lit from the sun's side.
shader_type sky;

uniform vec3 sky_top : source_color = vec3(0.1, 0.11, 0.16);
uniform vec3 sky_horizon : source_color = vec3(0.74, 0.62, 0.52);
uniform vec3 ground_horizon : source_color = vec3(0.5, 0.42, 0.36);
uniform vec3 ground_bottom : source_color = vec3(0.12, 0.1, 0.1);
uniform float energy = 1.0;
// 0 by day … 1 at the darkest of night.
uniform float night = 0.0;
// Up to two worlds: direction, apparent radius (radians), colour.
uniform vec3 world_dir[2];
uniform float world_size[2];
uniform vec3 world_color[2] : source_color;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = EYEDIR;
	vec3 col;
	if (d.y >= 0.0) {
		col = mix(sky_horizon, sky_top, pow(d.y, 0.55));
	} else {
		col = mix(ground_horizon, ground_bottom, pow(-d.y, 0.6));
	}
	col *= energy;
	if (LIGHT0_ENABLED) {
		float s = dot(d, LIGHT0_DIRECTION);
		// A sharp disc and a wide soft halo, warmer near the horizon.
		col += LIGHT0_COLOR * (smoothstep(0.9993, 0.9996, s) * 12.0 + pow(max(s, 0.0), 120.0) * 0.6 + pow(max(s, 0.0), 8.0) * 0.12) * LIGHT0_ENERGY;
	}
	if (!AT_CUBEMAP_PASS && d.y > -0.05) {
		// Stars: one in a few hundred cells of the sky, each its own brightness, twinkling a little.
		vec3 cell = floor(d * 260.0);
		float h = hash(cell);
		float star = smoothstep(0.9965, 1.0, h) * (0.6 + 0.4 * sin(TIME * (1.0 + h * 3.0) + h * 40.0));
		vec3 c = mix(vec3(1.0, 0.85, 0.7), vec3(0.75, 0.85, 1.0), hash(cell + 7.0));
		col += c * star * 3.0 * night * smoothstep(-0.05, 0.15, d.y);
		// The other worlds: discs lit on the side facing the sun, the rest faintly visible.
		for (int i = 0; i < 2; i++) {
			float a = acos(clamp(dot(d, world_dir[i]), -1.0, 1.0));
			if (a < world_size[i]) {
				vec3 n = normalize(d - world_dir[i] * cos(a));
				float k = a / world_size[i];
				vec3 surf = normalize(n * k - world_dir[i] * sqrt(1.0 - k * k));
				float lit = LIGHT0_ENABLED ? clamp(dot(surf, LIGHT0_DIRECTION) * 1.5 + 0.1, 0.0, 1.0) : 0.3;
				float edge = smoothstep(1.0, 0.94, k);
				col = mix(col, world_color[i] * (0.04 + lit * 1.4), edge * (0.35 + 0.65 * night));
			}
		}
	}
	COLOR = col;
}
