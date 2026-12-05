extends TestCase
## Snake enemy (Plan A block 5.1, proposal section 2).

const STEP := Consts.SNAKE_STEP_TICKS
const LEFT := Vector2i(-1, 0)
const RIGHT := Vector2i(1, 0)

# Snake in a closed corridor, hero sealed away below.
const CORRIDOR := "#######\n#--E--#\n#######\n#P----#\n#######"


func _state(txt: String) -> SimState:
	var result := LevelLoader.parse("test", txt)
	assert_true(result.ok(), result.error)
	return result.state


func _ticks(s: SimState, n: int, dir: Vector2i = Vector2i.ZERO) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for i in n:
		all.append_array(Sim.tick(s, SimInput.new(dir, dir if i == 0 else Vector2i.ZERO)))
	return all


func _snake(s: SimState) -> SimObject:
	for obj: SimObject in s.objects.values():
		if obj.kind == SimTypes.Kind.SNAKE:
			return obj
	return null


func test_patrols_one_cell_per_snake_step() -> void:
	var s := _state(CORRIDOR)
	assert_eq(_snake(s).dir, SimTypes.SNAKE_START_DIR, "starts left")
	_ticks(s, 1)
	assert_eq(_snake(s).cell, Vector2i(2, 1), "first step at once")
	_ticks(s, STEP - 1)
	assert_eq(_snake(s).cell, Vector2i(2, 1), "a step takes SNAKE_STEP_TICKS")
	_ticks(s, 1)
	assert_eq(_snake(s).cell, Vector2i(1, 1), "next cell")


func test_blocked_stands_one_step_then_turns() -> void:
	var s := _state(CORRIDOR)
	_ticks(s, 1 + 2 * STEP)  # reached (1,1) and found the wall: starts waiting
	assert_eq(_snake(s).cell, Vector2i(1, 1), "at the wall")
	_ticks(s, STEP - 1)
	assert_eq(_snake(s).cell, Vector2i(1, 1), "stands for one step")
	assert_eq(_snake(s).dir, LEFT, "not turned yet")
	_ticks(s, 1)
	assert_eq(_snake(s).dir, RIGHT, "turned around")
	assert_eq(_snake(s).cell, Vector2i(2, 1), "and walks back")


func test_vines_and_objects_are_walls_for_snakes() -> void:
	var s := _state("#######\n#O.E.*#\n#######\n#P----#\n#######")
	_ticks(s, 6 * STEP)
	assert_eq(_snake(s).cell, Vector2i(3, 1), "boxed in by vines")
	assert_eq(s.get_terrain(Vector2i(2, 1)), SimTypes.Terrain.DIRT, "snakes do not cut vines")


func test_no_gravity_for_snakes() -> void:
	var s := _state("#####\n#-E-#\n#---#\n#-.P#\n#####")
	_ticks(s, 1)
	assert_eq(_snake(s).cell.y, 1, "stays on its row")


func test_bites_a_hero_in_front() -> void:
	var s := _state("######\n#P--E#\n######")
	# the snake's cell jumps ahead at the start of each step, its picture slides there over STEP ticks
	_ticks(s, 1 + STEP)
	assert_eq(_snake(s).cell, Vector2i(2, 1), "cell already next to the hero")
	assert_true(not s.hero_dead, "but drawn almost two cells away: safe")
	_ticks(s, STEP - 1)
	assert_true(not s.hero_dead, "still sliding in")
	var events := _ticks(s, 1)
	assert_true(s.hero_dead, "head reached the hero: bitten")
	assert_eq(s.death_cause, "snake", "cause")
	assert_true(events.has({ "type": "hero_died", "cause": "snake" }), "hero_died")


func test_hero_stepping_in_front_of_a_snake_is_bitten() -> void:
	var s := _state("#######\n#--E--#\n#-.-#-#\n#-P-#-#\n#######")
	s.hero.facing = Vector2i.UP
	_ticks(s, 1, Vector2i.UP)  # snake moves to (2,1) facing left; hero steps into the vines at (2,2)
	assert_true(not s.hero_dead, "below the snake is not in front of it")
	s = _state("######\n#--E-#\n#-P--#\n######")
	s.hero.facing = Vector2i.UP
	_ticks(s, Consts.STEP_TICKS, Vector2i.UP)  # hero steps up to (2,1), right in front of the snake
	assert_eq(s.hero.cell, Vector2i(2, 1), "hero arrived")
	assert_true(s.hero_dead, "bitten once he is in its row")


func test_hero_walking_into_a_snake_from_behind_is_bitten() -> void:
	var s := _state("#######\n#P-E--#\n#######")
	s.hero.facing = Vector2i.RIGHT
	_ticks(s, 2 * STEP, Vector2i.RIGHT)
	assert_true(s.hero_dead, "overlapping the snake")

func test_hero_behind_the_snake_is_safe() -> void:
	var s := _state("#######\n#--E-P#\n#######")
	_ticks(s, 2 * STEP)
	assert_true(not s.hero_dead, "snake walks away from the hero")


func test_falling_boulder_kills_the_snake_and_keeps_falling() -> void:
	var s := _state("#####\n#PO-#\n#---#\n#.E.#\n#####")
	var events := _ticks(s, 1 + Consts.STEP_TICKS)
	assert_eq(_snake(s), null, "snake gone")
	assert_true(events.has({ "type": "snake_killed", "cell": Vector2i(2, 3) }), "snake_killed")
	assert_eq(s.object_at(Vector2i(2, 3)).kind, SimTypes.Kind.BOULDER, "boulder took its cell")
	assert_true(not s.hero_dead, "hero fine")


func test_resting_boulder_does_not_kill_a_snake_walking_under_it() -> void:
	var s := _state("#######\n#P-O--#\n##-.--#\n#--E--#\n#######")
	_ticks(s, 1)
	assert_true(_snake(s) != null, "snake alive under a resting boulder's support")


func test_snake_state_survives_undo_snapshots() -> void:
	var s := _state(CORRIDOR)
	_ticks(s, 1 + 2 * STEP + 3)  # waiting at the wall
	var copy := s.duplicate_deep()
	var a := _snake(s)
	var b := _snake(copy)
	assert_true(a != b, "new instance")
	assert_eq([b.cell, b.dir, b.wait, b.progress], [a.cell, a.dir, a.wait, a.progress], "position, direction, wait")
	_ticks(s, STEP)
	assert_eq(_snake(copy).dir, LEFT, "copy unchanged by later ticks")
	assert_eq(_snake(s).dir, RIGHT, "live snake turned")
