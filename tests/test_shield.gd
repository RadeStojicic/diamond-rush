extends TestCase
## The shield round the hearts (a heart chest found with every heart full): the 4th life. A boulder
## that would crush the hero shatters on it instead (HeroRules.shield_blocks, shield_saved).

const LEVEL_SCENE := preload("res://scenes/level/level.tscn")


func _state(txt: String) -> SimState:
	var result := LevelLoader.parse("test", txt)
	assert_true(result.ok(), result.error)
	return result.state


func _ticks(s: SimState, n: int) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for i in n:
		all.append_array(Sim.tick(s, SimInput.new()))
	return all


func _of_type(events: Array[Dictionary], type: String) -> Array[Dictionary]:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type)


func test_a_falling_boulder_shatters_on_the_shield() -> void:
	var s := _state("###\n#O#\n#-#\n#P#\n###")
	s.shield = true
	var events := _ticks(s, 1 + Consts.STEP_TICKS)
	assert_true(not s.hero_dead, "alive")
	assert_true(not s.shield, "the shield is gone")
	assert_eq(s.objects.size(), 0, "the boulder is gone")
	var saved := _of_type(events, "shield_saved")
	assert_eq(saved.size(), 1, "shield_saved once")
	if saved.size() == 1:
		assert_eq(saved[0]["cell"], Vector2i(1, 2), "where the boulder broke")
		assert_eq(saved[0]["hero"], Vector2i(1, 3), "the hero's cell")
	assert_eq(_of_type(events, "hero_died").size(), 0, "no death")


func test_the_shield_only_takes_one_boulder() -> void:
	var s := _state("###\n#O#\n#O#\n#-#\n#P#\n###")
	s.shield = true
	_ticks(s, 1 + Consts.STEP_TICKS)
	assert_true(not s.hero_dead, "the first one shatters")
	_ticks(s, 3 * Consts.STEP_TICKS)
	assert_true(s.hero_dead, "the second one crushes")
	assert_eq(s.death_cause, "crushed", "cause")


func test_holding_a_boulder_too_long_shatters_it_on_the_shield() -> void:
	var s := _state("###\n#O#\n#P#\n###")
	s.shield = true
	var events := _ticks(s, Consts.HOLD_TICKS)
	assert_true(not s.hero_dead, "alive after HOLD_TICKS")
	assert_eq(_of_type(events, "shield_saved").size(), 1, "the shield took it")
	assert_eq(s.object_at(Vector2i(1, 1)), null, "the boulder is gone")
	assert_eq(s.hero.hold_ticks, 0, "nothing held any more")


func test_without_the_shield_a_boulder_still_crushes() -> void:
	var s := _state("###\n#O#\n#-#\n#P#\n###")
	_ticks(s, 1 + Consts.STEP_TICKS)
	assert_true(s.hero_dead, "dead")


func test_the_controller_keeps_the_hearts_when_the_shield_saves_him() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room1")
	level.skip_intro()
	level.state = _state("###\n#O#\n#-#\n#P#\n###")
	level.get_node("World").rebuild(level.state)
	level.lives = LevelController.MAX_LIVES
	for i in 1 + Consts.STEP_TICKS:
		level.run_tick(SimInput.new())
	assert_true(not level.state.hero_dead, "alive")
	assert_eq(level.lives, SimTypes.LIVES, "the shield is gone, three hearts stay")
	level.get_parent().remove_child(level)
	level.free()


func test_the_controller_has_no_shield_with_three_hearts() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room1")
	level.skip_intro()
	level.state = _state("###\n#O#\n#-#\n#P#\n###")
	level.get_node("World").rebuild(level.state)
	level.lives = SimTypes.LIVES
	for i in 1 + Consts.STEP_TICKS:
		level.run_tick(SimInput.new())
	assert_true(level.state.hero_dead, "crushed")
	level.get_parent().remove_child(level)
	level.free()
