extends TestCase
## Falling, crushing and the 2 s hold (Plan A block 2.4 and 3.3, proposal section 2).

const R := Vector2i(1, 0)
const BOULDER := SimTypes.Kind.BOULDER


func _state(txt: String) -> SimState:
	var result := LevelLoader.parse("test", txt)
	assert_true(result.ok(), result.error)
	return result.state


func _ticks(s: SimState, n: int, dir: Vector2i = Vector2i.ZERO) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for i in n:
		all.append_array(Sim.tick(s, SimInput.new(dir, dir if i == 0 else Vector2i.ZERO)))
	return all


func _of_type(events: Array[Dictionary], type: String) -> Array[Dictionary]:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type)


func _kind_at(s: SimState, cell: Vector2i) -> int:
	var obj := s.object_at(cell)
	return obj.kind if obj != null else -1


func test_boulder_falls_one_cell_per_step_and_lands_once() -> void:
	var s := _state("####\n#O-#\n#--#\n#--#\n#-P#\n####")
	_ticks(s, 1)
	assert_eq(_kind_at(s, Vector2i(1, 2)), BOULDER, "starts falling on the first tick")
	assert_eq(s.object_at(Vector2i(1, 2)).progress, Consts.STEP_TICKS, "progress")
	_ticks(s, Consts.STEP_TICKS - 1)
	assert_eq(_kind_at(s, Vector2i(1, 2)), BOULDER, "still in the first cell")
	_ticks(s, 1)
	assert_eq(_kind_at(s, Vector2i(1, 3)), BOULDER, "next cell without a pause")
	var events := _ticks(s, 2 * Consts.STEP_TICKS)
	assert_eq(_kind_at(s, Vector2i(1, 4)), BOULDER, "on the floor")
	assert_eq(_of_type(events, "object_landed"), [{ "type": "object_landed", "cell": Vector2i(1, 4), "kind": BOULDER }] as Array[Dictionary], "landed once")
	assert_eq(_of_type(_ticks(s, 20), "object_landed").size(), 0, "no more landing events at rest")


func test_cut_vines_drop_the_boulder_only_after_the_hero_leaves() -> void:
	var s := _state("#####\n#-O-#\n#P.-#\n#####")
	_ticks(s, 1, R)   # hero enters the vines under the boulder
	_ticks(s, 1, R)   # vines cut
	assert_eq(s.get_terrain(Vector2i(2, 2)), SimTypes.Terrain.NONE, "vines gone")
	_ticks(s, Consts.STEP_TICKS - 1, R)  # hero leaves on the last of these ticks
	assert_eq(_kind_at(s, Vector2i(2, 1)), BOULDER, "a resting boulder never falls into the hero")
	assert_eq(s.hero.cell, Vector2i(3, 2), "hero stepped out")
	_ticks(s, 1, R)
	assert_eq(_kind_at(s, Vector2i(2, 2)), BOULDER, "falls into the cell the hero just left")
	assert_true(not s.hero_dead, "hero alive")


func test_standing_under_a_resting_boulder_for_two_seconds_crushes() -> void:
	var s := _state("###\n#O#\n#P#\n###")
	_ticks(s, Consts.HOLD_TICKS - 1)
	assert_true(not s.hero_dead, "alive just before HOLD_TICKS")
	assert_eq(s.hero.hold_ticks, Consts.HOLD_TICKS - 1, "hold counter")
	assert_eq(_kind_at(s, Vector2i(1, 1)), BOULDER, "boulder stays up")
	var events := _ticks(s, 1)
	assert_true(s.hero_dead, "crushed after HOLD_TICKS")
	assert_eq(_of_type(events, "hero_died"), [{ "type": "hero_died", "cause": "crushed" }] as Array[Dictionary], "event")


func test_moving_resets_the_hold_counter() -> void:
	var s := _state("####\n#O-#\n#P-#\n####")
	_ticks(s, 20)
	assert_eq(s.hero.hold_ticks, 20, "counting")
	_ticks(s, 1, R)
	assert_eq(s.hero.hold_ticks, 0, "reset by the step")


