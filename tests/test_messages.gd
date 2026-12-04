extends TestCase
## Wall messages: nearby within one cell (diagonals too), signals on walking, undo and restart.

const LEVEL_SCENE := preload("res://scenes/level/level.tscn")

## Corridor under a wall with a message at (3,0); the hero starts at (1,1).
const CORRIDOR := "#######\n#P----#\n#######"
const CORRIDOR_JSON := '{"messages":[{"x":3,"y":0,"id":"m"}]}'


func _state() -> SimState:
	var result := LevelLoader.parse("t", CORRIDOR, CORRIDOR_JSON)
	assert_true(result.ok(), result.error)
	return result.state


func test_nearby_within_one_cell_including_diagonals() -> void:
	var s := _state()
	var expected := { 1: "", 2: "m", 3: "m", 4: "m", 5: "" }
	for x: int in expected:
		s.hero.cell = Vector2i(x, 1)
		assert_eq(MessageRules.nearby(s), expected[x], "hero at x=%d" % x)


func test_sides_win_over_diagonals() -> void:
	var s := _state()
	s.messages[s.index(Vector2i(2, 0))] = "diagonal"
	s.hero.cell = Vector2i(3, 1)
	assert_eq(MessageRules.nearby(s), "m", "the wall straight above wins")


func test_room1_messages_are_on_the_way() -> void:
	var s := LevelLoader.load_level("room1").state
	var reachable: Array[String] = []
	for i in s.messages.size():
		var id := s.messages[i]
		if id.is_empty():
			continue
		for d: Vector2i in MessageRules.NEIGHBOURS:
			var cell := s.cell_at(i) + d
			if s.in_bounds(cell) and s.get_terrain(cell) != SimTypes.Terrain.WALL:
				reachable.append(id)
				break
	reachable.sort()
	assert_eq(reachable, ["r1_msg_boulder", "r1_msg_hero", "r1_msg_start", "r1_msg_stuck"] as Array[String], "every room1 message can be walked up to")


func test_controller_signals_on_walk_undo_and_restart() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room1")
	level.state = _state()
	level._initial = level.state.duplicate_deep()
	var got: Array[String] = []
	var on_near := func(id: String) -> void: got.append("near " + id)
	var on_left := func(id: String) -> void: got.append("left " + id)
	EventBus.message_nearby.connect(on_near)
	EventBus.message_left.connect(on_left)

	for i in 200:
		if level.state.hero.cell == Vector2i(5, 1) and level.state.hero.progress == 0:
			break
		level.run_tick(SimInput.new(Vector2i.RIGHT))
	assert_eq(got, ["near m", "left m"] as Array[String], "walking past the wall")
	assert_eq(level.get_shown_message(), "", "nothing shown at the end")

	got.clear()
	level.undo()
	assert_eq(got, ["near m"] as Array[String], "undo back next to the wall shows it again")
	got.clear()
	level.restart_room()
	assert_eq(got, ["left m"] as Array[String], "restart away from the wall hides it")

	EventBus.message_nearby.disconnect(on_near)
	EventBus.message_left.disconnect(on_left)
	level.get_parent().remove_child(level)
	level.free()
