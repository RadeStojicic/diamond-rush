extends TestCase
## Undo (Z), restart (R) and the rewind after death (Plan A section 7), through LevelController.

const LEVEL_SCENE := preload("res://scenes/level/level.tscn")
const R := Vector2i(1, 0)
const U := Vector2i(0, -1)

# Hero at (1,2) walks right through vines; (7,1) is a boulder resting on the vine at (7,2).
const CORRIDOR := "#########\n#*.....O#\n#P......#\n#########"


func _make(txt: String) -> LevelController:
	var level: LevelController = LEVEL_SCENE.instantiate()
	Engine.get_main_loop().root.add_child(level)
	level.load_room("room1")
	level.state = LevelLoader.parse("test", txt).state
	return level


func _free(level: LevelController) -> void:
	level.get_parent().remove_child(level)
	level.free()


func _hold(level: LevelController, dir: Vector2i, n: int) -> void:
	for i in n:
		level.run_tick(SimInput.new(dir, dir if i == 0 else Vector2i.ZERO))


func _steps(level: LevelController, dir: Vector2i, steps: int) -> void:
	_hold(level, dir, 1 + (steps - 1) * Consts.STEP_TICKS)
	_hold(level, Vector2i.ZERO, Consts.STEP_TICKS)  # let the last step finish


func test_each_step_makes_one_snapshot_and_turns_make_none() -> void:
	var level := _make(CORRIDOR)
	_steps(level, R, 3)
	assert_eq(level.get_undo_depth(), 3, "three steps")
	_hold(level, Vector2i.DOWN, 2)  # turn to face the wall below: no step
	assert_eq(level.get_undo_depth(), 3, "a turn is not a step")
	_free(level)


func test_undo_restores_position_vines_and_diamonds() -> void:
	var level := _make(CORRIDOR)
	_steps(level, R, 2)
	assert_eq(level.get_hero_cell(), Vector2i(3, 2), "walked")
	assert_eq(level.state.get_terrain(Vector2i(3, 2)), SimTypes.Terrain.NONE, "vines cut")
	var got: Array[Vector2i] = []
	var on_undo := func(cell: Vector2i) -> void: got.append(cell)
	EventBus.undo_performed.connect(on_undo)
	level.undo()
	assert_eq(level.get_hero_cell(), Vector2i(2, 2), "one step back")
	assert_eq(level.state.get_terrain(Vector2i(3, 2)), SimTypes.Terrain.DIRT, "vines back")
	level.undo()
	EventBus.undo_performed.disconnect(on_undo)
	assert_eq(level.get_hero_cell(), Vector2i(1, 2), "start")
	assert_eq(got, [Vector2i(2, 2), Vector2i(1, 2)] as Array[Vector2i], "undo_performed")
	assert_eq(level.state.hero.progress, 0, "restored at rest")

	# Collect the diamond above the start, then undo it.
	_hold(level, U, 1 + SimTypes.HERO_TURN_TICKS)
	assert_eq(level.get_diamonds(), Vector2i(1, 1), "collected")
	level.undo()
	assert_eq(level.get_diamonds(), Vector2i(0, 1), "diamond back")
	assert_eq(level.state.object_at(Vector2i(1, 1)).kind, SimTypes.Kind.DIAMOND, "diamond object back")
	assert_true(not level.state.exit_open, "exit closed again")
	_free(level)


func test_undo_restores_a_pushed_boulder() -> void:
	var level := _make("#######\n#PO---#\n#######")
	_hold(level, R, Consts.PUSH_CHARGE_TICKS)
	assert_eq(level.state.object_at(Vector2i(3, 1)).kind, SimTypes.Kind.BOULDER, "pushed")
	level.undo()
	assert_eq(level.state.object_at(Vector2i(2, 1)).kind, SimTypes.Kind.BOULDER, "boulder back")
	assert_eq(level.get_hero_cell(), Vector2i(1, 1), "hero back")
	_free(level)


func test_snapshots_are_isolated_from_the_live_state() -> void:
	var level := _make(CORRIDOR)
	_steps(level, R, 3)
	level.undo()
	var after_undo := level.get_hero_cell()
	_steps(level, R, 2)  # play on from the restored state
	level.undo()
	level.undo()
	assert_eq(level.get_hero_cell(), after_undo, "older snapshot not changed by later play")
	level.undo()
	level.undo()
	assert_eq(level.get_hero_cell(), Vector2i(1, 2), "back to the start")
	assert_eq(level.state.get_terrain(Vector2i(2, 2)), SimTypes.Terrain.DIRT, "all vines back")
	_free(level)


