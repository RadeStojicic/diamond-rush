extends TestCase
## Debug shortcuts (debug builds): Ctrl+1/2/3 jump to a room, Ctrl+Right / Left to the next / previous
## checkpoint, Ctrl+G every fragment and the key; debug_level.tscn can start in any room / checkpoint.

const LEVEL_SCENE := preload("res://scenes/level/level.tscn")


func test_ctrl_number_jumps_to_that_room_ready_to_play() -> void:
	var level := _level()
	level.set_input_enabled(false)  # like behind B's title menu
	var loaded: Array[String] = []
	var on_loaded := func(id: String) -> void: loaded.append(id)
	EventBus.room_loaded.connect(on_loaded)
	_press(level, KEY_3)
	EventBus.room_loaded.disconnect(on_loaded)
	assert_eq(level.room_id, "room3", "room 3")
	assert_eq(loaded, ["room3"] as Array[String], "the HUD and music hear about it")
	assert_true(not level.is_intro_playing(), "no camera intro")
	assert_true(level._input_enabled, "playable at once")
	_press(level, KEY_1)
	assert_eq(level.room_id, "room1", "back to room 1")
	_free(level)


func test_ctrl_arrows_walk_through_the_checkpoints() -> void:
	var level := _level()
	level.debug_jump_to_room("room3")
	var cps := level.state.checkpoints
	_press(level, KEY_RIGHT)
	assert_eq(level.state.hero.cell, cps[0], "first checkpoint")
	assert_eq(level.state.checkpoint, 0, "and it is the current one")
	_press(level, KEY_RIGHT)
	assert_eq(level.state.hero.cell, cps[1], "second")
	_press(level, KEY_LEFT)
	_press(level, KEY_LEFT)
	assert_eq(level.state.hero.cell, cps[cps.size() - 1], "wraps round to the last")
	_free(level)


func test_ctrl_g_gives_every_fragment_and_the_key() -> void:
	var level := _level()
	level.debug_jump_to_room("room1")
	assert_true(not level.state.exit_open, "gate closed")
	_press(level, KEY_G)
	assert_eq(level.get_diamonds(), Vector2i(level.state.needed(), level.state.needed()), "all fragments")
	assert_true(level.has_key(), "the key diamond")
	assert_true(level.state.exit_open, "the gate opens")
	_free(level)


func test_a_debug_start_on_a_checkpoint() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	level.use_builtin_dialog = false
	level.autoload_room = "room2"
	level.start_checkpoint = 1
	Engine.get_main_loop().root.add_child(level)
	assert_eq(level.room_id, "room2", "room 2")
	assert_eq(level.state.hero.cell, level.state.checkpoints[1], "on its second checkpoint")
	_free(level)


# ---- helpers ----

func _level() -> LevelController:
	var level: LevelController = LEVEL_SCENE.instantiate()
	level.use_builtin_dialog = false
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room1")
	level.skip_intro()
	return level


func _press(level: LevelController, key: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.ctrl_pressed = true
	e.pressed = true
	level._unhandled_input(e)


func _free(level: LevelController) -> void:
	level.get_parent().remove_child(level)
	level.free()
