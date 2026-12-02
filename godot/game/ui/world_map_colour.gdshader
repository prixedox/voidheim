// Colour is air on the world map (v13 X1, sim/breath.gd): the land drawn grey, in colour round the air spots
// (with a mint ring) and everywhere as far as terraforming has gone.
shader_type canvas_item;

uniform vec4 spots[24];
uniform int spot_count = 0;
uniform float world = 0.0;
uniform float dead_colour = 0.12;
uniform vec3 air_line : source_color = vec3(0.45, 1.0, 0.82);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float alive = world;
	float ring = 0.0;
	for (int i = 0; i < spot_count; i++) {
		float d = distance(UV, spots[i].xy);
		float r = spots[i].z;
		alive = max(alive, 1.0 - smoothstep(r * 0.8, r, d));
		ring = max(ring, 1.0 - smoothstep(0.0, 0.0025, abs(d - r)));
	}
	float luma = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(vec3(luma) * vec3(0.95, 0.98, 1.03), c.rgb, mix(dead_colour, 1.0, alive));
	col = mix(col, air_line, ring * 0.8 * (1.0 - world));
	COLOR = vec4(col, c.a);
}