func test_undo_with_an_empty_stack_does_nothing() -> void:
	var level := _make(CORRIDOR)
	var calls := [0]
	var on_undo := func(_cell: Vector2i) -> void: calls[0] += 1
	EventBus.undo_performed.connect(on_undo)
	level.undo()
	EventBus.undo_performed.disconnect(on_undo)
	assert_eq(calls[0], 0, "no signal")
	assert_eq(level.get_hero_cell(), Vector2i(1, 2), "nothing changed")
	_free(level)


func test_stack_is_capped() -> void:
	var level := _make("#####\n#P--#\n#####")
	for i in LevelController.MAX_UNDO + 20:
		var dir := R if i % 2 == 0 else Vector2i(-1, 0)
		level.state.hero.facing = dir
		_steps(level, dir, 1)
	assert_eq(level.get_undo_depth(), LevelController.MAX_UNDO, "oldest dropped")
	_free(level)


func test_restart_clears_the_stack() -> void:
	var level := _make(CORRIDOR)
	_steps(level, R, 2)
	level.restart_room()
	assert_eq(level.get_undo_depth(), 0, "empty after restart")
	_free(level)


func test_crushed_death_restarts_the_room() -> void:
	var level := _make(CORRIDOR)
	var start: Vector2i = level._initial.hero.cell  # the room as loaded (the helper swaps the map in)
	_steps(level, R, 6)  # ends at (7,2) in the vines under the boulder
	assert_eq(level.get_hero_cell(), Vector2i(7, 2), "under the boulder")
	_hold(level, Vector2i.ZERO, Consts.HOLD_TICKS + 2)
	assert_true(level.state.hero_dead, "crushed after holding")
	assert_eq(level.lives, 0, "a boulder takes every heart")
	level._process(Consts.DEATH_FX_TIME + 0.01)
	assert_true(not level.state.hero_dead, "alive")
	assert_eq(level.get_hero_cell(), start, "back at the start of the room")
	assert_eq(level.get_undo_depth(), 0, "a fresh room")
	assert_eq(level.lives, SimTypes.LIVES, "every heart lost, then full again at the start")
	_free(level)


func test_snake_death_rewinds_three_moves() -> void:
	var level := _make(CORRIDOR)
	_steps(level, R, 5)
	var events: Array[Dictionary] = []
	HeroRules.kill_hero(level.state, "snake", events)
	level._emit(events)
	var got: Array[Vector2i] = []
	var on_rewound := func(cell: Vector2i) -> void: got.append(cell)
	EventBus.rewound.connect(on_rewound)
	level._process(Consts.DEATH_FX_TIME + 0.01)
	EventBus.rewound.disconnect(on_rewound)
	assert_true(not level.state.hero_dead, "alive")
	assert_eq(level.get_hero_cell(), Vector2i(3, 2), "state from before the 3rd step (3 moves back)")
	assert_eq(got, [Vector2i(3, 2)] as Array[Vector2i], "rewound")
	assert_eq(level.get_undo_depth(), 2, "the 3 rewound snapshots are used up")
	_free(level)

func test_death_with_fewer_than_three_moves_goes_to_the_oldest() -> void:
	var level := _make("###\n#O#\n#-#\n#P#\n###")
	level.state.hero.facing = U
	_hold(level, Vector2i.ZERO, 1 + Consts.STEP_TICKS)  # falling boulder crushes the hero
	assert_true(level.state.hero_dead, "dead without any step")
	level._process(Consts.DEATH_FX_TIME + 0.01)
	assert_true(not level.state.hero_dead, "alive")
	assert_eq(level.state.room_id, "room1", "no snapshots: back to the level start")
	_free(level)


func test_undo_is_ignored_while_dead() -> void:
	var level := _make(CORRIDOR)
	_steps(level, R, 6)
	_hold(level, Vector2i.ZERO, Consts.HOLD_TICKS + 2)
	var depth := level.get_undo_depth()
	level.undo()
	assert_eq(level.get_undo_depth(), depth, "no undo during the death effect")
	assert_true(level.state.hero_dead, "still dead until the rewind")
	_free(level)
