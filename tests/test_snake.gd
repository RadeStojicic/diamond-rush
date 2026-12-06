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
	var s := _state("######
#P--E#
######")
	_ticks(s, STEP)
	assert_true(not s.hero_dead, "two cells away: safe")
	_ticks(s, 1)
	assert_eq(_snake(s).cell, Vector2i(2, 1), "one cell away now")
	assert_true(not s.hero_dead, "still sliding into its cell: no bite yet")
	# it finishes sliding in, then the wind-up (STRIKE_TICKS), then the bite
	var waited := 0
	while int(_snake(s).data.get("strike", 0)) == 0 and waited < STEP:
		_ticks(s, 1)
		waited += 1
	assert_eq(int(_snake(s).data.get("strike", 0)), SnakeRules.STRIKE_TICKS, "arrived: strike wind-up starts")
	assert_true(_snake(s).progress == 0, "only once it is fully in its cell")
	var events := _ticks(s, SnakeRules.STRIKE_TICKS - 1)
	assert_true(not events.has({ "type": "hero_bitten", "cell": Vector2i(2, 1) }), "wind-up still running")
	events = _ticks(s, 1)
	assert_true(events.has({ "type": "hero_bitten", "cell": Vector2i(2, 1) }), "hero still in front: bitten")
	assert_true(not s.hero_dead, "a bite is not a death (the controller takes a life)")
	assert_eq(int(_snake(s).data.get("rest", 0)), SnakeRules.REST_TICKS, "the snake rests")


func test_hero_stepping_in_front_of_a_snake_is_bitten() -> void:
	var s := _state("#######
#--E--#
#-.-#-#
#-P-#-#
#######")
	s.hero.facing = Vector2i.UP
	_ticks(s, 1, Vector2i.UP)  # snake moves to (2,1) facing left; hero steps into the vines at (2,2)
	assert_true(not s.hero_dead, "below the snake is not in front of it")
	s = _state("######
#---E#
#-P--#
######")
	s.hero.facing = Vector2i.UP
	_ticks(s, 1, Vector2i.UP)  # snake moves to (3,1); hero steps up to (2,1), right in front
	assert_true(not s.hero_dead, "the snake is still sliding in")
	var events := _ticks(s, STEP + SnakeRules.STRIKE_TICKS)
	assert_eq(events.filter(func(e: Dictionary) -> bool: return e["type"] == "hero_bitten").size(), 1, "bitten once after it arrived and wound up")


func test_no_second_bite_while_the_snake_rests() -> void:
	var s := _state("######
#P--E#
######")
	var bites := 0
	for i in 2 * STEP + SnakeRules.STRIKE_TICKS + SnakeRules.REST_TICKS - 1:
		for e in _ticks(s, 1):
			if e["type"] == "hero_bitten":
				bites += 1
	assert_eq(bites, 1, "one bite, then 2 s rest")
	assert_eq(_snake(s).cell, Vector2i(2, 1), "the snake did not jump anywhere")
	var later := _ticks(s, SnakeRules.STRIKE_TICKS + 12)
	assert_true(later.any(func(e: Dictionary) -> bool: return e["type"] == "hero_bitten"), "after the rest it strikes again")


func test_stepping_away_during_the_wind_up_dodges_the_bite() -> void:
	var s := _state("#######
#-P--E#
#######")
	for i in 40:
		_ticks(s, 1)
		if int(_snake(s).data.get("strike", 0)) > 0:
			break
	assert_true(int(_snake(s).data.get("strike", 0)) > 0, "the snake winds up")
	_ticks(s, 1, LEFT)
	assert_true(not s.hero_dead, "stepped away: missed")
	assert_eq(int(_snake(s).data.get("strike", 0)), 0, "strike cancelled")


func test_hero_behind_the_snake_is_safe() -> void:
	var s := _state("#######\n#--E-P#\n#######")
	_ticks(s, 2 * STEP)
	assert_true(not s.hero_dead, "snake walks away from the hero")


func test_falling_boulder_kills_the_snake_and_keeps_falling() -> void:
	var s := _state("#####\n#PO-#\n#---#\n#.E.#\n#####")
	var events := _ticks(s, 1 + Consts.STEP_TICKS)
	assert_eq(_snake(s), null, "snake gone")
	var killed := events.filter(func(e: Dictionary) -> bool: return e["type"] == "snake_killed")
	assert_true(killed.size() == 1 and killed[0]["cell"] == Vector2i(2, 3), "snake_killed")
	assert_eq(killed[0].get("dir"), SimTypes.DOWN, "hit from above (for the squash effect)")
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
