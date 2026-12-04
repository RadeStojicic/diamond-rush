extends TestCase
## Ice block (Plan A 5.2) and big diamond (Plan A 5.3).

const LEVEL_SCENE := preload("res://scenes/level/level.tscn")

## A boulder two cells above a 2×2 ice block; the hero stands aside.
const ICE_DROP := "####\n#O-#\n#--#\n#II#\n#II#\n#--#\n#-P#\n####"


func _state(txt: String) -> SimState:
	var result := LevelLoader.parse("t", txt)
	assert_true(result.ok(), result.error)
	return result.state


func _run(s: SimState, ticks: int, input := SimInput.new()) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for i in ticks:
		events.append_array(Sim.tick(s, input))
	return events


static func _of_type(events: Array[Dictionary], type: String) -> Array[Dictionary]:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type)


func test_falling_boulder_shatters_the_ice_and_keeps_falling() -> void:
	var s := _state(ICE_DROP)
	var boulder := s.object_at(Vector2i(1, 1))
	var events := _run(s, 8 * Consts.STEP_TICKS)
	var broken := _of_type(events, "ice_broken")
	assert_eq(broken.size(), 1, "ice_broken once")
	if broken.size() == 1:
		assert_eq(broken[0]["cell"], Vector2i(1, 3), "top-left cell of the ice")
	assert_eq(s.count_objects(SimTypes.Kind.ICE), 0, "ice gone")
	for c: Vector2i in [Vector2i(2, 3), Vector2i(1, 4), Vector2i(2, 4)]:
		assert_eq(s.object_id_at(c), -1, "ice cell %s free" % c)
	assert_eq(boulder.cell, Vector2i(1, 6), "boulder fell through to the floor")
	assert_true(not s.hero_dead, "hero alive")


func test_resting_boulder_and_diamonds_do_not_break_ice() -> void:
	var resting := _state("####\n#O-#\n#II#\n#II#\n#P-#\n####")
	_run(resting, 40)
	assert_eq(resting.count_objects(SimTypes.Kind.ICE), 1, "a boulder resting on the ice from the start")
	var diamond := _state(ICE_DROP.replace("O", "*"))
	var events := _run(diamond, 40)
	assert_eq(diamond.count_objects(SimTypes.Kind.ICE), 1, "a falling diamond only lands on it")
	assert_eq(_of_type(events, "ice_broken").size(), 0, "no ice_broken")
	var rolled := SimObject.new(0, SimTypes.Kind.BOULDER)
	rolled.fall_count = 1
	rolled.dir = Vector2i.RIGHT
	assert_true(not GravityRules.breaks_ice(rolled), "a boulder that only rolled sideways onto it")


func test_ice_blocks_the_hero() -> void:
	var s := _state("#####\n#PII#\n#-II#\n#####")
	assert_true(not HeroRules.can_enter(s, Vector2i(2, 1)), "ice is solid for the hero")
	_run(s, 20, SimInput.new(Vector2i.RIGHT))
	assert_eq(s.hero.cell, Vector2i(1, 1), "hero did not walk into the ice")


func test_ice_comes_back_with_undo_and_signals() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room1")
	level.state = _state(ICE_DROP)
	var before := level.state.duplicate_deep()
	var got: Array[Vector2i] = []
	var on_broken := func(cell: Vector2i) -> void: got.append(cell)
	EventBus.ice_broken.connect(on_broken)
	for i in 8 * Consts.STEP_TICKS:
		level.run_tick(SimInput.new())
	EventBus.ice_broken.disconnect(on_broken)
	assert_eq(got, [Vector2i(1, 3)] as Array[Vector2i], "ice_broken(origin)")
	assert_true(not level.is_ice_intact(), "is_ice_intact() false after breaking")
	level._restore(before)
	assert_true(level.is_ice_intact(), "a snapshot from before brings the ice back")
	level.get_parent().remove_child(level)
	level.free()


func test_big_diamond_blocks_until_every_diamond_is_collected() -> void:
	var s := _state("######\n#P-D*#\n######")
	assert_true(not HeroRules.can_enter(s, Vector2i(3, 1)), "blocks while a diamond is left")
	_run(s, 20, SimInput.new(Vector2i.RIGHT))
	assert_eq(s.hero.cell, Vector2i(2, 1), "hero stops in front of it")
	assert_true(not s.completed, "not finished")
	s.diamonds_collected = s.diamonds_total
	var events := _run(s, 2 * Consts.STEP_TICKS, SimInput.new(Vector2i.RIGHT))
	assert_eq(_of_type(events, "final_diamond_touched").size(), 1, "final_diamond_touched once")
	assert_eq(s.hero.cell, Vector2i(3, 1), "hero on the big diamond")
	assert_true(s.completed, "the game is finished: no more steps")
	_run(s, 20, SimInput.new(Vector2i.RIGHT))
	assert_eq(s.hero.cell, Vector2i(3, 1), "no input afterwards")


func test_big_diamond_never_falls() -> void:
	var s := _state("#####\n#-D-#\n#---#\n#-P-#\n#####")
	_run(s, 40)
	assert_eq(s.object_at(Vector2i(2, 1)).kind, SimTypes.Kind.BIG_DIAMOND, "still in place")
	assert_true(not s.hero_dead, "hero alive")


func test_controller_ends_the_game_on_the_big_diamond() -> void:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room1")
	level.state = _state("#####\n#P*D#\n#####")
	var count := [0]
	var on_final := func() -> void: count[0] += 1
	EventBus.final_diamond_touched.connect(on_final)
	for i in 3 * Consts.STEP_TICKS:
		level.run_tick(SimInput.new(Vector2i.RIGHT))
	EventBus.final_diamond_touched.disconnect(on_final)
	assert_eq(count[0], 1, "final_diamond_touched emitted once")
	assert_true(not level.is_input_enabled(), "input switched off for the ending")
	var renderer: LevelRenderer = level.get_node("World")
	renderer.draw(level.state, 0.0)
	var big := level.state.object_at(Vector2i(3, 1))
	var sprite := level.get_node("World/Objects/Obj%d" % big.id) as Sprite2D
	assert_eq(sprite.texture.get_size() * sprite.scale, Vector2(2, 2) * Consts.TILE, "drawn 2x2 cells large")
	assert_eq(sprite.position, Vector2(3, 1) * Consts.TILE + LevelRenderer.BIG_DIAMOND_OFFSET + Vector2.ONE * Consts.TILE, "centred over its cell, resting on it")
	level.get_parent().remove_child(level)
	level.free()
