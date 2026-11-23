extends TestCase

const MOSSY := {"heat": 120000.0}
const ALIVE := {"heat": 1500000.0}


func test_nothing_grows_on_a_dead_moon() -> void:
	var src := [{"kind": "vegetube", "x": 0.0, "z": 0.0, "age": 5000.0}]
	check(Flora.life_at(0, 0, src, {}) == 0.0, "life on a dead moon")
	check(not Flora.layer_open("moss", {}), "moss open on a dead moon")


func test_a_vegetube_greens_a_growing_circle() -> void:
	var young := [{"kind": "vegetube", "x": 0.0, "z": 0.0, "age": 60.0}]
	var old := [{"kind": "vegetube", "x": 0.0, "z": 0.0, "age": 2000.0}]
	check(Flora.life_at(1, 0, old, MOSSY) > 0.99, "no life beside a grown vegetube")
	check(Flora.life_at(30, 0, young, MOSSY) == 0.0, "a young vegetube reaches 30 m")
	check(Flora.life_at(30, 0, old, MOSSY) > 0.0, "a grown vegetube doesn't reach 30 m")
	check(Flora.life_at(200, 0, old, MOSSY) == 0.0, "life 200 m from the only source")


func test_layers_open_in_order_and_life_spreads_at_the_end() -> void:
	check(Flora.layer_open("moss", MOSSY) and not Flora.layer_open("grass", MOSSY), "moss stage layers")
	check(Flora.layer_open("trees", ALIVE), "trees not open on a living planet")
	check(Flora.life_at(900, -700, [], ALIVE) > 0.5, "a breathable planet isn't green everywhere")


func test_sources_are_buildable_machines() -> void:
	for kind: String in Flora.SOURCES:
		check(VoidBuild.PIECES.has(kind) and Terraform.MACHINES.has(kind) and Factory.TERRAFORM_POWER.has(kind), "%s not wired as a machine" % kind)
