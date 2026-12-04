extends TestCase
## M11 polish: hold warning, push lean, F6 room cycling.


func test_hold_danger_grows_to_one() -> void:
	var hero := SimHero.new()
	assert_eq(LevelRenderer.hold_danger(hero), 0.0, "safe")
	hero.hold_ticks = Consts.HOLD_TICKS / 2
	assert_eq(LevelRenderer.hold_danger(hero), 0.5, "half way")
	hero.hold_ticks = Consts.HOLD_TICKS + 5
	assert_eq(LevelRenderer.hold_danger(hero), 1.0, "capped")


func test_push_lean_points_at_the_boulder_while_charging() -> void:
	var hero := SimHero.new()
	assert_eq(LevelRenderer.push_lean(hero), Vector2.ZERO, "not pushing")
	hero.pushing = true
	hero.facing = Vector2i.LEFT
	hero.push_charge = 0
	assert_eq(LevelRenderer.push_lean(hero), Vector2.LEFT * LevelRenderer.PUSH_LEAN_PX, "fully charged: full lean")
	hero.push_charge = Consts.PUSH_CHARGE_TICKS
	assert_eq(LevelRenderer.push_lean(hero), Vector2.ZERO, "no charge yet: no lean")
	hero.push_charge = 0
	hero.progress = 2
	assert_eq(LevelRenderer.push_lean(hero), Vector2.ZERO, "no lean while the push step slides")


func test_hold_feedback_is_driven_by_the_sim() -> void:
	var s := LevelLoader.parse("t", "###\n#O#\n#P#\n###").state
	for i in Consts.HOLD_TICKS / 2:
		Sim.tick(s, SimInput.new())
	assert_true(LevelRenderer.hold_danger(s.hero) > 0.4, "danger rises while holding")


func test_next_room_skips_missing_levels() -> void:
	var rooms := ["room1", "room2", "room3"]
	var only_1_and_3 := func(id: String) -> bool: return id != "room2"
	assert_eq(LevelController.next_room("room1", rooms, only_1_and_3), "room3", "room2 missing")
	assert_eq(LevelController.next_room("room3", rooms, only_1_and_3), "room1", "wraps around")
	var only_1 := func(id: String) -> bool: return id == "room1"
	assert_eq(LevelController.next_room("room1", rooms, only_1), "room1", "only one room: reload it")
	assert_eq(LevelController.next_room("", rooms, only_1), "room1", "no room yet")
