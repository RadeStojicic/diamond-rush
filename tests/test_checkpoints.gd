extends TestCase
## Checkpoints: level JSON "checkpoints", CheckpointRules (the one touched last is current), and the
## controller starting the hero there with full hearts after losing every heart.

const LEVEL_SCENE := preload("res://scenes/level/level.tscn")


func test_rooms_have_checkpoints_on_open_floor() -> void:
	for room in ["room1", "room2"]:
		var result := LevelLoader.load_level(room)
		assert_true(result.ok(), result.error)
		assert_eq(result.state.checkpoints.size(), 2, "%s: two checkpoints" % room)
		assert_eq(result.state.checkpoint, -1, "%s: none reached at the start" % room)


func test_a_checkpoint_on_a_wall_is_an_error() -> void:
	var result := LevelLoader.parse("test", "#####\n#P--#\n#####", '{ "checkpoints": [{ "x": 0, "y": 1 }] }')
	assert_true(not result.ok(), "rejected")
	assert_true(result.error.contains("not open floor"), result.error)


func test_stepping_on_a_checkpoint_makes_it_current() -> void:
	var s := _parse("#######\n#P-C-C#\n#######")
	var events := _walk(s, Vector2i.RIGHT, 2)
	assert_true(events.has({ "type": "checkpoint_reached", "cell": Vector2i(3, 1), "index": 0 }), "reached")
	assert_eq(s.checkpoint, 0, "current")
	events = _walk(s, Vector2i.RIGHT, 2)
	assert_eq(s.checkpoint, 1, "the next one takes over")
	events = _walk(s, Vector2i.LEFT, 2)
	assert_eq(s.checkpoint, 0, "going back makes the first one current again")
	events = _walk(s, Vector2i.ZERO, 1)
	assert_true(not _types(events).has("checkpoint_reached"), "standing on it: no repeat")


func test_walking_straight_over_a_checkpoint_counts() -> void:
	var s := _parse("########
#P-C---#
########")
	var events: Array[Dictionary] = []
	var passed_at := -1
	for i in 4 * Consts.STEP_TICKS:  # key held the whole time: he never stops on (3,1)
		events.append_array(Sim.tick(s, SimInput.new(Vector2i.RIGHT)))
		if s.hero.cell == Vector2i(3, 1):
			assert_true(s.hero.progress > 0 or passed_at < 0, "never standing still on it")
		elif s.hero.cell.x > 3:
			passed_at = i
	assert_true(s.hero.cell.x >= 5, "walked on past it, now at %s" % s.hero.cell)
	assert_true(events.has({ "type": "checkpoint_reached", "cell": Vector2i(3, 1), "index": 0 }), "reached anyway")
	assert_eq(s.checkpoint, 0, "current")
	assert_eq(_types(events).count("checkpoint_reached"), 1, "once")


func test_passing_a_checkpoint_shows_the_card_and_saves_him_standing_on_it() -> void:
	var level := _make_level("room2")
	level.state.hero.cell = Vector2i(10, 22)
	for i in 3 * Consts.STEP_TICKS:  # key held over (12,22)
		level.run_tick(SimInput.new(Vector2i.RIGHT))
	assert_eq(level.state.checkpoint, 0, "checkpoint (12,22) reached on the way")
	assert_true(level.is_checkpoint_card_shown(), "CHECKPOINT card on screen")
	level.lives = 1
	level._start_again()
	assert_eq(level.state.hero.cell, Vector2i(12, 22), "back on the checkpoint")
	assert_eq(level.state.hero.progress, 0, "standing, not mid-step")
	_free_level(level)


func test_losing_every_heart_starts_again_at_the_checkpoint() -> void:
	var level := _make_level("room2")
	var s := level.state
	s.hero.cell = Vector2i(11, 22)
	_walk_level(level, Vector2i.RIGHT)
	assert_eq(level.state.checkpoint, 0, "checkpoint (12,22) reached")
	var fragments := level.state.diamonds_collected
	_walk_level(level, Vector2i.RIGHT)
	_walk_level(level, Vector2i.RIGHT)
	assert_eq(level.state.hero.cell, Vector2i(14, 22), "walked on")
	level.lives = 1
	level._start_again()
	assert_eq(level.state.hero.cell, Vector2i(12, 22), "back on the checkpoint")
	assert_eq(level.lives, SimTypes.LIVES, "full hearts")
	assert_eq(level.state.diamonds_collected, fragments, "the room as it was at the checkpoint")
	assert_eq(level.state.checkpoint, 0, "still the current checkpoint")
	level._start_again()
	assert_eq(level.state.hero.cell, Vector2i(12, 22), "and again, as often as needed")
	_free_level(level)


func test_without_a_checkpoint_game_over_restarts_the_room() -> void:
	var level := _make_level("room2")
	var start := level.state.hero.cell
	level.state.hero.cell = Vector2i(11, 22)
	level._start_again()
	assert_eq(level.state.hero.cell, start, "the start of the room")
	_free_level(level)


func test_restart_key_forgets_the_checkpoint() -> void:
	var level := _make_level("room2")
	var start := level.state.hero.cell
	level.state.hero.cell = Vector2i(11, 22)
	_walk_level(level, Vector2i.RIGHT)
	level.restart_room()
	level._start_again()
	assert_eq(level.state.hero.cell, start, "R starts the whole room again, checkpoint included")
	_free_level(level)


func test_the_current_checkpoint_is_drawn_active() -> void:
	var level := _make_level("room2")
	var renderer: LevelRenderer = level.get_node("World")
	assert_eq(renderer.checkpoint_frame_name(Vector2i(12, 22)), "inactive", "not reached yet")
	level.state.hero.cell = Vector2i(11, 22)
	_walk_level(level, Vector2i.RIGHT)
	renderer.draw(level.state, 0.0)
	assert_eq(renderer.checkpoint_frame_name(Vector2i(12, 22)), "active", "lit")
	assert_eq(renderer.checkpoint_frame_name(Vector2i(26, 14)), "inactive", "the other one stays dark")
	_free_level(level)


# ---- helpers ----

func _parse(txt: String) -> SimState:
	# 'C' marks a checkpoint in these small maps; the level format puts them in the JSON
	var cells: Array = []
	var rows := txt.split("\n")
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "C":
				cells.append({ "x": x, "y": y })
	var result := LevelLoader.parse("test", txt.replace("C", "-"), JSON.stringify({ "checkpoints": cells }))
	assert_true(result.ok(), result.error)
	return result.state


func _walk(s: SimState, dir: Vector2i, cells: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for i in cells * Consts.STEP_TICKS + 1:
		events.append_array(Sim.tick(s, SimInput.new(dir if i < cells * Consts.STEP_TICKS - 1 else Vector2i.ZERO)))
	return events


func _types(events: Array[Dictionary]) -> Array[String]:
	var types: Array[String] = []
	for e in events:
		types.append(e["type"])
	return types


func _make_level(room: String) -> LevelController:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room(room)
	level.skip_intro()
	return level


func _walk_level(level: LevelController, dir: Vector2i) -> void:
	level.run_tick(SimInput.new(dir, dir))
	for i in Consts.STEP_TICKS:
		level.run_tick(SimInput.new())


func _free_level(level: LevelController) -> void:
	level.get_parent().remove_child(level)
	level.free()
