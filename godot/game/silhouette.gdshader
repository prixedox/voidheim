// Silhouettes in the grey (v13 Z1, sim/silhouettes.gd): an overlay on far landmarks, wrecks, lairs and
// region features that darkens them with distance and keeps out of the fog, so they read as dark shapes
// against the haze. Near, it is gone and the shape is as it is.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, shadows_disabled;

uniform float near_d = 70.0;
uniform float far_d = 220.0;
uniform float shade = 0.82;
uniform vec3 tint : source_color = vec3(0.09, 0.1, 0.12);

varying float dist;

void vertex() {
	dist = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
}

void fragment() {
	ALBEDO = tint;
	ALPHA = shade * smoothstep(near_d, far_d, dist);
}
