extends TestCase
## Diamonds, exit and level completion (Plan A block 2.2-2.3).

const R := Vector2i(1, 0)


func _state(txt: String) -> SimState:
	var result := LevelLoader.parse("test", txt)
	assert_true(result.ok(), result.error)
	return result.state


func _walk_right(s: SimState, ticks: int) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for i in ticks:
		all.append_array(Sim.tick(s, SimInput.new(R, R if i == 0 else Vector2i.ZERO)))
	return all


func _of_type(events: Array[Dictionary], type: String) -> Array[Dictionary]:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type)


func test_entering_a_diamond_collects_it() -> void:
	var s := _state("######\n#P**X#\n######")
	var events := _walk_right(s, 1)
	assert_eq(s.hero.cell, Vector2i(2, 1), "hero entered the diamond cell")
	assert_eq(s.object_id_at(Vector2i(2, 1)), -1, "diamond removed")
	assert_eq(s.diamonds_collected, 1, "counted")
	assert_eq(_of_type(events, "diamond_collected"),
		[{ "type": "diamond_collected", "cell": Vector2i(2, 1), "collected": 1, "total": 2 }] as Array[Dictionary], "event")
	assert_true(not s.exit_open, "exit still closed")


func test_last_diamond_opens_every_exit() -> void:
	var s := _state("#######\n#P**-X#\n#X----#\n#######")
	var events := _walk_right(s, 1 + Consts.STEP_TICKS)
	assert_eq(s.diamonds_collected, 2, "both collected")
	assert_true(s.exit_open, "exit open")
	var opened := _of_type(events, "exit_opened")
	assert_eq(opened.size(), 2, "one event per exit tile")
	assert_eq(opened[0]["cell"], Vector2i(5, 1), "first exit")
	assert_eq(opened[1]["cell"], Vector2i(1, 2), "second exit")
	assert_eq(_of_type(_walk_right(s, 20), "exit_opened").size(), 0, "opened only once")


func test_closed_exit_blocks_the_hero() -> void:
	var s := _state("######\n#PX-*#\n######")
	_walk_right(s, 20)
	assert_eq(s.hero.cell, Vector2i(1, 1), "cannot enter a closed exit")
	assert_true(not s.completed, "not completed")


func test_finishing_a_step_on_the_open_exit_completes_the_level() -> void:
	var s := _state("#####\n#P*X#\n#####")
	var events := _walk_right(s, 1 + Consts.STEP_TICKS)  # collect, then step onto the exit
	assert_eq(s.hero.cell, Vector2i(3, 1), "on the exit")
	assert_true(not s.completed, "not before the step is finished")
	assert_eq(_of_type(events, "room_completed").size(), 0, "no event yet")
	events = _walk_right(s, Consts.STEP_TICKS)
	assert_true(s.completed, "completed")
	assert_eq(_of_type(events, "room_completed").size(), 1, "room_completed once")


func test_hero_takes_no_input_after_completion() -> void:
	var s := _state("######\n#P*X-#\n######")
	_walk_right(s, 1 + 2 * Consts.STEP_TICKS)
	assert_true(s.completed, "completed")
	var events := _walk_right(s, 20)
	assert_eq(s.hero.cell, Vector2i(3, 1), "stays on the exit")
	assert_true(events.is_empty(), "no more events")


func test_level_without_diamonds_starts_with_the_exit_open() -> void:
	var s := _state("#####\n#P-X#\n#####")
	assert_true(s.exit_open, "nothing to collect")
	_walk_right(s, 1 + 2 * Consts.STEP_TICKS)
	assert_true(s.completed, "can finish right away")


func test_duplicate_keeps_completion() -> void:
	var s := _state("#####\n#P-X#\n#####")
	s.completed = true
	assert_true(s.duplicate_deep().completed, "copied")
