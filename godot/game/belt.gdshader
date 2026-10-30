// A conveyor's surface: dark rubber with chevrons that slide toward the belt's front as it runs.
shader_type spatial;

uniform float speed = 0.5;
uniform vec3 stripe : source_color = vec3(0.95, 0.55, 0.15);

void fragment() {
	float v = fract(UV.y * 2.0 - TIME * speed * 2.0);
	float chevron = step(0.82, fract(v + abs(UV.x - 0.5) * 0.6));
	ALBEDO = mix(vec3(0.09, 0.09, 0.1), stripe, chevron * 0.8);
	ROUGHNESS = 0.8;
}