func test_falling_boulder_crushes_the_hero() -> void:
	var s := _state("###\n#O#\n#-#\n#P#\n###")
	var events := _ticks(s, 1 + Consts.STEP_TICKS)
	assert_true(s.hero_dead, "dead")
	assert_eq(s.death_cause, "crushed", "cause")
	assert_eq(_of_type(events, "hero_died").size(), 1, "one death event")


func test_the_sim_freezes_after_death() -> void:
	var s := _state("###\n#O#\n#-#\n#P#\n###")
	_ticks(s, 1 + Consts.STEP_TICKS)
	var tick := s.tick
	assert_true(_ticks(s, 10, R).is_empty(), "no events")
	assert_eq(s.tick, tick, "tick counter stopped")


func test_falling_diamond_onto_the_hero_is_collected() -> void:
	var s := _state("###\n#*#\n#-#\n#P#\n###")
	var events := _ticks(s, 1 + Consts.STEP_TICKS)
	assert_true(not s.hero_dead, "alive")
	assert_eq(s.diamonds_collected, 1, "collected")
	assert_eq(_of_type(events, "diamond_collected").size(), 1, "event")
	assert_eq(s.objects.size(), 0, "diamond removed")


func test_resting_diamond_above_the_hero_stays() -> void:
	var s := _state("###\n#*#\n#P#\n###")
	_ticks(s, Consts.HOLD_TICKS * 2)
	assert_true(not s.hero_dead, "a diamond is not held like a boulder")
	assert_eq(_kind_at(s, Vector2i(1, 1)), SimTypes.Kind.DIAMOND, "still there")


func test_exit_is_solid_for_falling_objects() -> void:
	var s := _state("####\n#O-#\n#X-#\n#-P#\n####")
	_ticks(s, 10)
	assert_eq(_kind_at(s, Vector2i(1, 1)), BOULDER, "does not fall onto the exit")


func test_rotation_blocks_do_not_stop_a_fall() -> void:
	var s := _state("####\n#O-#\n#R-#\n#L-#\n#-P#\n####")
	_ticks(s, 1 + 2 * Consts.STEP_TICKS)
	assert_eq(_kind_at(s, Vector2i(1, 4)), BOULDER, "fell through R and L")


func test_a_stack_falls_together() -> void:
	var s := _state("####\n#*-#\n#O-#\n#--#\n#--#\n#-P#\n####")
	_ticks(s, 1)
	assert_eq(_kind_at(s, Vector2i(1, 3)), BOULDER, "lower one moved")
	assert_eq(_kind_at(s, Vector2i(1, 2)), SimTypes.Kind.DIAMOND, "upper one moved in the same tick")
	assert_eq(s.object_id_at(Vector2i(1, 1)), -1, "no gap")


func test_room1_is_at_rest_when_loaded() -> void:
	var s := LevelLoader.load_level("room1").state
	# A boulder resting on a snake drops once the snake crawls away (the guide map has one).
	var on_snake: Array[int] = []
	for obj: SimObject in s.objects.values():
		var below := s.object_at(obj.cell + SimTypes.DOWN)
		if below != null and below.kind == SimTypes.Kind.SNAKE:
			on_snake.append(obj.id)
	var before := _resting_cells(s, on_snake)
	var events := _ticks(s, 30)
	assert_eq(_resting_cells(s, on_snake), before, "no boulder/fragment moves without the player (snakes patrol)")
	var others := events.filter(func(e: Dictionary) -> bool: return e["type"] != "object_landed")
	assert_true(others.is_empty(), "no other events: %s" % [others])


func _resting_cells(s: SimState, skip: Array[int] = []) -> Dictionary:
	var cells := {}
	for obj: SimObject in s.objects.values():
		if obj.kind != SimTypes.Kind.SNAKE and not skip.has(obj.id):
			cells[obj.id] = obj.cell
	return cells
