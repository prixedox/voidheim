extends TestCase


func test_labels_never_overlap() -> void:
	# v14 Z1: a cluster of dots close together: their placed labels never lie over each other.
	var anchors: Array[Vector2] = []
	var sizes: Array[Vector2] = []
	var order: Array[int] = []
	for i in 12:
		anchors.append(Vector2(300 + (i % 4) * 9, 300 + (i / 4) * 7))
		sizes.append(Vector2(80, 16))
		order.append(i)
	var at := MapLabels.place(anchors, sizes, order)
	var boxes: Array[Rect2] = []
	for i in at.size():
		if at[i] != null:
			var box := MapLabels.rect(at[i], sizes[i])
			check(not boxes.any(func(b: Rect2) -> bool: return b.intersects(box)), "label %d lies over another" % i)
			boxes.append(box)
	check(boxes.size() >= 3, "only %d of 12 crowded labels kept" % boxes.size())


func test_the_most_important_goes_right_of_its_dot() -> void:
	var anchors: Array[Vector2] = [Vector2(100, 100), Vector2(104, 100)]
	var sizes: Array[Vector2] = [Vector2(60, 16), Vector2(40, 16)]
	var at := MapLabels.place(anchors, sizes, [1, 0] as Array[int])
	check(at[1] == Vector2(104 + MapLabels.GAP, 105), "the first placed didn't take the right of its dot: %s" % [at[1]])
	check(at[0] != null and at[0] != Vector2(100 + MapLabels.GAP, 105), "the second wasn't moved off the first")


func test_no_label_no_place() -> void:
	var anchors: Array[Vector2] = [Vector2(10, 10)]
	var sizes: Array[Vector2] = [Vector2.ZERO]
	check(MapLabels.place(anchors, sizes, [0] as Array[int])[0] == null, "a dot with no label got one")
