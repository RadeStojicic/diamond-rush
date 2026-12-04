extends TestCase


func _grid_math() -> Node:
	return Engine.get_main_loop().root.get_node("GridMath")


func test_clockwise_moves_top_left_to_top_right() -> void:
	assert_eq(_grid_math().rotate_cell(Vector2i(0, 0), true, 12), Vector2i(11, 0))


func test_counter_clockwise_moves_top_left_to_bottom_left() -> void:
	assert_eq(_grid_math().rotate_cell(Vector2i(0, 0), false, 12), Vector2i(0, 11))


func test_four_turns_return_every_cell() -> void:
	var gm := _grid_math()
	for clockwise in [true, false]:
		for y in 12:
			for x in 12:
				var c := Vector2i(x, y)
				var r := c
				for i in 4:
					r = gm.rotate_cell(r, clockwise, 12)
				assert_eq(r, c, "cell %s cw=%s" % [c, clockwise])


func test_cw_then_ccw_is_identity() -> void:
	var gm := _grid_math()
	var c := Vector2i(3, 7)
	assert_eq(gm.rotate_cell(gm.rotate_cell(c, true, 12), false, 12), c)


func test_rotate_in_chamber_stays_inside_chamber() -> void:
	var gm := _grid_math()
	var origin := Vector2i(20, 10)
	var size := 9
	for y in size:
		for x in size:
			var c := origin + Vector2i(x, y)
			var r: Vector2i = gm.rotate_cell_in(c, true, origin, size)
			assert_true(Rect2i(origin, Vector2i(size, size)).has_point(r), "cell %s left the chamber" % c)
	assert_eq(gm.rotate_cell_in(origin, true, origin, size), origin + Vector2i(size - 1, 0))
