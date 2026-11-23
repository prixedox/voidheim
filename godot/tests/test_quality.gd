extends TestCase


func test_every_preset_sets_every_switch() -> void:
	var keys: Array = Quality.PRESETS.high.keys()
	keys.sort()
	for name: String in Quality.ORDER:
		var own: Array = Quality.PRESETS[name].keys()
		own.sort()
		check(own == keys, "%s sets %s, high sets %s" % [name, own, keys])


func test_low_drops_the_ground_detail_for_the_uhd_620() -> void:
	check(not Quality.PRESETS.low.ground_detail, "low keeps the terrain's close-up layers")
	check(Quality.PRESETS.medium.ground_detail and Quality.PRESETS.high.ground_detail, "medium or high lose the terrain detail")
