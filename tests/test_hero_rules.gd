extends TestCase
## Hero movement rules, tick by tick (Plan A block 1.4 and 2.1).

const R := Vector2i(1, 0)
const L := Vector2i(-1, 0)
const U := Vector2i(0, -1)
const D := Vector2i(0, 1)
const NONE := Vector2i.ZERO

# Hero starts at (2,2) facing right.
const OPEN := "###########\n#---------#\n#-P-------#\n#---------#\n###########"


func _state(txt: String = OPEN) -> SimState:
	var result := LevelLoader.parse("test", txt)
	assert_true(result.ok(), result.error)
	return result.state


## Presses `dir` (edge on the first tick) and holds it for `ticks` ticks. Returns all events.
func _hold(s: SimState, dir: Vector2i, ticks: int, first_is_press: bool = true) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for i in ticks:
		var pressed := dir if (i == 0 and first_is_press) else NONE
		all.append_array(Sim.tick(s, SimInput.new(dir, pressed)))
	return all


func _idle(s: SimState, ticks: int) -> Array[Dictionary]:
	return _hold(s, NONE, ticks, false)


func _count(events: Array[Dictionary], type: String) -> int:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type).size()


func test_holding_the_facing_direction_steps_at_once() -> void:
	var s := _state()
	var events := _hold(s, R, 1)
	assert_eq(s.hero.cell, Vector2i(3, 2), "cell changes at the start of the step")
	assert_eq(s.hero.progress, Consts.STEP_TICKS, "progress")
	assert_eq(events, [{ "type": "hero_moved", "from": Vector2i(2, 2), "to": Vector2i(3, 2) }] as Array[Dictionary], "events")


func test_holding_walks_without_a_pause() -> void:
	var s := _state()
	var events := _hold(s, R, 1 + 2 * Consts.STEP_TICKS)
	assert_eq(_count(events, "hero_moved"), 3, "a new step every STEP_TICKS ticks")
	assert_eq(s.hero.cell, Vector2i(5, 2), "three cells")
	assert_true(s.hero.progress > 0, "still moving, no idle tick between steps")


func test_new_direction_from_rest_turns_in_place_first() -> void:
	var s := _state()
	var events := _hold(s, L, SimTypes.HERO_TURN_TICKS)
	assert_eq(events, [{ "type": "hero_turned", "dir": L }] as Array[Dictionary], "only a turn")
	assert_eq(s.hero.facing, L, "facing")
	assert_eq(s.hero.cell, Vector2i(2, 2), "did not move while turning")
	_hold(s, L, 1, false)
	assert_eq(s.hero.cell, Vector2i(1, 2), "walks once the turn is done")


func test_changing_direction_while_walking_is_immediate() -> void:
	var s := _state()
	_hold(s, R, Consts.STEP_TICKS)  # first step still has one tick to go
	var events := _hold(s, D, 1)    # the step finishes on this tick
	assert_eq(s.hero.cell, Vector2i(3, 3), "stepped down without a turn delay")
	assert_eq(_count(events, "hero_turned"), 1, "turn event")
	assert_eq(_count(events, "hero_moved"), 1, "move event")


func test_tap_while_idle_only_turns() -> void:
	var s := _state()
	Sim.tick(s, SimInput.new(NONE, L))
	_idle(s, 10)
	assert_eq(s.hero.facing, L, "turned")
	assert_eq(s.hero.cell, Vector2i(2, 2), "no step")


func test_tap_in_the_facing_direction_steps_once() -> void:
	var s := _state()
	Sim.tick(s, SimInput.new(NONE, R))
	_idle(s, 10)
	assert_eq(s.hero.cell, Vector2i(3, 2), "exactly one step")


func test_one_move_pressed_while_walking_is_buffered() -> void:
	var s := _state()
	_hold(s, R, 1)                        # step right starts
	Sim.tick(s, SimInput.new(R, U))       # tap up while still holding right
	_hold(s, R, 2, false)
	assert_eq(s.hero.cell, Vector2i(3, 2), "the buffered move waits for the step to end")
	_hold(s, R, 1, false)
	assert_eq(s.hero.cell, Vector2i(3, 1), "buffered up wins once")
	_hold(s, R, Consts.STEP_TICKS, false)
	assert_eq(s.hero.cell, Vector2i(4, 1), "then the held key again")


func test_only_the_last_buffered_move_is_kept() -> void:
	var s := _state()
	_hold(s, R, 1)
	Sim.tick(s, SimInput.new(NONE, U))
	Sim.tick(s, SimInput.new(NONE, D))
	_idle(s, 10)
	assert_eq(s.hero.cell, Vector2i(3, 3), "one buffered move: the last one")


func test_walls_block_and_the_hero_only_turns() -> void:
	var s := _state("#####\n#P--#\n#####")
	var events := _hold(s, U, 10)
	assert_eq(s.hero.cell, Vector2i(1, 1), "no step into the wall")
	assert_eq(s.hero.facing, U, "faces the wall")
	assert_eq(_count(events, "hero_moved"), 0, "no move events")
	_hold(s, L, 10)
	assert_eq(s.hero.cell, Vector2i(1, 1), "left wall blocks too")


func test_objects_block() -> void:
	# boulders are pushed (test_pushing.gd); D blocks only while diamonds are left (test_ice_and_big_diamond.gd)
	for ch in ["E", "D"]:
		var s := _state("######\n#P%s-*#\n######" % ch)
		_hold(s, R, 10)
		assert_eq(s.hero.cell, Vector2i(1, 1), "'%s' blocks" % ch)


func test_rotation_blocks_do_not_block() -> void:
	var s := _state("######\n#PRL-#\n######")
	_hold(s, R, 1 + 2 * Consts.STEP_TICKS)
	assert_eq(s.hero.cell, Vector2i(4, 1), "walks over R and L")


func test_vines_disappear_one_tick_after_entering() -> void:
	var s := _state("#####\n#P..#\n#####")
	var events := _hold(s, R, 1)
	assert_eq(s.hero.cell, Vector2i(2, 1), "entered the vines")
	assert_eq(s.get_terrain(Vector2i(2, 1)), SimTypes.Terrain.DIRT, "still there on the entering tick")
	assert_eq(_count(events, "dirt_cut"), 0, "no cut yet")
	events = _hold(s, R, 1, false)
	assert_eq(s.get_terrain(Vector2i(2, 1)), SimTypes.Terrain.NONE, "gone one tick later")
	assert_eq(events, [{ "type": "dirt_cut", "cell": Vector2i(2, 1) }] as Array[Dictionary], "dirt_cut")
	assert_eq(s.get_terrain(Vector2i(3, 1)), SimTypes.Terrain.DIRT, "the next vine is untouched")


func test_no_input_changes_nothing_but_the_tick() -> void:
	var s := _state()
	var events := _idle(s, 5)
	assert_true(events.is_empty(), "no events")
	assert_eq(s.hero.cell, Vector2i(2, 2), "cell")
	assert_eq(s.tick, 5, "tick counter")
