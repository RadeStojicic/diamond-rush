extends TestCase
## Rolling (Plan A block 3.1 and the rolling checklist in section 9).

const W := SimTypes.ROLL_WOBBLE_TICKS
const BOULDER := SimTypes.Kind.BOULDER
const DIAMOND := SimTypes.Kind.DIAMOND


func _state(txt: String) -> SimState:
	var result := LevelLoader.parse("test", txt)
	assert_true(result.ok(), result.error)
	return result.state


func _ticks(s: SimState, n: int, dir: Vector2i = Vector2i.ZERO) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for i in n:
		all.append_array(Sim.tick(s, SimInput.new(dir, dir if i == 0 else Vector2i.ZERO)))
	return all


func _kind_at(s: SimState, cell: Vector2i) -> int:
	var obj := s.object_at(cell)
	return obj.kind if obj != null else -1


func test_wobbles_then_rolls_left_first_then_falls() -> void:
	# Both sides are free: left wins.
	var s := _state("#######\n#--O--#\n#--O-P#\n#######")
	_ticks(s, W)
	var top := s.object_at(Vector2i(3, 1))
	assert_true(top != null and top.wobble > 0, "still wobbling in place after %d ticks" % W)
	assert_eq(top.roll_dir, -1, "about to roll left")
	_ticks(s, 1)
	assert_eq(_kind_at(s, Vector2i(2, 1)), BOULDER, "rolled left")
	assert_eq(top.dir, Vector2i.LEFT, "sliding left")
	_ticks(s, Consts.STEP_TICKS)
	assert_eq(_kind_at(s, Vector2i(2, 2)), BOULDER, "then falls without a pause (looks diagonal)")


func test_rolls_right_when_left_is_blocked() -> void:
	var s := _state("######\n#.O--#\n#-O-P#\n######")
	_ticks(s, W + 1)
	assert_eq(_kind_at(s, Vector2i(3, 1)), BOULDER, "rolled right")


func test_needs_both_the_side_and_the_cell_below_it() -> void:
	var s := _state("#######\n#-O-..#\n#.OO-P#\n#######")
	# left: side (1,1) open but (1,2) is vines; right: side (3,1) open but (3,2) is a boulder
	_ticks(s, 30)
	assert_eq(_kind_at(s, Vector2i(2, 1)), BOULDER, "stays")
	assert_eq(s.object_at(Vector2i(2, 1)).wobble, 0, "no wobble when it cannot roll")


func test_does_not_roll_off_walls_vines_snakes_or_ice() -> void:
	for support in ["#", "."]:
		var s := _state("#####\n#-O-#\n#-%s-#\n#-#P#\n#####" % support)
		_ticks(s, 30)
		assert_eq(_kind_at(s, Vector2i(2, 1)), BOULDER, "stays on '%s'" % support)
	# A snake walks away, so check the rule itself while it is underneath.
	var on_snake := _state("#####\n#-O-#\n#-E-#\n#-#P#\n#####")
	assert_eq(GravityRules.roll_side(on_snake, on_snake.object_at(Vector2i(2, 1))), 0, "no roll off a snake")
	var ice := _state("######\n#-O--#\n#-II-#\n#-IIP#\n######")
	_ticks(ice, 30)
	assert_eq(_kind_at(ice, Vector2i(2, 1)), BOULDER, "stays on ice")


func test_diamonds_roll_and_are_round_supports() -> void:
	var s := _state("######\n#-*--#\n#-O-P#\n######")
	_ticks(s, W + 1)
	assert_eq(_kind_at(s, Vector2i(1, 1)), DIAMOND, "diamond rolls off a boulder")
	var t := _state("######\n#-O--#\n#-*-P#\n######")
	_ticks(t, W + 1)
	assert_eq(_kind_at(t, Vector2i(1, 1)), BOULDER, "boulder rolls off a diamond")


func test_hero_in_the_side_cell_blocks_that_side() -> void:
	var s := _state("######\n#PO.-#\n#-O--#\n######")
	_ticks(s, 30)
	assert_eq(_kind_at(s, Vector2i(2, 1)), BOULDER, "left has the hero, right has vines")


func test_hero_stepping_into_the_side_cancels_the_roll() -> void:
	var s := _state("#######\n#P-O.-#\n#--O--#\n#######")
	_ticks(s, 1, Vector2i.RIGHT)  # wobble starts this tick; the hero walks into (2,1)
	assert_eq(s.hero.cell, Vector2i(2, 1), "hero in the side cell")
	_ticks(s, W + 4)
	assert_eq(_kind_at(s, Vector2i(3, 1)), BOULDER, "roll cancelled")
	assert_eq(s.object_at(Vector2i(3, 1)).wobble, 0, "wobble stopped")


func test_falls_straight_if_the_support_drops_during_the_wobble() -> void:
	var s := _state("######\n#-O--#\n#-O--#\n#-.-P#\n######")
	_ticks(s, 2)
	assert_true(s.object_at(Vector2i(2, 1)).wobble > 0, "wobbling")
	s.set_terrain(Vector2i(2, 3), SimTypes.Terrain.NONE)  # support loses its own support
	_ticks(s, 1)
	assert_eq(_kind_at(s, Vector2i(2, 2)), BOULDER, "both fall straight down together")
	assert_eq(_kind_at(s, Vector2i(2, 3)), BOULDER, "support fell")
	assert_eq(s.object_id_at(Vector2i(1, 1)), -1, "nothing rolled left")


func test_rolling_onto_the_hero_crushes() -> void:
	var s := _state("######\n#-O--#\n#-O--#\n#P.--#\n######")
	s.hero.facing = Vector2i.UP  # no turn delay, so the hero steps on the next tick
	_ticks(s, W + 1)  # rolls left into (1,1); below it (1,2) is free
	_ticks(s, 1, Vector2i.UP)  # the hero walks up into (1,2) under the rolling boulder
	_ticks(s, Consts.STEP_TICKS)
	assert_true(s.hero_dead, "a rolling boulder is moving, so it crushes")


func test_resting_object_on_a_moving_one_does_not_roll() -> void:
	var s := _state("######\n#-O--#\n#-O--#\n#----#\n#---P#\n######")
	var events := _ticks(s, 1)
	assert_true(s.object_at(Vector2i(2, 2)).wobble == 0, "falling together, no wobble")
	assert_true(events.is_empty() or events.all(func(e: Dictionary) -> bool: return e["type"] != "object_landed"), "no landing")
