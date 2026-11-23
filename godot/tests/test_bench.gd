extends TestCase

const Bench := preload("res://tools/bench.gd")


func test_p95_is_the_slow_tail() -> void:
	var frames := PackedFloat32Array()
	for i in 100:
		frames.append(float(i + 1))
	check(Bench.p95(frames) == 95.0, "p95 of 1..100 is %s" % Bench.p95(frames))
	check(Bench.p95(PackedFloat32Array([16.0])) == 16.0, "p95 of one frame is %s" % Bench.p95(PackedFloat32Array([16.0])))
	var spiky := PackedFloat32Array()
	for i in 90:
		spiky.append(10.0)
	for i in 10:
		spiky.append(50.0)
	check(Bench.p95(spiky) == 50.0, "p95 misses the 10%% stutter: %s" % Bench.p95(spiky))
