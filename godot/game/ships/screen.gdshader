// v12: a cockpit instrument screen: a dim teal panel with scrolling read-out lines, a sweep and a grid,
// brighter while the ship is flown (`power`, set on the flown ship's own copy of the material).
shader_type spatial;
render_mode unshaded;

uniform vec3 tint : source_color = vec3(0.2, 0.9, 1.0);
uniform float power = 0.35;

void fragment() {
	vec2 uv = UV;
	float row = floor(uv.y * 14.0 - TIME * 0.6);
	float lines = step(0.55, fract(uv.y * 14.0 - TIME * 0.6)) * step(0.2, fract(sin(row * 91.7) * 437.5));
	float grid = max(step(0.94, fract(uv.x * 8.0)), step(0.94, fract(uv.y * 6.0)));
	float sweep = smoothstep(0.08, 0.0, abs(fract(TIME * 0.25) - uv.x));
	ALBEDO = tint * (0.12 + power * (0.5 * lines + 0.25 * grid + 0.8 * sweep + 0.3));
}
