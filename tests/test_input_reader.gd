extends TestCase

const R := Vector2i(1, 0)
const U := Vector2i(0, -1)


func test_last_pressed_held_key_wins() -> void:
	var reader := InputReader.new()
	reader.press(R)
	reader.press(U)
	assert_eq(reader.read().dir, U, "up pressed last")
	reader.release(U)
	assert_eq(reader.read().dir, R, "back to right while it is still held")
	reader.release(R)
	assert_eq(reader.read().dir, Vector2i.ZERO, "nothing held")


func test_a_tap_between_ticks_is_reported_once() -> void:
	var reader := InputReader.new()
	reader.press(R)
	reader.release(R)
	var first := reader.read()
	assert_eq(first.dir, Vector2i.ZERO, "not held any more")
	assert_eq(first.pressed, R, "but the tap is reported")
	assert_eq(reader.read().pressed, Vector2i.ZERO, "only once")


func test_action_events_are_translated() -> void:
	var reader := InputReader.new()
	var down := InputEventAction.new()
	down.action = &"move_up"
	down.pressed = true
	assert_true(reader.handle_event(down), "direction event handled")
	assert_eq(reader.read().dir, U, "up held")
	var up := InputEventAction.new()
	up.action = &"move_up"
	up.pressed = false
	reader.handle_event(up)
	assert_eq(reader.read().dir, Vector2i.ZERO, "released")
	var other := InputEventAction.new()
	other.action = &"undo"
	other.pressed = true
	assert_true(not reader.handle_event(other), "other actions are not consumed")


func test_drop_released_forgets_missed_releases() -> void:
	var reader := InputReader.new()
	reader.press(R)
	reader.press(U)
	reader.drop_released(func(action: StringName) -> bool: return action == &"move_right")
	assert_eq(reader.read().dir, R, "up was released while we were not listening")


func test_clear() -> void:
	var reader := InputReader.new()
	reader.press(R)
	reader.clear()
	var input := reader.read()
	assert_eq(input.dir, Vector2i.ZERO, "held cleared")
	assert_eq(input.pressed, Vector2i.ZERO, "tap cleared")
